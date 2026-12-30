import Foundation

/// "New Episode": the series you watch or have as a favourite are looked at now and then, and an
/// episode that wasn't there last time puts a badge on the series. If you'd seen everything before
/// it, it goes into Continue Watching too. The badge goes once you've started it, or after two weeks.
/// (NewEpisodes.java on the TV and phone.)
enum NewEpisodes {
    /// What's known about a series, kept on this Mac.
    struct Seen: Codable, Equatable {
        var b: Int      // the last episode known before (its place, see rank)
        var t: Int      // the last one there now
        var f: Double   // when the new ones were found
        var m: Int64    // the provider's "last modified"
        var c: Double   // when it was looked at
        var n: [String] // the new ones' stream ids
    }

    static let day: Double = 86400, keep: Double = 14 * 86400, most = 40, every: Double = 3 * 3600

    /// Where an episode comes in its series.
    static func rank(_ e: Item) -> Int { max(0, e.season ?? 0) * 100_000 + (e.episode ?? 0) }

    static func fresh(_ s: Seen?, now: Double = Date().timeIntervalSince1970) -> [String] {
        guard let s = s, now - s.f <= keep else { return [] }
        return s.n
    }

    /// What to remember about a series after looking at it (eps in order, specials left out).
    /// - was: nil the first time, when everything there counts as known, except episodes that came
    ///   out by themselves in the last week.
    static func look(_ was: Seen?, _ eps: [Item], modified: Int64, now: Double) -> Seen {
        let last = rank(eps[eps.count - 1])
        var top = last, base: Int, found: Double
        if let w = was {
            let more = top > w.t
            base = more && now - w.f > keep ? w.t : w.b // the last new ones have had their time
            found = more ? now : w.f
            top = max(top, w.t) // one that went missing for a day isn't new when it's back
        } else {
            var i = eps.count
            while i > 0 && Double(eps[i - 1].added) > now - 7 * day { i -= 1 }
            let apart = i > 0 && i < eps.count && eps[i - 1].added > 0 && Double(eps[i].added - eps[i - 1].added) > day / 2
            base = apart ? rank(eps[i - 1]) : last
            found = apart ? now : 0
        }
        return Seen(b: base, t: top, f: found, m: modified, c: now, n: eps.filter { rank($0) > base }.prefix(30).map { $0.streamId })
    }
}

extension AppStore {
    private var newEpsKey: String { "neweps.\(currentId?.uuidString ?? "")" }

    func loadNewEpisodes() {
        newEps = UserDefaults.standard.data(forKey: newEpsKey).flatMap { try? JSONDecoder().decode([String: NewEpisodes.Seen].self, from: $0) } ?? [:]
    }

    private func unseen(_ streamId: String) -> Bool {
        let id = Kind.episode.rawValue + ":" + streamId
        return !data.watched.contains(id) && (data.progress[id]?.position ?? 0) == 0
    }

    /// True if this series (or this episode's series) has a new episode you haven't started.
    func hasNewEpisode(_ it: Item) -> Bool {
        guard !newEps.isEmpty, let s = it.kind == .series ? it.streamId : it.kind == .episode ? it.seriesId : nil else { return false }
        return NewEpisodes.fresh(newEps[s]).contains(where: unseen)
    }

    /// True if it's this very episode that's new.
    func isNewEpisode(_ ep: Item) -> Bool {
        guard ep.kind == .episode, let s = ep.seriesId else { return false }
        return NewEpisodes.fresh(newEps[s]).contains(ep.streamId) && unseen(ep.streamId)
    }

    /// Looks at the series you follow: ones the provider has changed since last time, and any not
    /// looked at for a day. At most every three hours, one at a time.
    func checkNewEpisodes() async {
        guard let account = currentId, let api = api, let all = items[.series] else { return }
        let started = Date().timeIntervalSince1970
        if newEpsRun.account == account && started - newEpsRun.at < NewEpisodes.every { return }
        newEpsRun = (account, started)
        // The ones you follow: what you've watched most recently, then your favourites
        var follow: [String] = []
        let recent = data.progress.values.sorted { $0.updated > $1.updated }.map { $0.item } + data.recentVOD
        for s in recent.compactMap({ $0.kind == .episode ? $0.seriesId : nil }) + favourites(.series).map({ $0.streamId }) where !follow.contains(s) { follow.append(s) }
        if follow.isEmpty { return }
        let known = Dictionary(all.map { ($0.streamId, $0) }, uniquingKeysWith: { a, _ in a })
        var seen = newEps, next: [Item] = [], asked = 0
        for id in follow {
            if asked >= NewEpisodes.most || currentId != account { break }
            let was = seen[id], now = Date().timeIntervalSince1970
            let series = known[id] ?? Item(kind: .series, streamId: id, name: "")
            if let w = was, now - w.c < NewEpisodes.day, w.m == series.added { continue }
            asked += 1
            if let info = try? await api.seriesInfo(series) {
                let eps = info.allEpisodes.filter { ($0.season ?? 1) > 0 }
                if eps.isEmpty { continue }
                let r = NewEpisodes.look(was, eps, modified: series.added, now: now)
                seen[id] = r
                // Caught up with it: the first new one is what's next
                if r.f == now, let i = eps.firstIndex(where: { $0.streamId == r.n.first }), i > 0, isWatched(eps[i - 1]), unseen(eps[i].streamId),
                   !data.progress.values.contains(where: { $0.item.seriesId == id }) { next.append(eps[i]) }
            }
            try? await Task.sleep(nanoseconds: 250_000_000)
        }
        guard asked > 0, currentId == account else { return } // switched account meanwhile
        newEps = seen.filter { follow.contains($0.key) }
        if let d = try? JSONEncoder().encode(newEps) { UserDefaults.standard.set(d, forKey: newEpsKey) }
        for (i, e) in next.enumerated() { // the one watched last ends up first
            data.progress[e.id] = WatchProgress(item: e, position: 0, duration: 0, updated: Date().addingTimeInterval(-Double(i)))
        }
    }
}

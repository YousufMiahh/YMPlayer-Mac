import Foundation

enum Fold {
    static func fold(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_GB")).lowercased()
    }

    /// Letters and digits only: "UK: Spider-Man" → "ukspiderman".
    static func squash(_ s: String) -> String {
        var out = String.UnicodeScalarView()
        for u in fold(s).unicodeScalars where CharacterSet.alphanumerics.contains(u) { out.append(u) }
        return String(out)
    }

    static func words(_ s: String) -> [String] {
        fold(s).components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
    }
}

/// An item prepared for searching: its words, folded, end to end as plain bytes, and where each starts.
struct Indexed {
    let item: Item
    let text: [UInt8]
    let starts: [Int]
    /// The name proper begins at this word (after "UK:", "4K |").
    let tag: Int

    init(_ i: Item) {
        item = i
        var t: [UInt8] = [], st: [Int] = [], inWord = false, plain = true
        t.reserveCapacity(i.name.utf8.count)
        for u in i.name.utf8 { // nearly every name is plain letters: no need for the slow road
            if u >= 128 { plain = false; break }
            let c = u >= 65 && u <= 90 ? u + 32 : u
            if (c >= 97 && c <= 122) || (c >= 48 && c <= 57) {
                if !inWord { st.append(t.count); inWord = true }
                t.append(c)
            } else { inWord = false }
        }
        if !plain {
            t = []; st = []
            for w in Fold.words(i.name) { st.append(t.count); t += Array(w.utf8) }
        }
        text = t
        starts = st
        var n = 0
        while n < st.count - 1 && n < 2 {
            let end = st[n + 1]
            guard end - st[n] <= 3, Match.tags.contains(String(decoding: t[st[n]..<end], as: UTF8.self)) else { break }
            n += 1
        }
        tag = n
    }

    func has(_ q: [UInt8], at i: Int) -> Bool {
        guard i + q.count <= text.count else { return false }
        for k in 0..<q.count where text[i + k] != q[k] { return false }
        return true
    }

    func contains(_ q: [UInt8]) -> Bool {
        if q.count > text.count { return false }
        return text.withUnsafeBytes { h in q.withUnsafeBytes { n in memmem(h.baseAddress!, h.count, n.baseAddress!, n.count) != nil } }
    }

    func end(_ word: Int) -> Int { word + 1 < starts.count ? starts[word + 1] : text.count }
}

/// Search ranking, best first: exact name > starts with it > your words together and in order >
/// all your words at the start of words > contained somewhere. Provider tags ("UK:", "4K |")
/// are ignored and shorter names win ties.
enum Match {
    struct Query {
        let whole: [UInt8]
        let words: [[UInt8]]
        var usable: Bool { whole.count >= 2 }

        init(_ text: String) {
            words = Fold.words(text).map { Array($0.utf8) }
            whole = Array(words.joined())
        }
    }

    static let tags: Set<String> = ["uk", "us", "usa", "ca", "au", "ie", "en", "fr", "de", "es", "it", "nl", "pl", "pt", "tr",
                                    "ar", "in", "4k", "8k", "hd", "fhd", "uhd", "sd", "vip", "eu", "nz", "za"]

    static func score(_ x: Indexed, _ q: Query) -> Int {
        guard q.usable, !x.starts.isEmpty else { return 0 }
        for w in q.words where !x.contains(w) { return 0 }
        let from = x.starts[x.tag]
        let core = x.has(q.whole, at: from), full = x.has(q.whole, at: 0)
        if core && x.text.count - from == q.whole.count || full && x.text.count == q.whole.count { return 1000 }
        if core || full { return 900 }
        var phrase = phraseAt(x, x.tag, q.words)
        if phrase < 0 && x.tag > 0 { phrase = phraseAt(x, 0, q.words) }
        if phrase >= 0 { return 800 - min(phrase, 50) }
        if q.words.allSatisfy({ w in x.starts.contains { x.has(w, at: $0) } }) { return 600 }
        return x.contains(q.whole) ? 400 : 200
    }

    static func rank(_ all: [Indexed], _ text: String, max: Int) -> [Item] { search(all, text, max: max)?.hits ?? [] }

    /// The best ones, and everything that matched: what you type next can only be in there, so the
    /// next letter needn't look through it all. Nil if the search was cancelled part way.
    static func search(_ all: [Indexed], _ text: String, max: Int) -> (hits: [Item], matched: [Indexed])? {
        let q = Query(text)
        guard q.usable else { return ([], []) }
        var keys: [(key: Int, at: Int)] = [], matched: [Indexed] = []
        for (i, x) in all.enumerated() {
            if i & 1023 == 0 && Task.isCancelled { return nil }
            let s = score(x, q)
            if s > 0 {
                keys.append(((1000 - s) << 16 | min(0xFFFF, x.text.count), matched.count))
                matched.append(x)
            }
        }
        keys.sort { $0.key != $1.key ? $0.key < $1.key : $0.at < $1.at }
        return (keys.prefix(max).map { matched[$0.at].item }, matched)
    }

    /// Whether everything `next` finds was also found by `before` ("doct" after "doc").
    static func narrows(_ before: String, _ next: String) -> Bool {
        let a = Fold.words(before), b = Fold.words(next)
        guard a.joined().count >= 2 else { return false }
        return a.allSatisfy { w in b.contains { $0.contains(w) } }
    }

    /// Your words together and in order: how many words in, or -1. The last may be only started.
    static func phraseAt(_ x: Indexed, _ from: Int, _ q: [[UInt8]]) -> Int {
        guard !q.isEmpty else { return -1 }
        var i = from
        while i + q.count <= x.starts.count {
            var ok = true
            for k in 0..<q.count {
                let at = x.starts[i + k]
                if !x.has(q[k], at: at) || (k < q.count - 1 && x.end(i + k) - at != q[k].count) { ok = false; break }
            }
            if ok { return i - from }
            i += 1
        }
        if q.count == 1 && from < x.starts.count { // "spiderman" typed as one word for "Spider-Man"
            for i in from..<x.starts.count where x.has(q[0], at: x.starts[i]) { return i - from }
        }
        return -1
    }
}

import Foundation

/// Where to get a picture when the provider's own won't load (its picture server is down, or says
/// "not found"): films and series from TMDB, channels from the open tv-logo collection
/// (github.com/tv-logo/tv-logos), matched by name. (Backup.java on the TV and phone.)
enum Backup {
    /// The collection as it was when channel_logos.txt was made from it, so the names always match.
    private static let logos = "https://raw.githubusercontent.com/tv-logo/tv-logos/d32e347bb7c4c640dceec23957802ad9182f58a6/countries/"

    static func url(_ it: Item) async -> URL? {
        if it.kind == .live {
            return logoPath(index, it.name).flatMap { URL(string: logos + $0 + ".png") }
        }
        let name = it.kind == .episode ? (it.seriesName ?? "") : it.name
        guard !name.isEmpty else { return nil }
        let kind: Tmdb.Kind = it.kind == .movie ? .movie : .tv
        guard let id = await Tmdb.findId(kind, name: name, known: it.tmdb) else { return nil }
        return await Tmdb.poster(kind, id: id)
    }

    /// "united-kingdom/bbc1" → "united-kingdom/bbc-one-uk". Read once, the first time it's needed.
    private static let index: [String: String] = {
        guard let u = Bundle.main.url(forResource: "channel_logos", withExtension: "txt"), let s = try? String(contentsOf: u, encoding: .utf8) else { return [:] }
        var m: [String: String] = [:]
        var country = ""
        for l in s.split(separator: "\n") {
            if l.hasPrefix("#") { country = String(l.dropFirst()); continue }
            if let t = l.firstIndex(of: "\t") { m[country + "/" + l[..<t]] = country + "/" + l[l.index(after: t)...] }
        }
        return m
    }()

    private static let countries: [String: String] = [
        "UK": "united-kingdom", "GB": "united-kingdom", "EN": "united-kingdom", "ENG": "united-kingdom", "IE": "ireland", "IRE": "ireland",
        "US": "united-states", "USA": "united-states", "CA": "canada", "AU": "australia", "NZ": "new-zealand", "DE": "germany", "AT": "austria",
        "CH": "switzerland", "FR": "france", "IT": "italy", "ES": "spain", "PT": "portugal", "NL": "netherlands", "BE": "belgium", "PL": "poland",
        "TR": "turkey", "GR": "greece", "RO": "romania", "BG": "bulgaria", "HU": "hungary", "CZ": "czech-republic", "SK": "slovakia", "HR": "croatia",
        "RS": "serbia", "SI": "slovenia", "AL": "albania", "SE": "nordic", "NO": "nordic", "DK": "nordic", "FI": "nordic", "UA": "ukraine",
        "RU": "russia", "IN": "india", "AE": "united-arab-emirates", "ZA": "south-africa", "BR": "brazil", "MX": "mexico", "AR": "argentina",
    ]

    /// The logo for a provider's channel name ("UK: BBC One FHD 50FPS"), or nil. Only a whole-name match counts.
    static func logoPath(_ m: [String: String], _ raw: String) -> String? {
        var name = raw.trimmingCharacters(in: .whitespaces)
        var country: String?
        if let r = name.range(of: "^\\W*[A-Za-z]{2,3}\\W*?\\s*[:|\\-\u{2022}]\\W*", options: .regularExpression) {
            let tag = name[r].filter { $0.isLetter }.uppercased()
            if let c = countries[tag] { country = c; name = String(name[r.upperBound...]) }
        }
        let k = key(name)
        if k.count < 2 { return nil }
        let c = country ?? "united-kingdom" // no country on the name
        if let hit = m[c + "/" + k] { return hit }
        if c == "ireland", let hit = m["united-kingdom/" + k] { return hit } // UK channels in an Irish list
        if k.hasSuffix("plus1"), let hit = m[c + "/" + k.dropLast(5)] { return hit } // no "+1" logo: the channel's own
        // "BBC One London", "ITV1 Granada": the regions share the channel's logo
        if c == "united-kingdom" {
            for s in ["bbc1", "bbc2", "itv1"] where k.hasPrefix(s) && k.count > 4 && k[k.index(k.startIndex, offsetBy: 4)].isLetter { return m[c + "/" + s] }
        }
        return nil
    }

    /// "BBC One FHD 50FPS" → "bbc1", "Channel 4 +1" → "channel4plus1": quality and server notes off, numbers as digits.
    static func key(_ name: String) -> String {
        var n = name.lowercased().replacingOccurrences(of: "\\(.*?\\)|\\[.*?\\]", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "&", with: " and ")
            .replacingOccurrences(of: "\\+\\s*1\\b", with: " plus1 ", options: .regularExpression)
            .replacingOccurrences(of: "+", with: " plus ")
        n = n.decomposedStringWithCompatibilityMapping // small raised "ᴴᴰ" → "hd"
        let digits = ["one": "1", "two": "2", "three": "3", "four": "4", "five": "5"]
        var out = ""
        for w in n.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted) where !w.isEmpty {
            if w.range(of: "^(?:hd|fhd|uhd|sd|hq|lq|4k|8k|hdr|hdr10|hevc|h26[45]|x26[45]|raw|vip|backup|bk|\\d{2,3}fps|fps|(?:480|540|576|720|1080|2160)[pi]?)$", options: .regularExpression) != nil { continue }
            out += digits[w] ?? w
        }
        return out
    }
}

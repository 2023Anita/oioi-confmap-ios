// OiOi ConfMap · search & multi-filter (port of the web app's fuzzyScore / applyFilters).

import Foundation

enum DeadlineScope: String, CaseIterable, Codable, Sendable {
    case all, favorites, thisWeek

    var titleKey: String {
        switch self {
        case .all: return "全部"
        case .favorites: return "已收藏"
        case .thisWeek: return "本周"
        }
    }
}

struct ConferenceFilter: Equatable, Codable, Sendable {
    /// Top-level discipline slugs; empty = all disciplines.
    var disciplines: Set<String> = []
    var query: String = ""
    /// Empty = every format.
    var formats: Set<ConferenceFormat> = []
    /// ISO alpha-2 codes; empty = every country.
    var countries: Set<String> = []
    /// Deadline kinds to keep (rows view); empty = every kind.
    var kinds: Set<DeadlineKind> = []
    /// CS rank levels ("A", "B", "C" for CCF; "A*", "A"… for CORE); empty = no rank filter.
    var rankSystem: String = "ccf"
    var rankLevels: Set<String> = []
    /// Only conferences that still have an open deadline.
    var openOnly: Bool = false

    var isDefault: Bool { self == ConferenceFilter() }

    /// Number of active facets (for the filter button badge).
    var activeCount: Int {
        [disciplines.isEmpty, formats.isEmpty, countries.isEmpty, kinds.isEmpty, rankLevels.isEmpty, !openOnly]
            .filter { !$0 }.count
    }
}

enum Search {
    /// Lower-cased, diacritics folded (NFKD + strip combining marks).
    static func norm(_ s: String) -> String {
        let decomposed = s.decomposedStringWithCompatibilityMapping
        let scalars = decomposed.unicodeScalars.filter { !(0x0300...0x036F).contains($0.value) }
        return String(String.UnicodeScalarView(scalars)).lowercased()
    }

    static func haystack(_ c: Conference) -> String {
        norm([c.name, c.fullNameEn, c.fullNameZh, c.fullNameJa, c.city, c.country, c.countryName,
              c.organizer, c.venue, c.sub, c.tags.joined(separator: " "), String(c.year)]
            .compactMap { $0 }.joined(separator: " · "))
    }

    /// Every token must match as a substring, or (latin tokens ≥ 3) as a loose subsequence of the name.
    /// 0 = no match. Same scoring as the web app so results rank the same.
    static func score(_ c: Conference, query: String, haystack: String? = nil) -> Double {
        let toks = norm(query).split(whereSeparator: { $0.isWhitespace }).map(String.init)
        if toks.isEmpty { return 1 }
        let h = haystack ?? Self.haystack(c)
        let name = norm(c.name)
        var score = 0.0
        for tk in toks {
            if let r = h.range(of: tk) {
                let i = h.distance(from: h.startIndex, to: r.lowerBound)
                score += 10 + (name.hasPrefix(tk) ? 15 : name.contains(tk) ? 8 : 0) + (i < 40 ? 2 : 0)
                continue
            }
            if tk.count >= 3, tk.allSatisfy({ ($0.isASCII && ($0.isLetter || $0.isNumber)) }) {
                let n = Array(name), t = Array(tk)
                var j = 0, gaps = 0, last = -1
                for k in 0..<n.count where j < t.count {
                    if n[k] == t[j] { if last >= 0 { gaps += k - last - 1 }; last = k; j += 1 }
                }
                if j == t.count && gaps < 12 { score += 5 - min(4, Double(gaps) / 3); continue }
            }
            return 0
        }
        return score
    }
}

struct ConferenceIndex: Sendable {
    let conferences: [Conference]
    let catalog: DisciplineCatalog
    private let hay: [String: String]

    init(conferences: [Conference], catalog: DisciplineCatalog) {
        self.conferences = conferences
        self.catalog = catalog
        var h: [String: String] = [:]
        h.reserveCapacity(conferences.count)
        for c in conferences { h[c.id] = Search.haystack(c) }
        hay = h
    }

    func conference(id: String) -> Conference? { conferences.first { $0.id == id } }

    /// Conference-level filter (globe, map, ranking). Past meetings are hidden.
    func filter(_ f: ConferenceFilter, now: Date, favorites: Set<String>? = nil) -> [Conference] {
        var out: [(Conference, Double)] = []
        for c in conferences {
            guard c.isUpcoming(at: now) else { continue }
            if let favorites, !favorites.contains(c.id) { continue }
            if !matches(c, f, now: now) { continue }
            let s = f.query.isEmpty ? 1 : Search.score(c, query: f.query, haystack: hay[c.id])
            if s == 0 { continue }
            out.append((c, s))
        }
        // sort key computed once per conference (not once per comparison)
        let keyed: [(c: Conference, score: Double, key: Double)] = out.map { c, s in
            let k: Double
            if let n = c.nextDeadline(after: now) { k = n.at.timeIntervalSince1970 }
            else { k = 1e12 + (c.startDate?.timeIntervalSince1970 ?? 0) }
            return (c, s, k)
        }
        let sorted = keyed.sorted { a, b in
            if !f.query.isEmpty && a.score != b.score { return a.score > b.score }
            return a.key != b.key ? a.key < b.key : a.c.name < b.c.name
        }
        return sorted.map(\.c)
    }

    /// Deadline rows for the 截稿 tab: future deadlines only, sorted by instant (or by score when searching).
    func rows(_ f: ConferenceFilter, scope: DeadlineScope, now: Date, favorites: Set<String>,
              calendar: Calendar = .current) -> [DeadlineRow] {
        let confs = filter(f, now: now, favorites: scope == .favorites ? favorites : nil)
        var rows = DeadlineClock.upcomingRows(confs, now: now)
        if !f.kinds.isEmpty { rows = rows.filter { f.kinds.contains($0.deadline.type) } }
        if scope == .thisWeek {
            let end = now.addingTimeInterval(7 * 86_400)
            rows = rows.filter { $0.at <= end }
        }
        if !f.query.isEmpty {
            // keep the conference ranking from `filter` (best match first), deadlines in time order inside
            let order = Dictionary(confs.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { a, _ in a })
            rows.sort { (order[$0.conference.id] ?? 0, $0.at) < (order[$1.conference.id] ?? 0, $1.at) }
        }
        return rows
    }

    private func matches(_ c: Conference, _ f: ConferenceFilter, now: Date) -> Bool {
        if !f.disciplines.isEmpty && !f.disciplines.contains(catalog.top(for: c.discipline)) { return false }
        if !f.formats.isEmpty && !f.formats.contains(c.format) { return false }
        if !f.countries.isEmpty && !(c.countryCode.map(f.countries.contains) ?? false) { return false }
        if f.openOnly && c.nextDeadline(after: now) == nil { return false }
        if !f.kinds.isEmpty && !c.deadlines.contains(where: { f.kinds.contains($0.type) }) { return false }
        if !f.rankLevels.isEmpty {
            // Rank filter applies to ranked (CS) conferences only; others pass through.
            if let r = c.rank, let v = r[f.rankSystem], !f.rankLevels.contains(v) { return false }
        }
        return true
    }

    // MARK: Aggregates

    /// Countries ranked by number of (filtered) conferences, then by name.
    func countryRanking(_ list: [Conference]) -> [CountryCount] {
        var m: [String: CountryCount] = [:]
        var sums: [String: (x: Double, y: Double, z: Double, n: Int)] = [:]
        for c in list {
            guard let cc = c.countryCode else { continue }
            var e = m[cc] ?? CountryCount(code: cc, name: c.countryName ?? cc, count: 0, byDiscipline: [:], lat: 0, lon: 0)
            e.count += 1
            e.byDiscipline[catalog.top(for: c.discipline), default: 0] += 1
            m[cc] = e
            if let la = c.lat, let lo = c.lon {
                // badge anchor = spherical centroid of the country's venues (safe across the antimeridian)
                let v = GlobeMath.unitVector(lat: la, lon: lo)
                let s = sums[cc] ?? (0, 0, 0, 0)
                sums[cc] = (s.x + v.x, s.y + v.y, s.z + v.z, s.n + 1)
            }
        }
        for (cc, s) in sums where s.n > 0 {
            let ll = GlobeMath.latLon(Vec3(x: s.x, y: s.y, z: s.z))
            m[cc]?.lat = ll.lat; m[cc]?.lon = ll.lon
        }
        return m.values.filter { sums[$0.code] != nil }.sorted { $0.count != $1.count ? $0.count > $1.count : $0.name < $1.name }
    }

    /// Counts per top-level discipline for the chips.
    func disciplineCounts(_ list: [Conference]) -> [String: Int] {
        var m: [String: Int] = [:]
        for c in list { m[catalog.top(for: c.discipline), default: 0] += 1 }
        return m
    }
}

struct CountryCount: Hashable, Identifiable, Sendable {
    var code: String
    var name: String
    var count: Int
    var byDiscipline: [String: Int]
    var lat: Double
    var lon: Double
    var id: String { code }

    /// Disciplines sorted by share, for the badge's discipline ring.
    var shares: [(slug: String, fraction: Double)] {
        let total = Double(max(1, byDiscipline.values.reduce(0, +)))
        return byDiscipline.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            .map { ($0.key, Double($0.value) / total) }
    }
}

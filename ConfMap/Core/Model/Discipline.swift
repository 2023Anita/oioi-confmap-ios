// OiOi ConfMap · disciplines (from the API's meta.json; a copy is bundled).
// The 8 top-level "tabs" (medicine, cs, life, physics, math, earth, engineering, social) are what the
// discipline picker and chips show. Medicine has leaf children (anesthesiology, critical-care, …);
// every other top-level slug is its own leaf. No discipline is emphasised by default.

import Foundation

struct LocalizedNames: Codable, Hashable, Sendable {
    var zh: String?
    var en: String?
    var ja: String?
    /// Not in the API yet; filled from DisciplineNameTable when the catalog is built.
    var ko: String? = nil
    var es: String? = nil
    var fr: String? = nil

    /// Name in a UI language code ("zh-Hans", "en", "ja", "ko", "es", "fr"); English, then any, as fallback.
    func pick(_ language: String) -> String {
        switch language {
        case "zh-Hans": return zh ?? en ?? ja ?? ""
        case "ja": return ja ?? en ?? zh ?? ""
        case "ko": return ko ?? en ?? zh ?? ""
        case "es": return es ?? en ?? zh ?? ""
        case "fr": return fr ?? en ?? zh ?? ""
        default: return en ?? zh ?? ja ?? ""
        }
    }
}

struct DisciplineChild: Codable, Hashable, Sendable {
    var slug: String
    var names: LocalizedNames
    var count: Int?
    var tags: [String: LocalizedNames]?
}

struct Discipline: Codable, Hashable, Identifiable, Sendable {
    var slug: String
    var names: LocalizedNames
    /// "#4FF5FF"
    var color: String
    var count: Int?
    var children: [DisciplineChild]
    var tags: [String: LocalizedNames]?
    var ranks: [String]?

    var id: String { slug }

    /// Leaf slugs that belong to this top-level discipline.
    var leafSlugs: Set<String> { children.isEmpty ? [slug] : Set(children.map(\.slug)) }

    /// (r, g, b) 0…1 from the hex colour.
    var rgb: (Double, Double, Double) { Hex.rgb(color) }
}

struct DisciplineMeta: Codable, Sendable {
    var apiVersion: Int
    var generated: String?
    var count: Int?
    var tabs: [Discipline]

    static func decode(_ data: Data) throws -> DisciplineMeta {
        let dec = JSONDecoder()
        dec.keyDecodingStrategy = .convertFromSnakeCase
        return try dec.decode(DisciplineMeta.self, from: data)
    }
}

/// Lookup helper built once per data load.
struct DisciplineCatalog: Sendable {
    let tabs: [Discipline]
    private let topByLeaf: [String: String]

    init(tabs: [Discipline]) {
        let tabs = tabs.map { t -> Discipline in
            var t = t
            t.names = DisciplineNameTable.complete(t.names, slug: t.slug)
            t.children = t.children.map { c in var c = c; c.names = DisciplineNameTable.complete(c.names, slug: c.slug); return c }
            return t
        }
        self.tabs = tabs
        var m: [String: String] = [:]
        for t in tabs { for l in t.leafSlugs { m[l] = t.slug } }
        topByLeaf = m
    }

    /// Top-level slug for a conference's leaf discipline ("anesthesiology" → "medicine").
    func top(for leaf: String) -> String { topByLeaf[leaf] ?? leaf }

    func discipline(_ slug: String) -> Discipline? { tabs.first { $0.slug == slug } }

    /// Colour hex for any leaf or top slug.
    func color(for leaf: String) -> String { discipline(top(for: leaf))?.color ?? "#8EA6C2" }

    /// Name of a leaf (child) or top-level discipline.
    func name(for slug: String, language: String) -> String {
        if let t = discipline(slug) { return t.names.pick(language) }
        for t in tabs { if let c = t.children.first(where: { $0.slug == slug }) { return c.names.pick(language) } }
        return slug
    }

    /// Short chip name of the TOP discipline of a leaf ("医学", "计算机").
    func topName(for leaf: String, language: String) -> String {
        name(for: top(for: leaf), language: language)
    }

    /// Fallback used if meta.json is missing (names/colours identical to the web build).
    static let builtIn = DisciplineCatalog(tabs: [
        Discipline(slug: "medicine", names: .init(zh: "医学", en: "Medicine", ja: "医学"), color: "#4FF5FF", count: nil,
                   children: ["anesthesiology", "critical-care", "pain", "medical-ai", "general-medicine",
                              "medicine-cn", "medicine-specialties"].map { DisciplineChild(slug: $0, names: .init(en: $0)) },
                   tags: nil, ranks: ["tier"]),
        Discipline(slug: "cs", names: .init(zh: "计算机", en: "Computer Science", ja: "情報科学"), color: "#A78BFA", count: nil, children: [], tags: nil, ranks: ["ccf", "core", "thcpl"]),
        Discipline(slug: "life", names: .init(zh: "生命科学", en: "Life Sciences", ja: "生命科学"), color: "#5BF5A0", count: nil, children: [], tags: nil, ranks: ["tier"]),
        Discipline(slug: "physics", names: .init(zh: "物理与天文", en: "Physics & Astronomy", ja: "物理・天文"), color: "#FFB547", count: nil, children: [], tags: nil, ranks: ["tier"]),
        Discipline(slug: "math", names: .init(zh: "数学", en: "Mathematics", ja: "数学"), color: "#FF7AD9", count: nil, children: [], tags: nil, ranks: ["tier"]),
        Discipline(slug: "earth", names: .init(zh: "地球与环境", en: "Earth & Environment", ja: "地球・環境"), color: "#7CC8FF", count: nil, children: [], tags: nil, ranks: ["tier"]),
        Discipline(slug: "engineering", names: .init(zh: "工程", en: "Engineering", ja: "工学"), color: "#FF8A5C", count: nil, children: [], tags: nil, ranks: ["tier"]),
        Discipline(slug: "social", names: .init(zh: "社会科学", en: "Social Sciences", ja: "社会科学"), color: "#E8E36B", count: nil, children: [], tags: nil, ranks: ["tier"]),
    ])
}

enum Hex {
    static func rgb(_ hex: String) -> (Double, Double, Double) {
        var s = hex.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return (0.56, 0.65, 0.76) }
        return (Double((v >> 16) & 0xFF) / 255, Double((v >> 8) & 0xFF) / 255, Double(v & 0xFF) / 255)
    }
}

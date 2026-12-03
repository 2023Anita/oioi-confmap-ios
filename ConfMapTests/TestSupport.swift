import Foundation
import XCTest

private final class BundleToken {}

enum Fixtures {
    /// Bundled resource (Xcode test bundle) or the source-tree copy (Linux check / simulator host).
    static func resource(_ name: String, _ ext: String) throws -> Data {
        if let u = Bundle(for: BundleToken.self).url(forResource: name, withExtension: ext) {
            return try Data(contentsOf: u)
        }
        let here = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        for rel in ["../ConfMap/Resources", "../Tests/ConfMap/Resources", "Resources"] {
            let u = here.appendingPathComponent(rel).appendingPathComponent("\(name).\(ext)").standardized
            if FileManager.default.fileExists(atPath: u.path) { return try Data(contentsOf: u) }
        }
        throw NSError(domain: "Fixtures", code: 1, userInfo: [NSLocalizedDescriptionKey: "missing \(name).\(ext)"])
    }

    static let feed: ConferenceFeed = try! ConferenceFeed.decode(resource("all", "json"))
    static let meta: DisciplineMeta = try! DisciplineMeta.decode(resource("meta", "json"))
    static let catalog = DisciplineCatalog(tabs: meta.tabs)
    static let index = ConferenceIndex(conferences: feed.conferences, catalog: catalog)

    /// The design mock-up's frozen clock: 2026-12-03 08:46:23 CST.
    static let mockNow = ISO8601.parse("2026-12-03T00:46:23Z")!

    static func conf(_ json: String) -> Conference {
        let dec = JSONDecoder(); dec.keyDecodingStrategy = .convertFromSnakeCase
        return try! dec.decode(Conference.self, from: Data(json.utf8))
    }

    static func simple(id: String, discipline: String = "cs", country: String = "US",
                       start: String = "2027-06-01", end: String = "2027-06-05",
                       deadlines: [(String, String, String?)] = []) -> Conference {
        let dls = deadlines.map { d -> String in
            let tz = d.2.map { "\"\($0)\"" } ?? "null"
            return #"{"type":"\#(d.0)","date":"\#(d.1)","time":"23:59","timezone":\#(tz),"tz_unknown":\#(d.2 == nil),"utc":null}"#
        }.joined(separator: ",")
        return conf(#"""
        {"id":"\#(id)","series_id":"\#(id)","discipline":"\#(discipline)","name":"\#(id.uppercased())","tags":[],
         "year":2027,"start":"\#(start)","end":"\#(end)","city":"X","country":"\#(country)","lat":1,"lon":2,
         "format":"in_person","deadlines":[\#(dls)]}
        """#)
    }
}

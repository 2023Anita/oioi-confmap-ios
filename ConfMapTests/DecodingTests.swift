import XCTest

final class DecodingTests: XCTestCase {
    func testRealFeedDecodes() throws {
        let f = Fixtures.feed
        XCTAssertEqual(f.apiVersion, 1)
        XCTAssertEqual(f.conferences.count, 973)
        // "556 series" = distinct (discipline, series_id) pairs, as the web build counts them
        XCTAssertEqual(Set(f.conferences.map { "\($0.discipline)/\($0.seriesId)" }).count, 556)
        XCTAssertEqual(Set(f.conferences.compactMap(\.countryCode)).count, 61)
        XCTAssertEqual(Set(f.conferences.map(\.id)).count, f.conferences.count, "ids must be unique")
    }

    func testMetaDecodesAndCoversEveryDiscipline() {
        let cat = Fixtures.catalog
        XCTAssertEqual(cat.tabs.map(\.slug), ["medicine", "cs", "life", "physics", "math", "earth", "engineering", "social"])
        for c in Fixtures.feed.conferences {
            XCTAssertNotNil(cat.discipline(cat.top(for: c.discipline)), "unmapped discipline \(c.discipline)")
        }
        XCTAssertEqual(cat.top(for: "anesthesiology"), "medicine")
        XCTAssertEqual(cat.top(for: "cs"), "cs")
        XCTAssertEqual(cat.color(for: "pain"), "#4FF5FF")
        XCTAssertEqual(cat.name(for: "cs", language: "zh-Hans"), "计算机")
        XCTAssertEqual(cat.name(for: "cs", language: "ja"), "情報科学")
        // built-in fallback has the same top-level slugs/colours
        XCTAssertEqual(DisciplineCatalog.builtIn.tabs.map(\.slug), cat.tabs.map(\.slug))
        XCTAssertEqual(DisciplineCatalog.builtIn.tabs.map(\.color), cat.tabs.map(\.color))
    }

    func testEveryDeadlineHasAnInstant() {
        for c in Fixtures.feed.conferences {
            for d in c.deadlines where d.date != nil {
                XCTAssertNotNil(d.instant, "\(c.id) \(d.type)")
            }
        }
    }

    func testUnknownEnumValuesDoNotBreakDecoding() {
        let c = Fixtures.conf(#"""
        {"id":"x","discipline":"new-field","name":"X","year":2030,"format":"metaverse",
         "deadlines":[{"type":"camera_ready","date":"2030-01-01","time":null,"timezone":null}], "tier":"weird", "lat":"n/a"}
        """#)
        XCTAssertEqual(c.format, .inPerson)
        XCTAssertEqual(c.deadlines.first?.type, .other)
        XCTAssertNil(c.tier)
        XCTAssertNil(c.lat)
        XCTAssertEqual(c.seriesId, "x")
        XCTAssertEqual(c.flagAsset, "flag-xx")
    }

    func testRoundTripEncoding() throws {
        let data = try Fixtures.feed.encoded()
        let again = try ConferenceFeed.decode(data)
        XCTAssertEqual(again.conferences, Fixtures.feed.conferences)
    }

    func testRejectsOtherApiVersion() {
        let data = Data(#"{"api_version":2,"conferences":[]}"#.utf8)
        XCTAssertThrowsError(try ConferenceFeed.decode(data))
    }

    func testDisplayNameAndRank() {
        let icml = Fixtures.feed.conferences.first { $0.name == "ICML" && $0.year == 2027 }
        XCTAssertNotNil(icml)
        XCTAssertEqual(icml?.displayName, "ICML 2027")
        XCTAssertEqual(icml?.countryCode, "BR")
        XCTAssertEqual(icml?.rankBadge?.hasPrefix("CCF-A · CORE A*"), true)
    }
}

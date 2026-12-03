import XCTest

final class DeadlineMathTests: XCTestCase {
    /// The app's own zone parser must reproduce every UTC instant the web build computed.
    func testRecomputedInstantsMatchTheWebBuild() {
        var checked = 0
        for c in Fixtures.feed.conferences {
            for d in c.deadlines {
                guard let utc = d.utc, let api = ISO8601.parse(utc), let date = d.date else { continue }
                let mine = ZoneParser.instant(date: date, time: d.time, zone: d.tzUnknown ? nil : d.timezone)
                XCTAssertEqual(mine, api, "\(c.id) \(d.type) \(date) \(d.time ?? "") \(d.timezone ?? "nil")")
                checked += 1
            }
        }
        XCTAssertGreaterThan(checked, 1000)
    }

    func testZoneParsing() {
        XCTAssertEqual(ZoneParser.zone("AoE")?.secondsFromGMT(), -12 * 3600)
        XCTAssertEqual(ZoneParser.zone("AoE (UTC-12)")?.secondsFromGMT(), -12 * 3600)
        XCTAssertEqual(ZoneParser.zone("Anywhere on Earth")?.secondsFromGMT(), -12 * 3600)
        XCTAssertEqual(ZoneParser.zone("UTC")?.secondsFromGMT(), 0)
        XCTAssertEqual(ZoneParser.zone("UTC+0")?.secondsFromGMT(), 0)
        XCTAssertEqual(ZoneParser.zone("UTC+8")?.secondsFromGMT(), 8 * 3600)
        XCTAssertEqual(ZoneParser.zone("UTC−7")?.secondsFromGMT(), -7 * 3600)
        XCTAssertEqual(ZoneParser.zone("GMT+5:30")?.secondsFromGMT(), 19_800)
        XCTAssertEqual(ZoneParser.zone("UTC+0530")?.secondsFromGMT(), 19_800)
        XCTAssertEqual(ZoneParser.zone("Etc/GMT+5")?.secondsFromGMT(for: Date(timeIntervalSince1970: 0)), -5 * 3600)
        XCTAssertEqual(ZoneParser.zone("PT")?.identifier, "America/Los_Angeles")
        XCTAssertEqual(ZoneParser.zone("CST")?.identifier, "Asia/Shanghai")
        XCTAssertEqual(ZoneParser.zone("Asia/Beijing")?.identifier, "Asia/Shanghai")
        XCTAssertNil(ZoneParser.zone(nil))
        XCTAssertNil(ZoneParser.zone("TBD"))
        XCTAssertNil(ZoneParser.zone("local"))
        XCTAssertNil(ZoneParser.zone("Mars/Olympus"))
    }

    func testDSTAwareAbbreviation() {
        // PT in July is PDT (UTC-7), in January PST (UTC-8)
        let summer = ZoneParser.instant(date: "2027-07-01", time: "17:00", zone: "PT")!
        let winter = ZoneParser.instant(date: "2027-01-15", time: "17:00", zone: "PT")!
        XCTAssertEqual(ISO8601.string(summer), "2027-07-02T00:00:00Z")
        XCTAssertEqual(ISO8601.string(winter), "2027-01-16T01:00:00Z")
    }

    func testUnknownZoneUsesEarliestPossibleInstant() {
        // 23:59 on 2027-03-01 read in UTC+14 → 09:59 UTC the same day (the earliest that date ends anywhere)
        let c = Fixtures.simple(id: "tzq", deadlines: [("paper", "2027-03-01", nil)])
        let d = c.deadlines[0]
        XCTAssertTrue(d.tzUnknown)
        XCTAssertNil(d.utc)
        XCTAssertEqual(d.instant.map(ISO8601.string), "2027-03-01T09:59:00Z")
        // and it is earlier than every real zone's reading of that date
        let aoe = ZoneParser.instant(date: "2027-03-01", time: "23:59", zone: "AoE")!
        let kiritimati = ZoneParser.instant(date: "2027-03-01", time: "23:59", zone: "UTC+14")!
        XCTAssertLessThan(d.instant!, aoe)
        XCTAssertEqual(d.instant!, kiritimati)
    }

    func testMissingTimeMeans2359() {
        XCTAssertEqual(ZoneParser.instant(date: "2027-01-14", time: nil, zone: "UTC").map(ISO8601.string), "2027-01-14T23:59:00Z")
    }

    func testCountdown() {
        let now = Fixtures.mockNow
        let cd = Countdown(from: now, to: now.addingTimeInterval(TimeInterval(3_755_557)))
        XCTAssertEqual(cd.days, 43)
        XCTAssertEqual(cd.clock, "11:12:37")
        XCTAssertEqual(Countdown(from: now, to: now.addingTimeInterval(4417)).hoursMinutes, "01:13")
        XCTAssertTrue(Countdown(from: now, to: now.addingTimeInterval(-5)).isOver)
        XCTAssertEqual(Urgency(secondsLeft: 3600), .critical)
        XCTAssertEqual(Urgency(secondsLeft: 3 * 86_400), .soon)
        XCTAssertEqual(Urgency(secondsLeft: 30 * 86_400), .normal)
        XCTAssertEqual(Urgency(secondsLeft: -1), .closed)
        XCTAssertEqual(DeadlineClock.ringFraction(now: now, deadline: now.addingTimeInterval(30 * 86_400)), 0.5, accuracy: 1e-9)
        XCTAssertEqual(DeadlineClock.offsetLabel(seconds: 8 * 3600), "UTC+8")
        XCTAssertEqual(DeadlineClock.offsetLabel(seconds: -(5 * 3600 + 1800)), "UTC-5:30")
    }

    func testMockupICMLNumbers() {
        // Design mock-up: ICML 2027 abstract 1/14 23:59 AoE → 1/15 19:59 Beijing, 43 days left at the frozen clock
        let icml = Fixtures.feed.conferences.first { $0.name == "ICML" && $0.year == 2027 }!
        let next = icml.nextDeadline(after: Fixtures.mockNow)!
        XCTAssertEqual(next.deadline.type, .abstract)
        XCTAssertEqual(next.deadline.timezone, "AoE")
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let comps = cal.dateComponents([.month, .day, .hour, .minute], from: next.at)
        XCTAssertEqual([comps.month, comps.day, comps.hour, comps.minute], [1, 15, 19, 59])
        XCTAssertEqual(Countdown(from: Fixtures.mockNow, to: next.at).days, 43)
    }

    func testNextDeadlineAcrossFeed() {
        let n = DeadlineClock.next(in: Fixtures.feed.conferences, now: Fixtures.mockNow)
        XCTAssertNotNil(n)
        XCTAssertGreaterThan(n!.at, Fixtures.mockNow)
        let rows = DeadlineClock.upcomingRows(Fixtures.feed.conferences, now: Fixtures.mockNow)
        XCTAssertEqual(rows.first?.at, n!.at)
        XCTAssertEqual(rows, rows.sorted { $0.at < $1.at || ($0.at == $1.at && $0.conference.name < $1.conference.name) })
        XCTAssertEqual(Set(rows.map(\.id)).count, rows.count, "row ids unique")
    }
}

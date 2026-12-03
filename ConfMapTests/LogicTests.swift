import XCTest

final class FilterTests: XCTestCase {
    let now = Fixtures.mockNow

    func testDefaultShowsAllDisciplines() {
        let all = Fixtures.index.filter(ConferenceFilter(), now: now)
        let tops = Set(all.map { Fixtures.catalog.top(for: $0.discipline) })
        XCTAssertEqual(tops.count, 8, "default = all disciplines, none emphasised")
        XCTAssertTrue(all.allSatisfy { $0.isUpcoming(at: now) })
    }

    func testDisciplineFilterUsesTopLevel() {
        var f = ConferenceFilter(); f.disciplines = ["medicine"]
        let med = Fixtures.index.filter(f, now: now)
        XCTAssertFalse(med.isEmpty)
        XCTAssertTrue(med.allSatisfy { Fixtures.catalog.top(for: $0.discipline) == "medicine" })
        XCTAssertTrue(med.contains { $0.discipline == "anesthesiology" })
        XCTAssertTrue(med.contains { $0.discipline != "anesthesiology" })
    }

    func testSearchRanksNameMatchFirst() {
        var f = ConferenceFilter(); f.query = "icml"
        let r = Fixtures.index.filter(f, now: now)
        XCTAssertEqual(r.first?.name, "ICML")
        f.query = "里约"   // no Chinese city names in the feed → no crash, likely empty
        _ = Fixtures.index.filter(f, now: now)
        f.query = "rio janeiro"
        XCTAssertTrue(Fixtures.index.filter(f, now: now).contains { $0.name == "ICML" })
        f.query = "zzzzqqq"
        XCTAssertTrue(Fixtures.index.filter(f, now: now).isEmpty)
    }

    func testDiacriticFolding() {
        XCTAssertEqual(Search.norm("Zürich São Paulo"), "zurich sao paulo")
    }

    func testMultiFilter() {
        var f = ConferenceFilter()
        f.disciplines = ["cs"]; f.countries = ["US"]; f.formats = [.inPerson]; f.openOnly = true
        let r = Fixtures.index.filter(f, now: now)
        XCTAssertFalse(r.isEmpty)
        XCTAssertTrue(r.allSatisfy { $0.countryCode == "US" && $0.format == .inPerson && $0.nextDeadline(after: now) != nil })
        f.rankLevels = ["A"]
        let a = Fixtures.index.filter(f, now: now)
        XCTAssertTrue(a.allSatisfy { $0.rank?["ccf"] == "A" })
        XCTAssertLessThan(a.count, r.count)
        XCTAssertEqual(f.activeCount, 5)
    }

    func testRowsScopes() {
        let favs: Set<String> = Set(Fixtures.index.filter(ConferenceFilter(), now: now).prefix(3).map(\.id))
        let all = Fixtures.index.rows(ConferenceFilter(), scope: .all, now: now, favorites: favs)
        let fav = Fixtures.index.rows(ConferenceFilter(), scope: .favorites, now: now, favorites: favs)
        let week = Fixtures.index.rows(ConferenceFilter(), scope: .thisWeek, now: now, favorites: favs)
        XCTAssertTrue(all.allSatisfy { $0.at > now })
        XCTAssertTrue(fav.allSatisfy { favs.contains($0.conference.id) })
        XCTAssertFalse(fav.isEmpty)
        XCTAssertTrue(week.allSatisfy { $0.at <= now.addingTimeInterval(7 * 86_400) })
        var k = ConferenceFilter(); k.kinds = [.abstract]
        XCTAssertTrue(Fixtures.index.rows(k, scope: .all, now: now, favorites: []).allSatisfy { $0.deadline.type == .abstract })
    }

    func testCountryRanking() {
        let list = Fixtures.index.filter(ConferenceFilter(), now: now)
        let rank = Fixtures.index.countryRanking(list)
        XCTAssertEqual(rank.first?.code, "US")
        let total = rank.map(\.count).reduce(0, +)
        XCTAssertLessThanOrEqual(total, list.filter { $0.countryCode != nil }.count)
        XCTAssertGreaterThanOrEqual(total, list.filter { $0.countryCode != nil && $0.hasCoordinate }.count)
        // US anchor = centroid of US venues → somewhere over the continental US
        XCTAssertTrue((25...50).contains(rank[0].lat) && (-125 ... -70).contains(rank[0].lon), "\(rank[0].lat),\(rank[0].lon)")
        XCTAssertEqual(rank, rank.sorted { $0.count != $1.count ? $0.count > $1.count : $0.name < $1.name })
        let us = rank.first!
        XCTAssertEqual(us.shares.map(\.fraction).reduce(0, +), 1, accuracy: 1e-9)
        let counts = Fixtures.index.disciplineCounts(list)
        XCTAssertEqual(counts.values.reduce(0, +), list.count)
    }
}

final class GlobeLayoutTests: XCTestCase {
    func testUnitVectorRoundTrip() {
        for (la, lo) in [(0.0, 0.0), (35.68, 139.69), (-22.9, -43.2), (64.1, -21.9), (-33.9, 151.2)] {
            let v = GlobeMath.unitVector(lat: la, lon: lo)
            XCTAssertEqual(v.length, 1, accuracy: 1e-12)
            let back = GlobeMath.latLon(v)
            XCTAssertEqual(back.lat, la, accuracy: 1e-9)
            XCTAssertEqual(back.lon, lo, accuracy: 1e-9)
        }
        let e = GlobeMath.unitVector(lat: 0, lon: 90)
        XCTAssertEqual(e.x, 1, accuracy: 1e-12)
        XCTAssertEqual(GlobeMath.unitVector(lat: 90, lon: 0).y, 1, accuracy: 1e-12)
    }

    func testVisibility() {
        let cam = Vec3(x: 0, y: 0, z: 3)
        XCTAssertTrue(GlobeMath.isVisible(GlobeMath.unitVector(lat: 0, lon: 0), camera: cam))
        XCTAssertFalse(GlobeMath.isVisible(GlobeMath.unitVector(lat: 0, lon: 180), camera: cam))
        XCTAssertFalse(GlobeMath.isVisible(GlobeMath.unitVector(lat: 0, lon: 80), camera: cam))  // beyond horizon (~70.5°)
        XCTAssertTrue(GlobeMath.isVisible(GlobeMath.unitVector(lat: 0, lon: 60), camera: cam))
    }

    func testSphereMesh() {
        let m = GlobeMath.sphereMesh(segmentsLon: 8, segmentsLat: 4)
        XCTAssertEqual(m.positions.count, 9 * 5 * 3)
        XCTAssertEqual(m.uvs.count, 9 * 5 * 2)
        XCTAssertEqual(m.indices.count, 8 * 4 * 6)
        XCTAssertTrue(m.indices.allSatisfy { Int($0) < 45 })
        // the vertex at uv (0.5, 0.5) is lat 0 lon 0 → +Z
        let i = 2 * 9 + 4
        XCTAssertEqual(m.uvs[i * 2], 0.5); XCTAssertEqual(m.uvs[i * 2 + 1], 0.5)
        XCTAssertEqual(m.positions[i * 3 + 2], 1, accuracy: 1e-6)
        // outward-facing CCW winding: normal of the first equator-adjacent quad points outward
        let t = [Int(m.indices[48 * 0 + 6 * (1 * 8 + 3)]), Int(m.indices[6 * (1 * 8 + 3) + 1]), Int(m.indices[6 * (1 * 8 + 3) + 2])]
        func p(_ k: Int) -> Vec3 { Vec3(x: Double(m.positions[k * 3]), y: Double(m.positions[k * 3 + 1]), z: Double(m.positions[k * 3 + 2])) }
        let a = p(t[0]), b = p(t[1]), c = p(t[2])
        let u = Vec3(x: b.x - a.x, y: b.y - a.y, z: b.z - a.z), w = Vec3(x: c.x - a.x, y: c.y - a.y, z: c.z - a.z)
        let n = Vec3(x: u.y * w.z - u.z * w.y, y: u.z * w.x - u.x * w.z, z: u.x * w.y - u.y * w.x)
        XCTAssertGreaterThan(Vec3.dot(n, a), 0)
    }

    func testUV() {
        let uv = GlobeMath.uv(lat: 90, lon: -180)
        XCTAssertEqual(uv.u, 0); XCTAssertEqual(uv.v, 0)
        XCTAssertEqual(GlobeMath.uv(lat: -90, lon: 180).u, 1)
    }

    func testClusteringMergesOverlapsDeterministically() {
        let pts = [
            ProjectedBadge(id: "US", x: 100, y: 100, depth: 0.2, weight: 50, visible: true),
            ProjectedBadge(id: "CA", x: 110, y: 95, depth: 0.3, weight: 10, visible: true),
            ProjectedBadge(id: "MX", x: 100, y: 200, depth: 0.25, weight: 5, visible: true),
            ProjectedBadge(id: "JP", x: 105, y: 102, depth: 0.9, weight: 30, visible: false),
        ]
        let c = BadgeClusterer.cluster(pts, minDistance: 40)
        XCTAssertEqual(c.count, 2)
        let us = c.first { $0.id == "US" }!
        XCTAssertEqual(us.members, ["US", "CA"])
        XCTAssertEqual(us.total, 60)
        XCTAssertTrue(us.isGroup)
        XCTAssertEqual(c.map(\.id), ["US", "MX"].sorted { a, b in
            (c.first { $0.id == a }!.depth) > (c.first { $0.id == b }!.depth) })
        XCTAssertEqual(BadgeClusterer.cluster(pts.reversed(), minDistance: 40), c, "order-independent")
        XCTAssertEqual(BadgeClusterer.cluster(pts, minDistance: 1).count, 3)
        XCTAssertGreaterThan(BadgeClusterer.diameter(total: 60), BadgeClusterer.diameter(total: 1))
        XCTAssertLessThanOrEqual(BadgeClusterer.diameter(total: 100000), 34 * 1.45)
    }

    func testRingSegments() {
        let s = DisciplineRing.segments([("cs", 0.75), ("medicine", 0.25)])
        XCTAssertEqual(s.count, 2)
        XCTAssertLessThan(s[0].end, s[1].start)
        XCTAssertEqual(DisciplineRing.segments([("cs", 1)]).first?.end, 1)
        XCTAssertTrue(DisciplineRing.segments([]).isEmpty)
    }
}

final class PlanTests: XCTestCase {
    let now = Fixtures.mockNow

    func testReminderPlan() {
        let c = Fixtures.simple(id: "conf", deadlines: [("abstract", "2026-12-20", "UTC"), ("paper", "2026-12-04", "UTC")])
        let plan = ReminderPlanner.plan(favorites: [c], offsets: Set(ReminderOffset.allCases), now: now)
        // paper 2026-12-04 23:59 UTC: 7d-before is in the past → only 1d and 3h; abstract: all three
        XCTAssertEqual(plan.count, 5)
        XCTAssertTrue(plan.allSatisfy { $0.fireAt > now })
        XCTAssertEqual(plan, plan.sorted { $0.fireAt < $1.fireAt })
        XCTAssertEqual(Set(plan.map(\.id)).count, 5)
        let again = ReminderPlanner.plan(favorites: [c], offsets: Set(ReminderOffset.allCases), now: now)
        XCTAssertEqual(plan.map(\.id), again.map(\.id), "ids are stable")
        XCTAssertTrue(ReminderPlanner.plan(favorites: [c], offsets: [], now: now).isEmpty)
        let only3h = ReminderPlanner.plan(favorites: [c], offsets: [.threeHours], now: now)
        XCTAssertEqual(only3h.count, 2)
        XCTAssertEqual(only3h[0].deadline.timeIntervalSince(only3h[0].fireAt), 10_800)
    }

    func testReminderCapAndDiff() {
        let favs = Array(Fixtures.index.filter(ConferenceFilter(), now: now).prefix(80))
        let plan = ReminderPlanner.plan(favorites: favs, offsets: Set(ReminderOffset.allCases), now: now)
        XCTAssertEqual(plan.count, ReminderPlanner.maxPending)
        let pending: Set<String> = Set(plan.prefix(10).map(\.id) + ["dl.gone.paper.1.86400", "other.app.reminder"])
        let d = ReminderPlanner.diff(planned: plan, pendingIds: pending)
        XCTAssertEqual(d.add.count, plan.count - 10)
        XCTAssertEqual(d.remove, ["dl.gone.paper.1.86400"], "only our own stale ids are removed")
    }

    func testLiveActivityCandidate() {
        let soon = Fixtures.simple(id: "soon", deadlines: [("paper", "2026-12-03", "UTC")])   // 23:59 UTC today
        let later = Fixtures.simple(id: "later", deadlines: [("paper", "2026-12-10", "UTC")])
        XCTAssertEqual(LiveActivityPlanner.candidate(favorites: [later, soon], now: now)?.conference.id, "soon")
        XCTAssertNil(LiveActivityPlanner.candidate(favorites: [later], now: now))
        let p = LiveActivityPlanner.progress(now: now, deadline: now.addingTimeInterval(6 * 3600))
        XCTAssertEqual(p, 0.75, accuracy: 1e-9)
    }

    func testTimeline() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
        let a = Fixtures.simple(id: "a", start: "2027-08-02", end: "2027-08-04", deadlines: [("abstract", "2027-01-14", "AoE")])
        let b = Fixtures.simple(id: "b", start: "2027-03-01", end: "2027-03-02", deadlines: [])
        let z = Fixtures.simple(id: "z", start: "2029-03-01", end: "2029-03-02", deadlines: [])
        let rows = TimelinePlanner.rows([a, b, z], year: 2027, now: now, calendar: cal)
        XCTAssertEqual(rows.map(\.conferenceId), ["a", "b"])
        XCTAssertEqual(rows[0].marks.count, 1)
        XCTAssertEqual(rows[0].marks[0].fraction, 14.5 / 365, accuracy: 0.01)
        XCTAssertNotNil(rows[0].meeting)
        XCTAssertTrue(rows[0].meeting!.lowerBound > 0.5)
        XCTAssertEqual(TimelinePlanner.todayFraction(year: 2026, now: now, calendar: cal)!, 336.0 / 365, accuracy: 0.01)
        XCTAssertNil(TimelinePlanner.todayFraction(year: 2027, now: now, calendar: cal))
    }
}

final class StoreTests: XCTestCase {
    func testFavoritesMergeNewestWinsWithTombstones() {
        let t0 = Date(timeIntervalSince1970: 1_000), t1 = t0.addingTimeInterval(10), t2 = t0.addingTimeInterval(20)
        var phone = FavoritesState(); phone.set("icml", added: true, at: t0); phone.set("ddw", added: true, at: t0)
        var ipad = FavoritesState(); ipad.set("icml", added: false, at: t1); ipad.set("neurips", added: true, at: t1)
        phone.set("ddw", added: false, at: t2)
        let m1 = phone.merged(with: ipad), m2 = ipad.merged(with: phone)
        XCTAssertEqual(m1, m2, "merge is commutative")
        XCTAssertEqual(m1.ids, ["neurips"])
        XCTAssertEqual(m1.merged(with: m1), m1, "idempotent")
        // tie → added wins
        var x = FavoritesState(); x.set("k", added: false, at: t0)
        var y = FavoritesState(); y.set("k", added: true, at: t0)
        XCTAssertEqual(x.merged(with: y).ids, ["k"])
        XCTAssertEqual(y.merged(with: x).ids, ["k"])
    }

    func testFavoritesStoreSyncsThroughCloudBacking() {
        let cloud = MemoryBacking()
        let phone = FavoritesStore(local: MemoryBacking(), cloud: cloud)
        XCTAssertTrue(phone.toggle("icml", now: Date(timeIntervalSince1970: 100)))
        let ipad = FavoritesStore(local: MemoryBacking(), cloud: cloud)
        XCTAssertTrue(ipad.contains("icml"))
        XCTAssertFalse(ipad.toggle("icml", now: Date(timeIntervalSince1970: 200)))
        phone.mergeFromCloud(now: Date(timeIntervalSince1970: 201))
        XCTAssertFalse(phone.contains("icml"))
        // works with no iCloud at all
        let offline = FavoritesStore(local: MemoryBacking(), cloud: nil)
        offline.set("a", added: true)
        XCTAssertEqual(offline.ids, ["a"])
    }

    func testTombstonePruning() {
        var s = FavoritesState(); s.set("old", added: false, at: Date(timeIntervalSince1970: 0)); s.set("keep", added: true, at: Date(timeIntervalSince1970: 0))
        let p = s.pruned(now: Date(timeIntervalSince1970: 365 * 86_400))
        XCTAssertNil(p.entries["old"]); XCTAssertNotNil(p.entries["keep"])
    }

    func testSettingsRoundTripAndDefaults() {
        let b = MemoryBacking()
        let d = AppSettings.load(b)
        XCTAssertTrue(d.disciplines.isEmpty, "default = all disciplines")
        XCTAssertFalse(d.onboarded)
        XCTAssertEqual(d.reminderOffsets, Set(ReminderOffset.allCases))
        var s = d; s.disciplines = ["math", "medicine"]; s.onboarded = true; s.reminderOffsets = [.oneDay]
        s.save(b)
        XCTAssertEqual(AppSettings.load(b), s)
        // an older/partial payload keeps defaults for missing keys; unknown theme → night
        b.set(Data(#"{"onboarded":true,"theme":"system"}"#.utf8), forKey: AppSettings.key)
        let partial = AppSettings.load(b)
        XCTAssertTrue(partial.onboarded)
        XCTAssertEqual(partial.theme, .night)
        XCTAssertEqual(partial.reminderOffsets, Set(ReminderOffset.allCases))
    }

    func testWidgetSnapshot() {
        let now = Fixtures.mockNow
        let followed = Fixtures.index.filter(ConferenceFilter(), now: now)
        let none = WidgetSnapshot.build(favorites: [], followed: followed, catalog: Fixtures.catalog, language: "zh-Hans", now: now)
        XCTAssertFalse(none.fromFavorites)
        XCTAssertEqual(none.items.count, WidgetSnapshot.maxItems)
        XCTAssertEqual(none.items, none.items.sorted { $0.at < $1.at })
        let icml = followed.first { $0.name == "ICML" && $0.year == 2027 }!
        let fav = WidgetSnapshot.build(favorites: [icml], followed: followed, catalog: Fixtures.catalog, language: "zh-Hans", now: now)
        XCTAssertTrue(fav.fromFavorites)
        XCTAssertEqual(fav.items.first?.name, "ICML 2027")
        XCTAssertEqual(fav.items.first?.disciplineName, "计算机")
        XCTAssertEqual(fav.items.first?.countryCode, "BR")
        let data = fav.encoded()!
        XCTAssertEqual(WidgetSnapshot.decode(data), fav)
        XCTAssertEqual(fav.upcoming(at: fav.items[0].at).count, fav.items.count - 1)
    }

    func testAPIConfig() {
        XCTAssertEqual(APIConfig.base(from: nil).absoluteString, APIConfig.defaultBase)
        XCTAssertEqual(APIConfig.base(from: "$(CONFMAP_API_BASE)").absoluteString, APIConfig.defaultBase)
        XCTAssertEqual(APIConfig.base(from: "https://conf.example.org/api/v1").absoluteString, "https://conf.example.org/api/v1/")
        XCTAssertEqual(APIConfig.base(from: "http://insecure.example/").absoluteString, APIConfig.defaultBase)
        let b = APIConfig.base(from: nil)
        XCTAssertEqual(APIConfig.url(b, "all.json").absoluteString, "https://oioi-academy.com/conferences/api/v1/all.json")
        XCTAssertEqual(APIConfig.icsSubscription(b, slug: "cs")?.absoluteString, "webcal://oioi-academy.com/conferences/api/v1/ics/cs.ics")
    }

    func testAPIMirrorConfig() {
        XCTAssertEqual(APIConfig.mirror(from: nil).absoluteString, APIConfig.defaultMirror)
        XCTAssertEqual(APIConfig.mirror(from: "$(CONFMAP_API_MIRROR)").absoluteString, APIConfig.defaultMirror)
        XCTAssertEqual(APIConfig.mirror(from: "  ").absoluteString, APIConfig.defaultMirror)
        XCTAssertEqual(APIConfig.mirror(from: "http://raw.example/").absoluteString, APIConfig.defaultMirror)
        XCTAssertEqual(APIConfig.mirror(from: "https://m.example.org/v1").absoluteString, "https://m.example.org/v1/")
        let m = APIConfig.mirror(from: nil)
        XCTAssertEqual(APIConfig.url(m, "all.json").absoluteString,
                       "https://raw.githubusercontent.com/2023Anita/oioi-confmap-ios/main/data/api/v1/all.json")
        XCTAssertEqual(APIConfig.icsSubscription(m, slug: "pain")?.absoluteString,
                       "webcal://raw.githubusercontent.com/2023Anita/oioi-confmap-ios/main/data/api/v1/ics/pain.ics")
        // order: website API first, then the mirror; a mirror equal to the base is dropped
        let eps = APIConfig.endpoints(primary: APIConfig.base(from: nil), mirror: m)
        XCTAssertEqual(eps.map(\.kind), [.web, .mirror])
        XCTAssertEqual(eps.map(\.base), [APIConfig.base(from: nil), m])
        XCTAssertEqual(APIConfig.endpoints(primary: m, mirror: m).map(\.kind), [.web])
        XCTAssertEqual(DataSourceKind.web.titleKey, "官网接口")
        XCTAssertEqual(DataSourceKind.mirror.titleKey, "GitHub 镜像")
        XCTAssertLessThanOrEqual(APIConfig.requestTimeout, 15)
    }

    func testFeedDate() {
        let a = FeedDate.parse("2026-12-02T22:22:41Z")
        XCTAssertNotNil(a)
        XCTAssertEqual(a, FeedDate.parse("2026-12-03T06:22:41+08:00"))
        XCTAssertNotNil(FeedDate.parse("2026-12-02T22:22:41.500Z"))
        XCTAssertNil(FeedDate.parse(nil))
        XCTAssertNil(FeedDate.parse("yesterday"))
        XCTAssertTrue(FeedDate.isOlder("2026-12-01T00:00:00Z", than: "2026-12-02T22:22:41Z"))
        XCTAssertFalse(FeedDate.isOlder("2026-12-03T00:00:00Z", than: "2026-12-02T22:22:41Z"))
        XCTAssertFalse(FeedDate.isOlder("2026-12-02T22:22:41Z", than: "2026-12-02T22:22:41Z"))
        XCTAssertFalse(FeedDate.isOlder(nil, than: "2026-12-02T22:22:41Z"))       // unknown stamps never block
        XCTAssertFalse(FeedDate.isOlder("2026-12-01T00:00:00Z", than: nil))
        XCTAssertTrue(FeedDate.isSame("2026-12-02T22:22:41Z", "2026-12-03T06:22:41+08:00"))
        XCTAssertFalse(FeedDate.isSame(nil, nil))
    }

    func testFeedValidator() throws {
        let data = try Fixtures.resource("all", "json")
        let bundled = try ConferenceFeed.decode(data)
        XCTAssertNotNil(FeedDate.parse(bundled.generated), "bundled snapshot carries an ISO 8601 generated stamp")
        XCTAssertEqual(try FeedValidator.accept(data, current: 973).conferences.count, 973)
        XCTAssertEqual(try FeedValidator.accept(data, current: 973, currentGenerated: bundled.generated).conferences.count, 973)
        let tiny = try ConferenceFeed(conferences: Array(Fixtures.feed.conferences.prefix(10))).encoded()
        XCTAssertThrowsError(try FeedValidator.accept(tiny, current: 973))
        XCTAssertThrowsError(try FeedValidator.accept(Data("{".utf8), current: 0))
        // an older feed (e.g. a lagging mirror) never replaces newer data
        let older = try ConferenceFeed(generated: "2026-01-01T00:00:00Z", conferences: bundled.conferences).encoded()
        XCTAssertThrowsError(try FeedValidator.accept(older, current: 973, currentGenerated: bundled.generated)) { e in
            XCTAssertEqual(e as? FeedError, .stale)
        }
        let newer = try ConferenceFeed(generated: "2030-01-01T00:00:00Z", conferences: bundled.conferences).encoded()
        XCTAssertEqual(try FeedValidator.accept(newer, current: 973, currentGenerated: bundled.generated).generated,
                       "2030-01-01T00:00:00Z")
    }

    func testDataStatus() {
        let at = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertTrue(DataStatus.offline(usingCache: false).isOffline)
        XCTAssertFalse(DataStatus.updated(.mirror, at).isOffline)
        XCTAssertFalse(DataStatus.upToDate(.web, at).isOffline)
        XCTAssertFalse(DataStatus.unknown.isOffline)
        XCTAssertNotEqual(DataStatus.updated(.mirror, at), .updated(.web, at))
    }
}

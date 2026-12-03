// OiOi ConfMap · data loading: bundled snapshot → on-disk cache → network refresh.
//
// 1. First launch / offline: the all.json + meta.json bundled in the app (same files as the web API).
// 2. Refresh tries the online sources in order — the website API (CONFMAP_API_BASE), then the public
//    GitHub mirror (CONFMAP_API_MIRROR, data/api/v1/ in the iOS repo) — 10 s request timeout each.
// 3. A download replaces the current data only if FeedValidator accepts it (decodes, not truncated,
//    `generated` not older than what we have); it is then cached in Application Support.
// 4. ETag / If-None-Match per source, so an unchanged feed costs one tiny 304.
// Info.plist keys ConfMapAPIBase / ConfMapAPIMirror ← Config/ConfMap.xcconfig.

import Foundation

struct LoadedData: Sendable {
    var feed: ConferenceFeed
    var catalog: DisciplineCatalog
    var source: Source
    var fetchedAt: Date?

    enum Source: String, Sendable { case bundled, cache, network }
}

actor DataService {
    static let shared = DataService()

    /// Website API (primary) and the GitHub mirror (fallback).
    nonisolated let base: URL
    nonisolated let mirror: URL
    nonisolated let endpoints: [DataEndpoint]
    private let session: URLSession
    private let fm = FileManager.default
    private let defaults = UserDefaults.standard

    init(base: URL = APIConfig.base(from: Bundle.main.object(forInfoDictionaryKey: "ConfMapAPIBase") as? String),
         mirror: URL = APIConfig.mirror(from: Bundle.main.object(forInfoDictionaryKey: "ConfMapAPIMirror") as? String)) {
        self.base = base
        self.mirror = mirror
        endpoints = APIConfig.endpoints(primary: base, mirror: mirror)
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = APIConfig.requestTimeout
        cfg.timeoutIntervalForResource = APIConfig.resourceTimeout
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.waitsForConnectivity = false
        session = URLSession(configuration: cfg)
    }

    /// Base URL for a source (calendar subscriptions follow the source that last worked).
    nonisolated func base(for kind: DataSourceKind?) -> URL {
        switch kind {
        case .mirror: return mirror
        case .web, .none: return base
        }
    }

    private var cacheDir: URL {
        let d = (try? fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? fm.temporaryDirectory
        let dir = d.appendingPathComponent("ConfMapCache", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private var cacheFile: URL { cacheDir.appendingPathComponent("all.json") }

    // MARK: Load (never fails: bundled data is the floor)

    func loadLocal() -> LoadedData {
        let meta = loadMeta()
        if let d = try? Data(contentsOf: cacheFile),
           let feed = try? ConferenceFeed.decode(d), !feed.conferences.isEmpty {
            let bundled = bundledFeed()
            // An app update can ship a newer snapshot than an old cache: use whichever is newer.
            if FeedDate.isOlder(feed.generated, than: bundled.generated), !bundled.conferences.isEmpty {
                return LoadedData(feed: bundled, catalog: meta, source: .bundled, fetchedAt: nil)
            }
            let at = (try? fm.attributesOfItem(atPath: cacheFile.path))?[.modificationDate] as? Date
            return LoadedData(feed: feed, catalog: meta, source: .cache, fetchedAt: at)
        }
        return LoadedData(feed: bundledFeed(), catalog: meta, source: .bundled, fetchedAt: nil)
    }

    private func bundledFeed() -> ConferenceFeed {
        guard let u = Bundle.main.url(forResource: "all", withExtension: "json"),
              let d = try? Data(contentsOf: u), let f = try? ConferenceFeed.decode(d) else {
            return ConferenceFeed(conferences: [])
        }
        return f
    }

    private func loadMeta() -> DisciplineCatalog {
        for u in [cacheDir.appendingPathComponent("meta.json"), Bundle.main.url(forResource: "meta", withExtension: "json")] {
            if let u, let d = try? Data(contentsOf: u), let m = try? DisciplineMeta.decode(d), !m.tabs.isEmpty {
                return DisciplineCatalog(tabs: m.tabs)
            }
        }
        return .builtIn
    }

    // MARK: Refresh

    enum RefreshResult: Sendable {
        /// New data from this source.
        case updated(LoadedData, DataSourceKind)
        /// This source answered; nothing newer than what the app shows.
        case unchanged(DataSourceKind)
        /// Every online source failed (reasons are for logs only, never shown raw).
        case offline([String])
    }

    private func etagKey(_ kind: DataSourceKind) -> String { "confmap.etag.all.\(kind.rawValue)" }

    func refresh(currentCount: Int, currentGenerated: String?, currentIsCache: Bool) async -> RefreshResult {
        var reasons: [String] = []
        for ep in endpoints {
            if Task.isCancelled { reasons.append("cancelled"); break }
            do {
                var req = URLRequest(url: APIConfig.url(ep.base, "all.json"),
                                     cachePolicy: .reloadIgnoringLocalCacheData,
                                     timeoutInterval: APIConfig.requestTimeout)
                // A 304 only means something when the data on screen is the cache this ETag belongs to.
                if currentIsCache, let etag = defaults.string(forKey: etagKey(ep.kind)) {
                    req.setValue(etag, forHTTPHeaderField: "If-None-Match")
                }
                let (data, resp) = try await session.data(for: req)
                guard let http = resp as? HTTPURLResponse else { reasons.append("\(ep.kind.rawValue): no response"); continue }
                if http.statusCode == 304 { return .unchanged(ep.kind) }
                guard http.statusCode == 200 else { reasons.append("\(ep.kind.rawValue): HTTP \(http.statusCode)"); continue }
                let feed: ConferenceFeed
                do {
                    feed = try FeedValidator.accept(data, current: currentCount, currentGenerated: currentGenerated)
                } catch {
                    reasons.append("\(ep.kind.rawValue): rejected \(error)")
                    continue
                }
                if !FeedDate.isSame(feed.generated, currentGenerated) {
                    try data.write(to: cacheFile, options: .atomic)
                }
                if let etag = http.value(forHTTPHeaderField: "ETag") { defaults.set(etag, forKey: etagKey(ep.kind)) }
                await refreshMeta(from: ep.base)
                if FeedDate.isSame(feed.generated, currentGenerated) { return .unchanged(ep.kind) }
                return .updated(LoadedData(feed: feed, catalog: loadMeta(), source: .network, fetchedAt: Date()), ep.kind)
            } catch {
                reasons.append("\(ep.kind.rawValue): \(error.localizedDescription)")
                if error is CancellationError || (error as? URLError)?.code == .cancelled { break }
            }
        }
        return .offline(reasons)
    }

    /// meta is small; refreshed alongside all.json from the same source (failure keeps the previous one).
    private func refreshMeta(from base: URL) async {
        let req = URLRequest(url: APIConfig.url(base, "meta.json"), cachePolicy: .reloadIgnoringLocalCacheData,
                             timeoutInterval: APIConfig.requestTimeout)
        if let r = try? await session.data(for: req),
           (r.1 as? HTTPURLResponse)?.statusCode == 200, (try? DisciplineMeta.decode(r.0)) != nil {
            try? r.0.write(to: cacheDir.appendingPathComponent("meta.json"), options: .atomic)
        }
    }

    /// Settings → "恢复内置数据": drop the cache.
    func clearCache() {
        try? fm.removeItem(at: cacheDir)
        defaults.removeObject(forKey: "confmap.etag.all")
        for k in DataSourceKind.allCases { defaults.removeObject(forKey: etagKey(k)) }
    }
}

// OiOi ConfMap · data loading: bundled snapshot → on-disk cache → network refresh.
//
// 1. First launch / offline: the all.json + meta.json bundled in the app (same files as the web API).
// 2. Every successful refresh is validated (FeedValidator) and cached in Application Support.
// 3. Refresh uses ETag / If-Modified-Since so an unchanged feed costs one tiny 304.
// The API base URL comes from Info.plist key ConfMapAPIBase ← Config/ConfMap.xcconfig CONFMAP_API_BASE.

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

    let base: URL
    private let session: URLSession
    private let fm = FileManager.default

    init(base: URL = APIConfig.base(from: Bundle.main.object(forInfoDictionaryKey: "ConfMapAPIBase") as? String)) {
        self.base = base
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 20
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.waitsForConnectivity = false
        session = URLSession(configuration: cfg)
    }

    private var cacheDir: URL {
        let d = (try? fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? fm.temporaryDirectory
        let dir = d.appendingPathComponent("ConfMapCache", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    // MARK: Load (never fails: bundled data is the floor)

    func loadLocal() -> LoadedData {
        let meta = loadMeta()
        if let d = try? Data(contentsOf: cacheDir.appendingPathComponent("all.json")),
           let feed = try? ConferenceFeed.decode(d), !feed.conferences.isEmpty {
            let at = (try? fm.attributesOfItem(atPath: cacheDir.appendingPathComponent("all.json").path))?[.modificationDate] as? Date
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

    enum RefreshResult: Sendable { case updated(LoadedData), unchanged, failed(String) }

    func refresh(currentCount: Int) async -> RefreshResult {
        do {
            var req = URLRequest(url: APIConfig.url(base, "all.json"))
            let etagKey = "confmap.etag.all"
            if let etag = UserDefaults.standard.string(forKey: etagKey) { req.setValue(etag, forHTTPHeaderField: "If-None-Match") }
            let (data, resp) = try await session.data(for: req)
            guard let http = resp as? HTTPURLResponse else { return .failed("no response") }
            if http.statusCode == 304 { return .unchanged }
            guard http.statusCode == 200 else { return .failed("HTTP \(http.statusCode)") }
            let feed = try FeedValidator.accept(data, current: currentCount)
            try data.write(to: cacheDir.appendingPathComponent("all.json"), options: .atomic)
            if let etag = http.value(forHTTPHeaderField: "ETag") { UserDefaults.standard.set(etag, forKey: etagKey) }
            // meta is small; refresh it alongside (failure keeps the previous one)
            if let r = try? await session.data(from: APIConfig.url(base, "meta.json")),
               (r.1 as? HTTPURLResponse)?.statusCode == 200, (try? DisciplineMeta.decode(r.0)) != nil {
                try? r.0.write(to: cacheDir.appendingPathComponent("meta.json"), options: .atomic)
            }
            return .updated(LoadedData(feed: feed, catalog: loadMeta(), source: .network, fetchedAt: Date()))
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    /// Settings → "恢复内置数据": drop the cache.
    func clearCache() {
        try? fm.removeItem(at: cacheDir)
        UserDefaults.standard.removeObject(forKey: "confmap.etag.all")
    }
}

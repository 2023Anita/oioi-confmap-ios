// OiOi ConfMap · App Intents (Siri / Shortcuts / Spotlight): "next deadline" and "open conference".
// Reads the same local data the app uses (cache or bundled snapshot); no network needed.

import AppIntents
import Foundation

struct ConferenceEntity: AppEntity, Identifiable {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "会议")
    static let defaultQuery = ConferenceEntityQuery()

    var id: String
    var name: String
    var subtitle: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(subtitle)")
    }

    init(_ c: Conference, language: String) {
        id = c.id
        name = c.displayName
        subtitle = [c.city, c.countryName].compactMap { $0 }.joined(separator: ", ")
    }
}

struct ConferenceEntityQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [ConferenceEntity] {
        let (list, lang) = await IntentData.load()
        return list.filter { identifiers.contains($0.id) }.map { ConferenceEntity($0, language: lang) }
    }

    func entities(matching string: String) async throws -> [ConferenceEntity] {
        let (list, lang) = await IntentData.load()
        let now = Date()
        return list.filter { $0.isUpcoming(at: now) }
            .map { ($0, Search.score($0, query: string)) }
            .filter { $0.1 > 0 }
            .sorted { $0.1 > $1.1 }
            .prefix(20).map { ConferenceEntity($0.0, language: lang) }
    }

    func suggestedEntities() async throws -> [ConferenceEntity] {
        let (list, lang) = await IntentData.load()
        let favs = FavoritesStore(local: DefaultsBacking(SharedStore.defaults), cloud: nil).ids
        let now = Date()
        let pool = list.filter { favs.contains($0.id) }
        let src = pool.isEmpty ? list : pool
        return DeadlineClock.upcomingRows(src, now: now, limit: 10).map { ConferenceEntity($0.conference, language: lang) }
    }
}

@MainActor
enum IntentRouter {
    static var pending: String?
}

enum IntentData {
    static func load() async -> ([Conference], String) {
        let d = await DataService.shared.loadLocal()
        return (d.feed.conferences, AppLocalization.resolvedCode)
    }
}

struct NextDeadlineIntent: AppIntent {
    static let title: LocalizedStringResource = "下一个截稿"
    static let description = IntentDescription("告诉你收藏（或关注学科）里最近的一个截稿还剩多久。")

    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<String> {
        let (list, _) = await IntentData.load()
        let now = Date()
        let favs = FavoritesStore(local: DefaultsBacking(SharedStore.defaults), cloud: nil).ids
        let settings = AppSettings.load(DefaultsBacking(SharedStore.defaults))
        let catalog = DisciplineCatalog.builtIn
        let favList = list.filter { favs.contains($0.id) }
        let followed = settings.disciplines.isEmpty ? list : list.filter { settings.disciplines.contains(catalog.top(for: $0.discipline)) }
        guard let n = DeadlineClock.next(in: favList.isEmpty ? followed : favList, now: now) else {
            return .result(value: "", dialog: IntentDialog(stringLiteral: LS("暂时没有即将到来的截稿")))
        }
        let cd = Countdown(from: now, to: n.at)
        let when = n.at.formatted(.dateTime.month().day().hour().minute().locale(AppLocalization.locale))
        let kind = LS(n.deadline.type.titleKey)
        let text = cd.days >= 1
            ? L("\(n.conference.displayName) \(kind)截稿还有 \(cd.days) 天（\(when)）")
            : L("\(n.conference.displayName) \(kind)截稿还有 \(cd.hours) 小时 \(cd.minutes) 分（\(when)）")
        return .result(value: text, dialog: IntentDialog(stringLiteral: text))
    }
}

struct OpenConferenceIntent: AppIntent {
    static let title: LocalizedStringResource = "打开会议"
    static let description = IntentDescription("在 OiOi ConfMap 中打开会议的全息卡片。")
    static let openAppWhenRun = true

    @Parameter(title: "会议")
    var conference: ConferenceEntity

    @MainActor
    func perform() async throws -> some IntentResult {
        IntentRouter.pending = conference.id   // picked up on launch if the app was not running
        NotificationCenter.default.post(name: .confMapOpenConference, object: conference.id)
        return .result()
    }
}

struct ConfMapShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: NextDeadlineIntent(),
                    phrases: ["\(.applicationName) 下一个截稿", "Next deadline in \(.applicationName)", "\(.applicationName) 次の締切",
                              "\(.applicationName) 다음 마감", "Próximo plazo en \(.applicationName)", "Prochaine échéance dans \(.applicationName)"],
                    shortTitle: "下一个截稿", systemImageName: "hourglass")
        AppShortcut(intent: OpenConferenceIntent(),
                    phrases: ["用 \(.applicationName) 打开 \(\.$conference)", "Open \(\.$conference) in \(.applicationName)", "\(.applicationName) で \(\.$conference) を開く",
                              "\(.applicationName)에서 \(\.$conference) 열기", "Abrir \(\.$conference) en \(.applicationName)", "Ouvrir \(\.$conference) dans \(.applicationName)"],
                    shortTitle: "打开会议", systemImageName: "globe")
    }
}

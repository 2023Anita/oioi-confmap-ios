// OiOi ConfMap · 会议地图 / 学会マップ
// Made by Lixin Yin · OiOi MedAI Academy. Code: MIT License.

import CoreSpotlight
import SwiftUI
import UserNotifications

@main
struct ConfMapApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model = AppModel()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .id(model.language)
                .environment(model)
                .environment(\.locale, AppLocalization.locale)
                .environment(\.oledTheme, model.settings.theme == .oled)
                .preferredColorScheme(.dark)
                .task {
                    await model.bootstrap()
                    if let id = IntentRouter.pending { IntentRouter.pending = nil; model.open(conferenceId: id) }
                }
                .onOpenURL { model.handle(url: $0) }
                .onContinueUserActivity(CSSearchableItemActionType) { act in
                    if let id = act.userInfo?[CSSearchableItemActivityIdentifier] as? String { model.open(conferenceId: id) }
                }
                .onReceive(NotificationCenter.default.publisher(for: .confMapOpenConference)) { n in
                    if let id = n.object as? String { IntentRouter.pending = nil; model.open(conferenceId: id) }
                }
                .onChange(of: phase) { _, p in
                    if p == .active { model.now = Date(); Task { await model.refresh(force: false) } }
                }
        }
    }
}

extension Notification.Name {
    /// Posted by notification taps and App Intents (object = conference id).
    static let confMapOpenConference = Notification.Name("confmap.open.conference")
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async
        -> UNNotificationPresentationOptions { [.banner, .sound, .list] }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        if let id = response.notification.request.content.userInfo["conference"] as? String {
            await MainActor.run { NotificationCenter.default.post(name: .confMapOpenConference, object: id) }
        }
    }
}

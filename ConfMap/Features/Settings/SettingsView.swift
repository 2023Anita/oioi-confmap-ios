// OiOi ConfMap · 设置: disciplines, reminders, Live Activity, language, theme, simple mode,
// data source & licences, report an error, privacy, credits.

import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var notificationsDenied = false

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            Form {
                Section {
                    Button { model.pickerDraft = nil; model.showPicker = true } label: {
                        HStack {
                            Text("关注的学科").foregroundStyle(DesignTokens.Colors.ink).lineLimit(1).layoutPriority(1)
                            Spacer()
                            Text(verbatim: disciplineSummary).foregroundStyle(DesignTokens.Colors.muted).lineLimit(1)
                            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(DesignTokens.Colors.muted)
                        }
                    }
                } footer: { Text("默认显示全部学科。只影响默认筛选和小组件，随时可改。") }

                Section {
                    Toggle("收藏会议截稿提醒", isOn: $model.settings.remindersEnabled)
                    if model.settings.remindersEnabled {
                        ForEach(ReminderOffset.allCases.sorted(by: >), id: \.self) { o in
                            Toggle(LocalizedStringKey(o.titleKey), isOn: Binding(
                                get: { model.settings.reminderOffsets.contains(o) },
                                set: { on in
                                    if on { model.settings.reminderOffsets.insert(o) } else { model.settings.reminderOffsets.remove(o) }
                                }))
                            .padding(.leading, 8)
                        }
                    }
                    Toggle("截稿前 24 小时显示实时活动（灵动岛）", isOn: $model.settings.liveActivityEnabled)
                    if notificationsDenied {
                        Button("通知已关闭，前往系统设置开启") {
                            if let u = URL(string: UIApplication.openSettingsURLString) { openURL(u) }
                        }
                    }
                } header: { Text("提醒") } footer: { Text("提醒全部在本机计算和发送，不经过任何服务器。") }

                Section {
                    LanguagePicker()
                    Picker("主题", selection: $model.settings.theme) {
                        ForEach(AppTheme.allCases, id: \.self) { Text(LocalizedStringKey($0.titleKey)).tag($0) }
                    }
                    Toggle(isOn: $model.settings.simpleMode) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("简洁模式")
                            Text("平面地图、无全息动效，更省电。系统“减弱动态效果”开启时自动生效。")
                                .font(.caption).foregroundStyle(DesignTokens.Colors.muted)
                        }
                    }
                } header: { Text("显示") } footer: { Text("语言切换后立即生效；会议名称保持原文。") }

                Section {
                    LabeledContent("数据版本") { Text(verbatim: dataVersionText).monospacedDigit() }
                    LabeledContent("来源") { Text(LocalizedStringKey(sourceKey)) }
                    LabeledContent("会议数") { Text(verbatim: "\(model.index.conferences.count)") }
                    Button {
                        Task { await model.refresh(force: true) }
                    } label: {
                        HStack {
                            Text("立即更新数据")
                            Spacer()
                            if model.refreshing { ProgressView().accessibilityLabel(Text("正在更新")) }
                        }
                    }
                    .disabled(model.refreshing)
                    DataStatusLine()
                    Button("恢复为内置数据") { Task { await model.resetToBundled() } }
                    NavigationLink("订阅学科日历（.ics）") { CalendarFeedsView() }
                    NavigationLink("数据来源与许可") { AcknowledgementsView() }
                } header: { Text("数据") } footer: {
                    Text("优先使用官网接口，不可用时自动改用 GitHub 镜像；都连不上时使用内置数据。")
                }

                Section {
                    Button("推荐新会议") { openURL(IssueLinks.newConference()) }
                    Button("报告数据错误") { openURL(IssueLinks.dataError(nil)) }
                    Button("邮件联系开发者") { openURL(reportURL()) }
                    NavigationLink("隐私") { PrivacyView() }
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: "Made by Lixin Yin · OiOi MedAI Academy")
                        Text(verbatim: "OiOi ConfMap \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                    }
                    .font(.footnote).padding(.top, 8)
                }
            }
            .scrollContentBackground(.hidden)
            .tabBarClearance()
            .background(DesignTokens.screenBackground)
            .navigationTitle(Text("设置"))
            .task { notificationsDenied = await NotificationService.authorizationDenied() }
        }
    }

    private var disciplineSummary: String {
        let s = model.settings.disciplines
        if s.isEmpty { return LS("全部学科") }
        return model.catalog.tabs.filter { s.contains($0.slug) }.map { $0.names.pick(model.language) }.joined(separator: "、")
    }

    private var sourceKey: String {
        switch model.dataSource {
        case .bundled: return "内置快照"
        case .cache, .network: return model.onlineSource?.titleKey ?? "本机缓存"
        }
    }

    private var dataVersionText: String {
        guard let d = FeedDate.parse(model.dataGenerated) else { return model.dataGenerated ?? "—" }
        return d.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(model.locale))
    }

    private func reportURL() -> URL {
        var c = URLComponents()
        c.scheme = "mailto"
        c.path = "ylx3020129@gmail.com"
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        c.queryItems = [
            URLQueryItem(name: "subject", value: "OiOi ConfMap – \(LS("数据纠错"))"),
            URLQueryItem(name: "body", value: "\(LS("会议名称/链接："))\n\(LS("哪里不对："))\n\(LS("正确信息与来源："))\n\n— iOS app \(v), data \(model.dataGenerated ?? "")"),
        ]
        return c.url ?? URL(string: "mailto:ylx3020129@gmail.com")!
    }
}

/// One calm line under 立即更新数据: where the data came from and when, or a neutral offline note.
/// Never a raw HTTP error.
struct DataStatusLine: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        switch model.dataStatus {
        case .unknown:
            EmptyView()
        case .updated(let kind, let at):
            let source = LS(kind.titleKey), time = format(at)
            line(Text("已更新：\(source) · \(time)"), icon: "checkmark.circle")
        case .upToDate(let kind, let at):
            let source = LS(kind.titleKey), time = format(at)
            line(Text("已是最新：\(source) · \(time)"), icon: "checkmark.circle")
        case .offline(let usingCache):
            let date = dataDate
            if usingCache {
                line(Text("在线数据暂不可用，正在使用本机缓存（\(date)）"), icon: "icloud.slash")
            } else {
                line(Text("在线数据暂不可用，正在使用内置数据（\(date)）"), icon: "icloud.slash")
            }
        }
    }

    private func line(_ text: Text, icon: String) -> some View {
        Label { text } icon: { Image(systemName: icon) }
            .font(.caption)
            .foregroundStyle(DesignTokens.Colors.muted)
    }

    private func format(_ d: Date) -> String {
        d.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(model.locale))
    }

    private var dataDate: String {
        guard let d = FeedDate.parse(model.dataGenerated) else { return model.dataGenerated ?? "—" }
        return d.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(model.locale))
    }
}

/// 语言: 跟随系统 + the six languages, each in its own name. Applies immediately (AppModel.setLanguage).
struct LanguagePicker: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Picker(selection: Binding(get: { model.languageChoice }, set: { model.setLanguage($0) })) {
            ForEach(AppLanguageChoice.allCases) { c in
                if let name = c.autonym {
                    Text(verbatim: name).tag(c)
                } else {
                    Text("跟随系统").tag(c)
                }
            }
        } label: {
            Label { Text("语言") } icon: { Image(systemName: "globe") }
        }
    }
}

/// Compact language menu for the first-launch screen (globe button, current language in its own name).
struct LanguageMenu: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Menu {
            Picker(selection: Binding(get: { model.languageChoice }, set: { model.setLanguage($0) })) {
                ForEach(AppLanguageChoice.allCases) { c in
                    if let name = c.autonym { Text(verbatim: name).tag(c) } else { Text("跟随系统").tag(c) }
                }
            } label: { Text("语言") }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "globe")
                Text(verbatim: AppLocalization.language.autonym).lineLimit(1)
                Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold))
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(DesignTokens.Colors.ink)
            .padding(.horizontal, 12).frame(height: 32)
            .glassCard(cornerRadius: 16)
        }
        .accessibilityLabel(Text("语言"))
    }
}

struct CalendarFeedsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    var body: some View {
        List {
            Section {
                ForEach([("all", LS("全部学科"))] + model.catalog.tabs.map { ($0.slug, $0.names.pick(model.language)) }, id: \.0) { slug, name in
                    Button {
                        if let u = APIConfig.icsSubscription(model.feedBase, slug: slug) { openURL(u) }
                    } label: { Label { Text(verbatim: name) } icon: { Image(systemName: "calendar.badge.plus") } }
                }
            } footer: { Text("订阅后，系统日历会定期从网站更新截稿日期；与本 App 的收藏提醒相互独立。") }
        }
        .scrollContentBackground(.hidden)
        .tabBarClearance()
        .background(DesignTokens.screenBackground)
        .navigationTitle(Text("订阅学科日历（.ics）"))
    }
}

struct PrivacyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("不收集任何数据").font(DesignTokens.Typography.title)
                Text("OiOi ConfMap 没有账号、没有统计、没有广告、没有第三方 SDK。收藏、设置和提醒只保存在本机；如果你登录了 iCloud，收藏会通过你自己的 iCloud 键值存储在你的设备之间同步，开发者无法看到。")
                Text("App 只会下载公开的会议列表（与网页版相同的开放 API，或它在 GitHub 上的公开镜像）。加入日历只请求“仅添加”权限，不会读取你的日程。")
            }
            .font(.system(size: 15))
            .foregroundStyle(DesignTokens.Colors.ink)
            .padding(DesignTokens.Spacing.page)
            .readableColumn()
        }
        .tabBarClearance()
        .background(DesignTokens.screenBackground)
        .navigationTitle(Text("隐私"))
    }
}

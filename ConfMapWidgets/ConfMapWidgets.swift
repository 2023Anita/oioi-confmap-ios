// OiOi ConfMap · widgets: small (next deadline countdown), medium (next 3), lock-screen accessories
// (days left), and the Live Activity / Dynamic Island for the last 24 h before a favourite's deadline.
// Data: WidgetSnapshot written by the app into the App Group (no network in the extension).

import ActivityKit
import SwiftUI
import WidgetKit

@main
struct ConfMapWidgetBundle: WidgetBundle {
    init() { AppLocalization.install() }

    var body: some Widget {
        NextDeadlineWidget()
        UpcomingWidget()
        DaysLeftAccessoryWidget()
        DeadlineLiveActivity()
    }
}

// MARK: - Timeline

struct SnapshotEntry: TimelineEntry {
    var date: Date
    var snapshot: WidgetSnapshot?
    var items: [WidgetSnapshot.Item] { snapshot?.upcoming(at: date) ?? [] }
}

struct SnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry { SnapshotEntry(date: .now, snapshot: .preview) }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        completion(SnapshotEntry(date: .now, snapshot: SharedStore.readSnapshot() ?? .preview))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        let snap = SharedStore.readSnapshot()
        let now = Date()
        // an entry now, one when each of the next deadlines passes (so it drops off), and hourly
        // entries for the "N days" text; WidgetKit's Text(timerInterval:) ticks the seconds itself.
        var dates: Set<Date> = [now]
        for it in (snap?.upcoming(at: now) ?? []).prefix(6) { dates.insert(it.at.addingTimeInterval(1)) }
        for h in 1...12 { dates.insert(now.addingTimeInterval(Double(h) * 3600)) }
        let entries = dates.sorted().prefix(20).map { SnapshotEntry(date: $0, snapshot: snap) }
        completion(Timeline(entries: Array(entries), policy: .after(now.addingTimeInterval(12 * 3600))))
    }
}

extension WidgetSnapshot {
    static var preview: WidgetSnapshot {
        let now = Date()
        return WidgetSnapshot(generated: now, fromFavorites: true, items: [
            .init(id: "icml27", name: "ICML 2027", shortName: "ICML", kind: .abstract, at: now.addingTimeInterval(43 * 86_400),
                  countryCode: "BR", disciplineColor: "#A78BFA", disciplineName: LS("计算机"), city: "Rio de Janeiro", url: nil),
            .init(id: "ddw27", name: "DDW 2027", shortName: "DDW", kind: .abstract, at: now.addingTimeInterval(4417),
                  countryCode: "US", disciplineColor: "#4FF5FF", disciplineName: LS("医学"), city: "Washington DC", url: nil),
            .init(id: "egu27", name: "EGU General Assembly", shortName: "EGU", kind: .abstract, at: now.addingTimeInterval(40 * 86_400),
                  countryCode: "AT", disciplineColor: "#7CC8FF", disciplineName: LS("地球与环境"), city: "Vienna", url: nil),
        ].sorted { $0.at < $1.at })
    }
}

// MARK: - Shared bits

private struct WidgetBackground: View {
    var body: some View {
        LinearGradient(colors: [Color(hex: "#0E2A44"), Color(hex: "#151A4A")], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

private struct CountdownText: View {
    let at: Date
    let now: Date
    var size: CGFloat
    var body: some View {
        let left = at.timeIntervalSince(now)
        if left < 86_400 {
            Text(timerInterval: now...max(now, at), countsDown: true, showsHours: true)
                .font(.system(size: size, weight: .heavy, design: .rounded)).monospacedDigit()
                .foregroundStyle(DesignTokens.Colors.danger)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(verbatim: "\(Int(left / 86_400))").font(.system(size: size, weight: .heavy, design: .rounded)).monospacedDigit()
                Text("天").font(.system(size: size * 0.4, weight: .bold))
            }
            .foregroundStyle(.white)
        }
    }
}

private func ringFraction(_ at: Date, _ now: Date) -> Double { DeadlineClock.ringFraction(now: now, deadline: at) }

// MARK: - Small: next deadline

struct NextDeadlineWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "confmap.next", provider: SnapshotProvider()) { e in
            SmallView(entry: e).containerBackground(for: .widget) { WidgetBackground() }
                .environment(\.locale, AppLocalization.locale)
        }
        .configurationDisplayName(Text("下一个截稿"))
        .description(Text("收藏会议（没有收藏时为关注学科）里最近的截稿倒计时。"))
        .supportedFamilies([.systemSmall])
    }
}

private struct SmallView: View {
    let entry: SnapshotEntry
    var body: some View {
        if let it = entry.items.first {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    FlagCircle(code: it.countryCode, size: 22)
                    Text(verbatim: it.shortName).font(.system(size: 15, weight: .bold)).lineLimit(1)
                    Spacer(minLength: 0)
                    Text(LocalizedStringKey(it.kind.titleKey)).font(.system(size: 11, weight: .bold)).foregroundStyle(DesignTokens.Colors.cyan)
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
                CountdownText(at: it.at, now: entry.date, size: 34).lineLimit(1).minimumScaleFactor(0.6)
                Text(it.at, format: .dateTime.month().day().hour().minute())
                    .font(.system(size: 11, weight: .semibold)).foregroundStyle(DesignTokens.Colors.muted)
                Spacer(minLength: 0)
                HStack {
                    Spacer()
                    CountdownRing(fraction: ringFraction(it.at, entry.date),
                                  color: it.at.timeIntervalSince(entry.date) < 86_400 ? DesignTokens.Colors.danger : DesignTokens.Colors.cyan,
                                  lineWidth: 4).frame(width: 30, height: 30)
                }
            }
            .foregroundStyle(.white)
            .widgetURL(DeepLink.conference(it.id))
        } else {
            EmptyWidget()
        }
    }
}

private struct EmptyWidget: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: "star").foregroundStyle(DesignTokens.Colors.cyan)
            Text("打开 App 收藏会议").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                .lineLimit(3).minimumScaleFactor(0.8)
        }
        .widgetURL(DeepLink.deadlines)
    }
}

// MARK: - Medium: next 3

struct UpcomingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "confmap.upcoming", provider: SnapshotProvider()) { e in
            MediumView(entry: e).containerBackground(for: .widget) { WidgetBackground() }
                .environment(\.locale, AppLocalization.locale)
        }
        .configurationDisplayName(Text("即将截稿"))
        .description(Text("接下来的 3 个截稿。"))
        .supportedFamilies([.systemMedium])
    }
}

private struct MediumView: View {
    let entry: SnapshotEntry
    var body: some View {
        let items = Array(entry.items.prefix(3))
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("即将截稿").font(.system(size: 15, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 6)
                Text(entry.snapshot?.fromFavorites == true ? "已收藏" : "关注学科").font(.system(size: 11, weight: .bold))
                    .foregroundStyle(DesignTokens.Colors.cyan)
            }
            if items.isEmpty { EmptyWidget() }
            ForEach(items) { it in
                Link(destination: DeepLink.conference(it.id)) {
                    HStack(spacing: 8) {
                        FlagCircle(code: it.countryCode, size: 22)
                        Text(verbatim: it.name).font(.system(size: 14, weight: .semibold)).lineLimit(1).layoutPriority(1)
                        Text(verbatim: it.disciplineName).font(.system(size: 10, weight: .bold))
                            .lineLimit(1).truncationMode(.tail).frame(maxWidth: 96)
                            .padding(.horizontal, 5).padding(.vertical, 1)
                            .foregroundStyle(DesignTokens.Colors.onCyan)
                            .background(RoundedRectangle(cornerRadius: 5).fill(Color(hex: it.disciplineColor)))
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        CountdownText(at: it.at, now: entry.date, size: 15).lineLimit(1)
                    }
                }
                if it.id != items.last?.id { Divider().overlay(Color.white.opacity(0.12)) }
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
    }
}

// MARK: - Lock screen accessories

struct DaysLeftAccessoryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "confmap.accessory", provider: SnapshotProvider()) { e in
            AccessoryView(entry: e).containerBackground(for: .widget) { Color.clear }
                .environment(\.locale, AppLocalization.locale)
        }
        .configurationDisplayName(Text("截稿天数"))
        .description(Text("锁屏上显示下一个截稿还剩几天。"))
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

private struct AccessoryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SnapshotEntry
    var body: some View {
        if let it = entry.items.first {
            let left = it.at.timeIntervalSince(entry.date)
            let days = Int(left / 86_400)
            switch family {
            case .accessoryCircular:
                Gauge(value: ringFraction(it.at, entry.date)) {
                    Text(verbatim: it.shortName)
                } currentValueLabel: {
                    if left < 86_400 { Text(verbatim: "\(Int(left / 3600))h") } else { Text(verbatim: "\(days)") }
                }
                .gaugeStyle(.accessoryCircularCapacity)
                .widgetURL(DeepLink.conference(it.id))
            case .accessoryInline:
                Text(verbatim: left < 86_400 ? "\(it.shortName) · \(Int(left / 3600))h" : "\(it.shortName) · \(days)d")
            default:
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: it.name).font(.headline).lineLimit(1)
                    HStack(spacing: 4) {
                        Text(LocalizedStringKey(it.kind.titleKey))
                        if left < 86_400 { Text(timerInterval: entry.date...it.at, countsDown: true) }
                        else { Text("\(days) 天") }
                    }
                    Text(it.at, format: .dateTime.month().day().hour().minute()).font(.caption2)
                }
                .widgetURL(DeepLink.conference(it.id))
            }
        } else {
            Image(systemName: "hourglass")
        }
    }
}

// MARK: - Live Activity + Dynamic Island

struct DeadlineLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: DeadlineActivityAttributes.self) { ctx in
            LockScreenActivity(attrs: ctx.attributes, state: ctx.state)
                .environment(\.locale, AppLocalization.locale)
                .activityBackgroundTint(Color.black.opacity(0.85))
                .activitySystemActionForegroundColor(DesignTokens.Colors.cyan)
                .widgetURL(DeepLink.conference(ctx.attributes.conferenceId))
        } dynamicIsland: { ctx in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    FlagCircle(code: ctx.attributes.countryCode, size: 44, ring: DesignTokens.Colors.cyan.opacity(0.7))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    timer(ctx.state).font(.system(size: 30, weight: .heavy, design: .rounded)).monospacedDigit()
                        .foregroundStyle(DesignTokens.Colors.danger).frame(maxWidth: 140)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: ctx.attributes.name).font(.system(size: 17, weight: .bold)).lineLimit(1)
                        Text("\(ctx.state.kindTitle)截稿").font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary)
                            .lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .environment(\.locale, AppLocalization.locale)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        ProgressView(timerInterval: ctx.state.deadline.addingTimeInterval(-LiveActivityPlanner.window)...ctx.state.deadline,
                                     countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }
                            .tint(DesignTokens.Colors.danger)
                        if let s = ctx.attributes.submissionURL, let u = URL(string: s) {
                            Link(destination: u) { Text("提交入口").font(.system(size: 13, weight: .bold)).foregroundStyle(DesignTokens.Colors.cyan) }
                        }
                    }
                }
            } compactLeading: {
                FlagCircle(code: ctx.attributes.countryCode, size: 22)
            } compactTrailing: {
                timer(ctx.state).font(.system(size: 14, weight: .bold)).monospacedDigit()
                    .foregroundStyle(DesignTokens.Colors.danger).frame(maxWidth: 64)
            } minimal: {
                Image(systemName: "hourglass").foregroundStyle(DesignTokens.Colors.danger)
            }
            .widgetURL(DeepLink.conference(ctx.attributes.conferenceId))
            .keylineTint(DesignTokens.Colors.cyan)
        }
    }

    @ViewBuilder private func timer(_ s: DeadlineActivityAttributes.ContentState) -> some View {
        if s.closed || s.deadline <= Date() { Text("已截止") }
        else { Text(timerInterval: Date()...s.deadline, countsDown: true, showsHours: true) }
    }
}

private struct LockScreenActivity: View {
    let attrs: DeadlineActivityAttributes
    let state: DeadlineActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                FlagCircle(code: attrs.countryCode, size: 46, ring: DesignTokens.Colors.cyan.opacity(0.7))
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: attrs.name).font(.system(size: 19, weight: .bold)).lineLimit(1)
                    HStack(spacing: 4) {
                        Text("\(state.kindTitle)截稿").lineLimit(1).minimumScaleFactor(0.8)
                        Text(verbatim: "·")
                        Text(state.deadline, format: .dateTime.hour().minute())
                    }
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    if state.closed || state.deadline <= Date() {
                        Text("已截止").font(.system(size: 26, weight: .heavy))
                    } else {
                        Text(timerInterval: Date()...state.deadline, countsDown: true, showsHours: true)
                            .font(.system(size: 34, weight: .heavy, design: .rounded)).monospacedDigit()
                            .multilineTextAlignment(.trailing)
                    }
                    Text("剩余").font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(DesignTokens.Colors.danger)
            }
            ProgressView(timerInterval: state.deadline.addingTimeInterval(-LiveActivityPlanner.window)...state.deadline,
                         countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }
                .tint(DesignTokens.Colors.danger)
            HStack {
                Text(verbatim: attrs.subtitle).font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(1)
                Spacer()
                if let s = attrs.submissionURL, let u = URL(string: s) {
                    Link(destination: u) {
                        Text("提交入口").font(.system(size: 13, weight: .bold)).foregroundStyle(DesignTokens.Colors.cyan)
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(Capsule().fill(DesignTokens.Colors.cyan.opacity(0.15)))
                    }
                }
            }
        }
        .foregroundStyle(.white)
        .padding(16)
    }
}

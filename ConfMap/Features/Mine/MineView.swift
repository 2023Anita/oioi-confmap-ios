// OiOi ConfMap · 我的 tab: favourites (synced through the user's own iCloud key-value store),
// and a year Gantt timeline of meetings + deadline markers.

import SwiftUI

struct MineView: View {
    @Environment(AppModel.self) private var model
    @State private var year = Calendar.current.component(.year, from: Date())

    var body: some View {
        NavigationStack {
            ZStack {
                DesignTokens.screenBackground
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        favorites
                        timeline
                        syncNote
                    }
                    .padding(.horizontal, DesignTokens.Spacing.page)
                    .padding(.bottom, 30)
                    .readableColumn()
                }
                .tabBarClearance()
            }
            .navigationTitle(Text("我的"))
        }
    }

    private var favs: [Conference] {
        model.favoriteConferences.sorted {
            let a = $0.nextDeadline(after: model.now)?.at ?? $0.startDate ?? .distantFuture
            let b = $1.nextDeadline(after: model.now)?.at ?? $1.startDate ?? .distantFuture
            return a < b
        }
    }

    @ViewBuilder private var favorites: some View {
        HStack {
            Text("已收藏").font(DesignTokens.Typography.title)
            Text(verbatim: "\(model.favoriteIds.count)").font(DesignTokens.Typography.mono(15)).foregroundStyle(DesignTokens.Colors.muted)
            Spacer()
        }
        if favs.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Label("还没有收藏", systemImage: "star").font(.system(size: 16, weight: .semibold))
                Text("在全息卡片上点“收藏”。截稿前 7 天、1 天、3 小时会在本机提醒你，最后 24 小时还会出现在灵动岛。")
                    .font(.system(size: 14)).foregroundStyle(DesignTokens.Colors.muted)
            }
            .padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .glassCard()
        } else {
            VStack(spacing: 0) {
                ForEach(favs) { c in
                    Button { Haptics.open(); withAnimation(.smooth) { model.selected = c } } label: {
                        ConferenceListRow(conference: c).padding(.vertical, 10).padding(.horizontal, 14)
                    }
                    .buttonStyle(.plain)
                    .contextMenu { Button(role: .destructive) { model.toggleFavorite(c) } label: { Label("取消收藏", systemImage: "star.slash") } }
                    if c.id != favs.last?.id { Divider().overlay(Color.white.opacity(0.08)).padding(.leading, 32) }
                }
            }
            .glassCard()
        }
    }

    @ViewBuilder private var timeline: some View {
        let source = favs.isEmpty ? Array(model.followed.prefix(40)) : favs
        let rows = TimelinePlanner.rows(source, year: year, now: model.now)
        HStack {
            Text("年度时间轴").font(DesignTokens.Typography.title)
            Spacer()
            Button { year -= 1 } label: { Image(systemName: "chevron.left") }.accessibilityLabel(Text("上一年"))
            Text(verbatim: String(year)).font(DesignTokens.Typography.mono(16, .bold))
            Button { year += 1 } label: { Image(systemName: "chevron.right") }.accessibilityLabel(Text("下一年"))
        }
        .foregroundStyle(DesignTokens.Colors.ink)
        if favs.isEmpty {
            Text("收藏会议后，这里只显示你的会议；现在显示你关注学科的前 40 场。")
                .font(.system(size: 13)).foregroundStyle(DesignTokens.Colors.muted)
        }
        GanttView(rows: rows, today: TimelinePlanner.todayFraction(year: year, now: model.now),
                  colorFor: { model.disciplineColor($0) }) { id in
            if let c = model.index.conference(id: id) { withAnimation(.smooth) { model.selected = c } }
        }
        .padding(14)
        .glassCard()
    }

    private var syncNote: some View {
        Label {
            Text(FileManager.default.ubiquityIdentityToken != nil ? "收藏通过你自己的 iCloud 在设备间同步" : "未登录 iCloud：收藏只保存在本机")
        } icon: { Image(systemName: "icloud") }
        .font(.system(size: 12)).foregroundStyle(DesignTokens.Colors.muted)
    }
}

struct GanttView: View {
    let rows: [TimelineRow]
    let today: Double?
    let colorFor: (String) -> Color
    let onTap: (String) -> Void

    private let labelWidth: CGFloat = 110
    private let rowHeight: CGFloat = 26

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // month ruler
            HStack(spacing: 0) {
                Color.clear.frame(width: labelWidth)
                GeometryReader { g in
                    ForEach(0..<12, id: \.self) { m in
                        Text(verbatim: "\(m + 1)").font(DesignTokens.Typography.mono(10, .medium))
                            .foregroundStyle(DesignTokens.Colors.muted)
                            .position(x: g.size.width * (CGFloat(m) + 0.5) / 12, y: 6)
                    }
                }
                .frame(height: 12)
            }
            if rows.isEmpty {
                Text("这一年没有会议或截稿").font(.system(size: 13)).foregroundStyle(DesignTokens.Colors.muted).padding(.vertical, 12)
            }
            ForEach(rows) { r in
                Button { onTap(r.conferenceId) } label: {
                    HStack(spacing: 0) {
                        Text(verbatim: r.title).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                            .foregroundStyle(DesignTokens.Colors.ink).frame(width: labelWidth, alignment: .leading)
                        GeometryReader { g in
                            let w = g.size.width
                            ZStack(alignment: .leading) {
                                // month grid
                                ForEach(1..<12, id: \.self) { m in
                                    Rectangle().fill(Color.white.opacity(0.05)).frame(width: 1).offset(x: w * CGFloat(m) / 12)
                                }
                                if let m = r.meeting {
                                    Capsule().fill(colorFor(r.discipline).opacity(0.85))
                                        .frame(width: max(5, w * (m.upperBound - m.lowerBound)), height: 10)
                                        .offset(x: w * m.lowerBound)
                                        .shadow(color: colorFor(r.discipline).opacity(0.6), radius: 3)
                                }
                                ForEach(Array(r.marks.enumerated()), id: \.offset) { _, mk in
                                    Image(systemName: "diamond.fill").font(.system(size: 9))
                                        .foregroundStyle(mk.passed ? DesignTokens.Colors.muted : (mk.kind == .abstract ? DesignTokens.Colors.cyan : DesignTokens.Colors.danger))
                                        .offset(x: w * mk.fraction - 4.5)
                                }
                                if let today { Rectangle().fill(DesignTokens.Colors.ok).frame(width: 1.5).offset(x: w * today) }
                            }
                            .frame(height: rowHeight)
                        }
                        .frame(height: rowHeight)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: r.title))
            }
            HStack(spacing: 14) {
                Label { Text("摘要") } icon: { Image(systemName: "diamond.fill").foregroundStyle(DesignTokens.Colors.cyan) }
                Label { Text("论文") } icon: { Image(systemName: "diamond.fill").foregroundStyle(DesignTokens.Colors.danger) }
                Label { Text("会期") } icon: { Capsule().fill(DesignTokens.Colors.violet).frame(width: 16, height: 6) }
                Label { Text("今天") } icon: { Rectangle().fill(DesignTokens.Colors.ok).frame(width: 2, height: 10) }
            }
            .font(.system(size: 11)).foregroundStyle(DesignTokens.Colors.muted)
            .padding(.top, 4)
        }
    }
}

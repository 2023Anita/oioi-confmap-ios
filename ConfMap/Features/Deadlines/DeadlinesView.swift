// OiOi ConfMap · 截稿 tab: every open deadline sorted by time, grouped by local day, with flags,
// countdown rings, search and a multi-filter sheet (ios-design/v1/screens/03-deadlines-widgets.png).

import SwiftUI

struct DeadlinesView: View {
    @Environment(AppModel.self) private var model
    @State private var scope: DeadlineScope = .all
    @State private var filter = ConferenceFilter()
    @State private var query = ""
    @State private var showFilters = false

    var body: some View {
        NavigationStack {
            ZStack {
                DesignTokens.screenBackground
                content
            }
            .navigationTitle(Text("截稿"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showFilters = true } label: {
                        Image(systemName: filter.activeCount > 0 ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                    }
                    .accessibilityLabel(Text("筛选"))
                    .accessibilityValue(Text(verbatim: filter.activeCount > 0 ? "\(filter.activeCount)" : ""))
                }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .automatic), prompt: Text("搜索会议、城市、国家…"))
            .sheet(isPresented: $showFilters) {
                FilterSheet(filter: $filter).presentationDetents([.medium, .large]).presentationBackground(.ultraThinMaterial)
            }
        }
        .onAppear { if filter.disciplines.isEmpty { filter.disciplines = model.settings.disciplines } }
    }

    private var effectiveFilter: ConferenceFilter {
        var f = filter
        f.query = query
        return f
    }

    @ViewBuilder private var content: some View {
        let rows = model.index.rows(effectiveFilter, scope: scope, now: model.now, favorites: model.favoriteIds)
        let groups = Self.group(rows, searching: !query.isEmpty)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: DesignTokens.Spacing.row, pinnedViews: []) {
                GlassSegmented(options: DeadlineScope.allCases, title: { LocalizedStringKey($0.titleKey) }, selection: $scope)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.bottom, 4)
                if rows.isEmpty {
                    EmptyState(scope: scope, searching: !query.isEmpty || !filter.isDefault)
                }
                ForEach(groups, id: \.key) { g in
                    GroupHeader(day: g.day, count: g.rows.count, searching: !query.isEmpty, now: model.now)
                        .padding(.top, 10)
                    ForEach(g.rows) { r in
                        Button { Haptics.open(); withAnimation(.smooth) { model.selected = r.conference } } label: {
                            TimelineView(.periodic(from: .now, by: r.at.timeIntervalSince(model.now) < 86_400 ? 1 : 60)) { ctx in
                                DeadlineRowView(row: r, now: ctx.date, disciplineName: model.disciplineName(r.conference.discipline),
                                                disciplineColor: model.disciplineColor(r.conference.discipline))
                            }
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button { model.toggleFavorite(r.conference) } label: {
                                model.isFavorite(r.conference) ? Label("取消收藏", systemImage: "star.slash") : Label("收藏", systemImage: "star")
                            }
                            if let s = r.conference.url, let u = URL(string: s) { Link(destination: u) { Label("官网", systemImage: "globe") } }
                        }
                    }
                }
                Color.clear.frame(height: 24)
            }
            .padding(.horizontal, DesignTokens.Spacing.page)
            .readableColumn()
        }
        .tabBarClearance()
        .refreshable { await model.refresh(force: true) }
    }

    struct DayGroup { var key: String; var day: Date?; var rows: [DeadlineRow] }

    /// Group rows by local calendar day (searching → one flat group in relevance order).
    static func group(_ rows: [DeadlineRow], searching: Bool, calendar: Calendar = .current) -> [DayGroup] {
        if searching { return rows.isEmpty ? [] : [DayGroup(key: "search", day: nil, rows: rows)] }
        var out: [DayGroup] = []
        for r in rows {
            let d = calendar.startOfDay(for: r.at)
            let key = "\(Int(d.timeIntervalSince1970))"
            if out.last?.key == key { out[out.count - 1].rows.append(r) } else { out.append(DayGroup(key: key, day: d, rows: [r])) }
        }
        return out
    }
}

private struct GroupHeader: View {
    let day: Date?
    let count: Int
    let searching: Bool
    let now: Date

    var body: some View {
        HStack(spacing: 6) {
            if searching {
                Text("搜索结果").foregroundStyle(DesignTokens.Colors.cyan)
            } else if let day {
                if Calendar.current.isDateInToday(day) { Text("今天").foregroundStyle(DesignTokens.Colors.cyan); Text(verbatim: "·") }
                else if Calendar.current.isDateInTomorrow(day) { Text("明天").foregroundStyle(DesignTokens.Colors.cyan); Text(verbatim: "·") }
                Text(day, format: .dateTime.month().day().weekday(.abbreviated))
            }
            Text(verbatim: "·")
            Text("\(count) 个截稿")
        }
        .font(.system(size: 15, weight: .bold))
        .lineLimit(1).minimumScaleFactor(0.8)
        .foregroundStyle(DesignTokens.Colors.muted)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

private struct EmptyState: View {
    let scope: DeadlineScope
    let searching: Bool
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: scope == .favorites ? "star" : "hourglass").font(.system(size: 34)).foregroundStyle(DesignTokens.Colors.muted)
            if searching { Text("没有符合条件的截稿") }
            else if scope == .favorites { Text("还没有收藏。在地球或列表里点“收藏”，截稿前会提醒你。") }
            else { Text("暂时没有即将到来的截稿") }
        }
        .font(.system(size: 15)).foregroundStyle(DesignTokens.Colors.muted).multilineTextAlignment(.center)
        .frame(maxWidth: .infinity).padding(.vertical, 60)
    }
}

// MARK: - Filter sheet

struct FilterSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Binding var filter: ConferenceFilter

    var body: some View {
        NavigationStack {
            Form {
                Section("学科") {
                    ForEach(model.catalog.tabs) { t in
                        Toggle(isOn: binding(t.slug, in: \.disciplines)) {
                            HStack { Circle().fill(Color(hex: t.color)).frame(width: 9, height: 9); Text(verbatim: t.names.pick(model.language)) }
                        }
                    }
                }
                Section("截稿类型") {
                    ForEach([DeadlineKind.abstract, .paper, .lateBreaking, .earlyBird], id: \.self) { k in
                        Toggle(LocalizedStringKey(k.titleKey), isOn: binding(k, in: \.kinds))
                    }
                }
                Section("形式") {
                    ForEach([ConferenceFormat.inPerson, .hybrid, .virtual], id: \.self) { f in
                        Toggle(LocalizedStringKey(f.titleKey), isOn: binding(f, in: \.formats))
                    }
                }
                Section {
                    Picker("评级体系", selection: $filter.rankSystem) {
                        Text(verbatim: "CCF").tag("ccf"); Text(verbatim: "CORE").tag("core"); Text(verbatim: "THCPL").tag("thcpl")
                    }
                    .pickerStyle(.segmented)
                    HStack {
                        ForEach(filter.rankSystem == "core" ? ["A*", "A", "B", "C"] : ["A", "B", "C"], id: \.self) { lv in
                            Toggle(isOn: binding(lv, in: \.rankLevels)) { Text(verbatim: lv) }.toggleStyle(.button)
                        }
                    }
                } header: { Text("计算机评级") } footer: { Text("只作用于有评级的计算机会议") }
                Section("国家和地区") {
                    let ranking = model.index.countryRanking(model.index.filter(ConferenceFilter(), now: model.now))
                    ForEach(ranking.prefix(30)) { c in
                        Toggle(isOn: binding(c.code, in: \.countries)) {
                            HStack { FlagCircle(code: c.code, size: 20); Text(verbatim: c.name); Spacer(); Text(verbatim: "\(c.count)").foregroundStyle(.secondary) }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .navigationTitle(Text("筛选"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("重置") { filter = ConferenceFilter() } }
                ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } }
            }
        }
    }

    private func binding<T: Hashable>(_ v: T, in kp: WritableKeyPath<ConferenceFilter, Set<T>>) -> Binding<Bool> {
        Binding(get: { filter[keyPath: kp].contains(v) },
                set: { on in if on { filter[keyPath: kp].insert(v) } else { filter[keyPath: kp].remove(v) } })
    }
}

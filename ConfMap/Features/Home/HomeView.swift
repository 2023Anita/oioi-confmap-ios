// OiOi ConfMap · 地球 tab: night globe (or flat map), discipline chips, stats line, country ranking,
// "next deadline" glass pill. Layout follows ios-design/v1/screens/01-globe-home.png.

import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model
    @State private var countrySheet: CountrySelection?
    @State private var showRanking = false

    var body: some View {
        let list = model.globeList
        let countries = model.index.countryRanking(list)
        let counts = model.index.disciplineCounts(model.index.filter(ConferenceFilter(), now: model.now))
        let next = DeadlineClock.next(in: list, now: model.now)
        let showGlobe = model.settings.preferGlobe && !model.settings.simpleMode

        ZStack {
            DesignTokens.screenBackground

            Group {
                if showGlobe {
                    GlobeView(countries: countries, points: list, focus: model.selected, simple: model.simple,
                              colorFor: { model.disciplineColor($0) },
                              rgbFor: { Hex.rgb(model.catalog.color(for: $0)) },
                              onTapCountry: { countrySheet = CountrySelection(codes: $0) })
                } else {
                    FlatMapView(countries: countries, focus: model.selected,
                                colorFor: { model.disciplineColor($0) },
                                onTapCountry: { countrySheet = CountrySelection(codes: $0) })
                }
            }
            .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 12) {
                header(showGlobe: showGlobe)
                chips(counts: counts)
                stats(list: list, countries: countries.count)
                Spacer()
                if let next {
                    NextDeadlinePill(conference: next.conference, deadline: next.deadline, at: next.at)
                        .onTapGesture { Haptics.open(); withAnimation(.smooth) { model.selected = next.conference } }
                        .padding(.horizontal, DesignTokens.Spacing.page)
                        .padding(.bottom, 8)
                }
            }
            .readableColumn()
        }
        .sheet(item: $countrySheet) { sel in
            CountryConferencesSheet(codes: sel.codes, list: list)
                .presentationDetents([.medium, .large])
                .presentationBackground(.ultraThinMaterial)
        }
        .sheet(isPresented: $showRanking) {
            CountryRankingSheet(countries: countries) { code in
                showRanking = false
                countrySheet = CountrySelection(codes: [code])
            }
            .presentationDetents([.medium, .large])
            .presentationBackground(.ultraThinMaterial)
        }
    }

    private func header(showGlobe: Bool) -> some View {
        HStack(alignment: .firstTextBaseline) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                (Text(verbatim: "OiOi ") + Text(verbatim: "ConfMap").foregroundStyle(DesignTokens.Colors.cyan))
                    .font(.system(size: 30, weight: .heavy))
                    .shadow(color: DesignTokens.Colors.cyan.opacity(0.35), radius: 8)
                Text("会议地图").font(.system(size: 13, weight: .semibold)).foregroundStyle(DesignTokens.Colors.muted)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            Spacer()
            HStack(spacing: 10) {
                Button { Haptics.tap(); showRanking = true } label: {
                    Image(systemName: "list.number").font(.system(size: 18, weight: .semibold)).frame(width: 44, height: 44)
                }
                .glassCard(cornerRadius: 22, interactive: true)
                .accessibilityLabel(Text("国家排行"))
                Button {
                    Haptics.tap()
                    if model.settings.simpleMode { model.settings.simpleMode = false; model.settings.preferGlobe = true }
                    else { model.settings.preferGlobe.toggle() }
                } label: {
                    Image(systemName: showGlobe ? "map" : "globe.americas.fill").font(.system(size: 18, weight: .semibold))
                        .frame(width: 44, height: 44)
                }
                .glassCard(cornerRadius: 22, interactive: true)
                .accessibilityLabel(showGlobe ? Text("切换到平面地图") : Text("切换到 3D 地球"))
            }
            .foregroundStyle(DesignTokens.Colors.ink)
        }
        .padding(.horizontal, 20)
        .padding(.top, 6)
    }

    private func chips(counts: [String: Int]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                DisciplineChip(title: LS("全部"), color: DesignTokens.Colors.ink, count: counts.values.reduce(0, +),
                               selected: model.globeDisciplines.isEmpty) {
                    Haptics.tap(); model.globeDisciplines = []
                }
                ForEach(model.catalog.tabs) { t in
                    DisciplineChip(title: t.names.pick(model.language), color: Color(hex: t.color), count: counts[t.slug] ?? 0,
                                   selected: model.globeDisciplines.contains(t.slug)) {
                        Haptics.tap()
                        if model.globeDisciplines.contains(t.slug) { model.globeDisciplines.remove(t.slug) }
                        else { model.globeDisciplines.insert(t.slug) }
                    }
                }
            }
            .padding(.horizontal, 20)
        }
        .scrollClipDisabled()
    }

    private func stats(list: [Conference], countries: Int) -> some View {
        HStack(spacing: 6) {
            Circle().fill(DesignTokens.Colors.ok).frame(width: 6, height: 6).shadow(color: DesignTokens.Colors.ok, radius: 4)
            Text("\(list.count) 场会议 · \(countries) 个国家和地区")
                .font(.system(size: 12.5)).foregroundStyle(DesignTokens.Colors.muted)
                .lineLimit(1).minimumScaleFactor(0.8)
            if model.refreshing { ProgressView().controlSize(.mini).tint(DesignTokens.Colors.muted) }
        }
        .padding(.horizontal, 20)
    }
}

struct CountrySelection: Identifiable { var codes: [String]; var id: String { codes.joined(separator: ",") } }

// MARK: - Next deadline pill

struct NextDeadlinePill: View {
    @Environment(AppModel.self) private var model
    let conference: Conference
    let deadline: Deadline
    let at: Date

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let cd = Countdown(from: ctx.date, to: at)
            let urgency = Urgency(secondsLeft: at.timeIntervalSince(ctx.date))
            let tint = DesignTokens.color(for: urgency)
            HStack(spacing: 12) {
                FlagCircle(code: conference.countryCode, size: 50, ring: DesignTokens.Colors.cyan.opacity(0.7))
                    .shadow(color: DesignTokens.Colors.cyan.opacity(0.45), radius: 7)
                VStack(alignment: .leading, spacing: 2) {
                    Text("下一个截稿").font(.system(size: 12, weight: .bold)).foregroundStyle(DesignTokens.Colors.cyan).lineLimit(1).minimumScaleFactor(0.8)
                    Text(verbatim: conference.displayName).font(.system(size: 16, weight: .bold)).lineLimit(1)
                    HStack(spacing: 4) {
                        Text(LocalizedStringKey(deadline.type.titleKey))
                        Text(verbatim: "·")
                        Text(at, format: .dateTime.month().day().hour().minute())
                    }
                    .font(.system(size: 12)).foregroundStyle(DesignTokens.Colors.muted).lineLimit(1)
                }
                Spacer(minLength: 4)
                VStack(spacing: 1) {
                    Text(verbatim: cd.days >= 1 ? "\(cd.days)d \(String(format: "%02d", cd.hours))h" : cd.clock)
                        .font(DesignTokens.Typography.mono(cd.days >= 1 ? 19 : 21, .bold))
                        .foregroundStyle(.white)
                        .shadow(color: tint.opacity(0.8), radius: 6)
                    Text("剩余").font(.system(size: 10, weight: .semibold)).foregroundStyle(tint.opacity(0.85)).lineLimit(1).minimumScaleFactor(0.8)
                }
                .padding(.horizontal, 14)
                .frame(height: 54)
                .background(Capsule().fill(tint.opacity(0.14)))
                .overlay(Capsule().strokeBorder(tint.opacity(0.55), lineWidth: 1))
            }
            .padding(.leading, 12).padding(.trailing, 10)
            .frame(height: 76)
            .glassCard(cornerRadius: 38, interactive: true)
            .accessibilityElement(children: .combine)
            .accessibilityHint(Text("打开全息卡片"))
        }
    }
}

// MARK: - Sheets

struct CountryConferencesSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let codes: [String]
    let list: [Conference]

    var body: some View {
        let confs = list.filter { $0.countryCode.map(codes.contains) ?? false }
        NavigationStack {
            List {
                ForEach(codes, id: \.self) { code in
                    let inCountry = confs.filter { $0.countryCode == code }
                    if !inCountry.isEmpty {
                        Section {
                            ForEach(inCountry) { c in
                                Button {
                                    dismiss()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                        withAnimation(.smooth) { model.selected = c }
                                    }
                                } label: { ConferenceListRow(conference: c) }
                                .listRowBackground(Color.clear)
                            }
                        } header: {
                            HStack(spacing: 8) {
                                FlagCircle(code: code, size: 22)
                                Text(verbatim: model.countryName(code, inCountry.first?.countryName))
                                Text(verbatim: "\(inCountry.count)").font(DesignTokens.Typography.mono(12)).foregroundStyle(DesignTokens.Colors.muted)
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .navigationTitle(Text(verbatim: codes.count == 1 ? model.countryName(codes[0], confs.first?.countryName) : LS("附近的会议")))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
    }
}

struct ConferenceListRow: View {
    @Environment(AppModel.self) private var model
    let conference: Conference

    var body: some View {
        HStack(spacing: 10) {
            Circle().fill(model.disciplineColor(conference.discipline)).frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: conference.displayName).font(.system(size: 16, weight: .semibold)).foregroundStyle(DesignTokens.Colors.ink)
                Text(verbatim: [conference.city, conference.start].compactMap { $0 }.joined(separator: " · "))
                    .font(.system(size: 12)).foregroundStyle(DesignTokens.Colors.muted)
            }
            Spacer()
            if let n = conference.nextDeadline(after: model.now) {
                Text("\(Countdown(from: model.now, to: n.at).days) 天")
                    .font(DesignTokens.Typography.mono(13, .bold))
                    .foregroundStyle(DesignTokens.color(for: Urgency(secondsLeft: n.at.timeIntervalSince(model.now))))
            }
            if model.isFavorite(conference) {
                Image(systemName: "star.fill").font(.system(size: 12)).foregroundStyle(DesignTokens.Colors.cyan)
            }
        }
        .contentShape(Rectangle())
    }
}

struct CountryRankingSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let countries: [CountryCount]
    var onSelect: (String) -> Void

    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(countries.enumerated()), id: \.element.code) { i, c in
                    Button { onSelect(c.code) } label: {
                        HStack(spacing: 12) {
                            Text(verbatim: "\(i + 1)").font(DesignTokens.Typography.mono(14, .bold))
                                .foregroundStyle(i < 3 ? DesignTokens.Colors.cyan : DesignTokens.Colors.muted).frame(width: 28)
                            FlagCircle(code: c.code, size: 30)
                            Text(verbatim: model.countryName(c.code, c.name)).font(.system(size: 16, weight: .semibold)).foregroundStyle(DesignTokens.Colors.ink)
                            Spacer()
                            // discipline mix bar
                            HStack(spacing: 1) {
                                ForEach(c.shares, id: \.slug) { s in
                                    Rectangle().fill(model.disciplineColor(s.slug)).frame(width: max(2, 70 * s.fraction))
                                }
                            }
                            .frame(height: 6).clipShape(Capsule())
                            Text(verbatim: "\(c.count)").font(DesignTokens.Typography.mono(14, .bold)).foregroundStyle(DesignTokens.Colors.ink)
                                .frame(minWidth: 32, alignment: .trailing)
                        }
                    }
                    .listRowBackground(Color.clear)
                    .accessibilityElement(children: .combine)
                }
            }
            .scrollContentBackground(.hidden)
            .navigationTitle(Text("国家排行"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
    }
}

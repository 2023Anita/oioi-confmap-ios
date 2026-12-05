// OiOi ConfMap · hologram card (ios-design/v1/screens/02-hologram-card.png).
// Effects: light beam + ground ripple, top-to-bottom scan reveal, chromatic aberration on the
// title that settles, moving scanlines, haptics. Reduce Motion / Simple mode → plain fade, no shaders.
// Liquid Glass on iOS 26 (glassCard), material fallback on iOS 18.

import SwiftUI
import StoreKit

struct HologramOverlay: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let conference: Conference
    var onClose: () -> Void

    @State private var reveal: Double = 0
    @State private var aberration: Double = 6
    @State private var start = Date()

    private var plain: Bool { reduceMotion || model.simple }
    /// Beam + ground marker only make sense over the globe.
    private var groundEffects: Bool { !plain && model.tab == .globe && model.settings.preferGlobe }

    var body: some View {
        GeometryReader { geo in
            let ground = CGPoint(x: geo.size.width / 2, y: geo.size.height * 0.80)
            ZStack(alignment: .top) {
                // dim + vignette, tap outside to close
                LinearGradient(stops: [.init(color: DesignTokens.Colors.bg0.opacity(0.8), location: 0),
                                       .init(color: DesignTokens.Colors.bg0.opacity(0.25), location: 0.25),
                                       .init(color: .clear, location: 0.5),
                                       .init(color: DesignTokens.Colors.bg0.opacity(0.55), location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onClose)
                    .accessibilityHidden(true)

                if groundEffects {
                    BeamAndRipple(top: 0, ground: ground, progress: reveal, start: start)
                        .allowsHitTesting(false)
                        .ignoresSafeArea()
                }

                // the venue marker on the ground
                FlagCircle(code: conference.countryCode, size: 52, ring: DesignTokens.Colors.cyan)
                    .shadow(color: DesignTokens.Colors.cyan.opacity(0.8), radius: 12)
                    .position(ground)
                    .opacity(groundEffects ? reveal : 0)
                    .allowsHitTesting(false)

                card
                    .frame(maxWidth: 560)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
            }
        }
        .onAppear {
            Haptics.open()
            start = Date()
            if plain { reveal = 1; aberration = 0; return }
            withAnimation(.easeOut(duration: 0.75)) { reveal = 1 }
            withAnimation(.spring(duration: 1.1, bounce: 0.2).delay(0.2)) { aberration = 0.6 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.72) { Haptics.tap() }
        }
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, onClose)
    }

    @ViewBuilder private var card: some View {
        let content = HologramCardContent(conference: conference, aberration: plain ? 0 : aberration,
                                          interactive: true, onClose: onClose)
        if plain {
            content
        } else {
            // Scan reveal + scanlines are done with masks/overlays (not .colorEffect) so the card's
            // Liquid Glass / material backdrop keeps working; Metal is used for the title's RGB split.
            content
                .mask {
                    GeometryReader { g in
                        let edge = g.size.height * reveal
                        LinearGradient(stops: [.init(color: .black, location: 0),
                                               .init(color: .black, location: max(0, min(1, (edge - 6) / max(1, g.size.height)))),
                                               .init(color: .clear, location: max(0.001, min(1, edge / max(1, g.size.height))))],
                                       startPoint: .top, endPoint: .bottom)
                    }
                }
                .overlay {
                    GeometryReader { g in
                        Rectangle()
                            .fill(LinearGradient(colors: [.clear, DesignTokens.Colors.cyan.opacity(0.9), .clear], startPoint: .top, endPoint: .bottom))
                            .frame(height: 40)
                            .blur(radius: 6)
                            .offset(y: g.size.height * reveal - 20)
                            .opacity(reveal < 1 ? 1 : 0)
                            .blendMode(.screen)
                    }
                    .allowsHitTesting(false)
                }
                .overlay { HoloScanlines(start: start).allowsHitTesting(false) }
        }
    }
}

// MARK: - Card content (also rendered statically for sharing)

struct HologramCardContent: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @Environment(\.requestReview) private var requestReview
    let conference: Conference
    var aberration: Double = 0
    var interactive: Bool = true
    var onClose: () -> Void = {}
    /// Fixed clock for the static share image.
    var frozenNow: Date? = nil

    @State private var calendarChoice = false
    @State private var toast: LocalizedStringKey?
    @State private var shareImage: Image?

    var body: some View {
        let c = conference
        VStack(alignment: .leading, spacing: 16) {
            header(c)
            title(c)
            chips(c)
            if frozenNow != nil {
                deadlines(c, now: frozenNow!)
            } else {
                TimelineView(.periodic(from: .now, by: 1)) { ctx in deadlines(c, now: ctx.date) }
            }
            if interactive { actions(c) }
            footer(c)
            if interactive { provenance(c) }
        }
        .padding(22)
        .background {
            RoundedRectangle(cornerRadius: DesignTokens.Radius.holo, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: "#0E2A44").opacity(0.55), Color(hex: "#0A1530").opacity(0.75)],
                                     startPoint: .top, endPoint: .bottom))
        }
        .modifier(CardSurface(solid: frozenNow != nil))
        .overlay { CornerBrackets().stroke(DesignTokens.Colors.cyan, style: StrokeStyle(lineWidth: 3, lineCap: .round)).padding(12).allowsHitTesting(false) }
        .shadow(color: DesignTokens.Colors.cyan.opacity(0.25), radius: 24)
        .overlay(alignment: .bottom) {
            if let toast {
                Text(toast).font(.system(size: 13, weight: .semibold)).padding(.horizontal, 14).padding(.vertical, 8)
                    .glassCard(cornerRadius: 16).offset(y: 22).transition(.opacity)
            }
        }
        .confirmationDialog(Text("加入日历"), isPresented: $calendarChoice, titleVisibility: .visible) {
            if let n = c.nextDeadline(after: Date()) {
                Button("下一个截稿（\(LS(n.deadline.type.titleKey))）") { addToCalendar(c, row: n) }
            }
            if c.startDate != nil { Button("会议日程") { addToCalendar(c, row: nil) } }
            if let u = APIConfig.icsSubscription(model.feedBase, slug: model.catalog.top(for: c.discipline)) {
                Button("订阅本学科日历（.ics）") { openURL(u) }
            }
            Button("取消", role: .cancel) {}
        }
        .task(id: c.id) { if interactive { shareImage = ShareCardRenderer.render(c, model: model) } }
    }

    // MARK: Parts

    private func header(_ c: Conference) -> some View {
        HStack(alignment: .center, spacing: 14) {
            FlagCircle(code: c.countryCode, size: 72, ring: DesignTokens.Colors.cyan.opacity(0.8))
                .shadow(color: DesignTokens.Colors.cyan.opacity(0.55), radius: 10)
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: c.city.flatMap { $0 == "TBD" ? nil : $0 } ?? (c.format == .virtual ? LS("线上") : LS("地点待定")))
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundStyle(LinearGradient(colors: [DesignTokens.Colors.violet2, Color.white], startPoint: .leading, endPoint: .trailing))
                    .lineLimit(1).minimumScaleFactor(0.7)
                Text(verbatim: [c.venue, model.countryName(c.countryCode, c.countryName)].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.system(size: 14, weight: .medium)).foregroundStyle(DesignTokens.Colors.muted).lineLimit(1)
            }
            Spacer(minLength: 0)
            if interactive {
                Button(action: onClose) {
                    Image(systemName: "xmark").font(.system(size: 17, weight: .bold)).frame(width: 40, height: 40)
                }
                .glassCard(cornerRadius: 20, interactive: true)
                .foregroundStyle(.white)
                .accessibilityLabel(Text("关闭"))
            }
        }
    }

    private func title(_ c: Conference) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            let year = c.year > 0 ? String(c.year) : ""
            let base = c.displayName.hasSuffix(year) && !year.isEmpty ? String(c.displayName.dropLast(year.count)) : c.displayName + " "
            (Text(verbatim: base).foregroundStyle(Color.white) + Text(verbatim: year).foregroundStyle(DesignTokens.Colors.cyan))
                .font(.system(size: 46, weight: .black))
                .lineLimit(1).minimumScaleFactor(0.5)
                .shadow(color: DesignTokens.Colors.cyan.opacity(0.4), radius: 8)
                .modifier(Chromatic(amount: aberration))
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: c.fullName(language: model.language))
                .font(.system(size: 17, weight: .medium)).foregroundStyle(DesignTokens.Colors.ink.opacity(0.92))
                .lineLimit(2)
        }
    }

    private func chips(_ c: Conference) -> some View {
        HStack(spacing: 8) {
            if let s = c.startDate {
                let e = c.endDate ?? s
                Text(s ..< max(e, s.addingTimeInterval(1)), format: .interval.year().month().day())
                    .environment(\.timeZone, TimeZone(identifier: "UTC")!)
                    .modifier(HoloChip())
            }
            Text(LocalizedStringKey(c.format.titleKey)).modifier(HoloChip())
            HStack(spacing: 6) {
                Circle().fill(model.disciplineColor(c.discipline)).frame(width: 7, height: 7)
                Text(verbatim: model.disciplineName(c.discipline))
            }
            .modifier(HoloChip(stroke: DesignTokens.Colors.violet))
        }
        .lineLimit(1).minimumScaleFactor(0.75)
    }

    private func deadlines(_ c: Conference, now: Date) -> some View {
        let next = c.nextDeadline(after: now)
        let rows = c.timedDeadlines
        return HStack(alignment: .top, spacing: 16) {
            ZStack {
                if let next {
                    let cd = Countdown(from: now, to: next.at)
                    let tint = DesignTokens.color(for: Urgency(secondsLeft: next.at.timeIntervalSince(now)))
                    CountdownRing(fraction: DeadlineClock.ringFraction(now: now, deadline: next.at), color: tint, lineWidth: 8)
                    VStack(spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            Text(verbatim: "\(cd.days)").font(.system(size: 40, weight: .heavy, design: .rounded)).monospacedDigit()
                            Text("天").font(.system(size: 15, weight: .bold))
                        }
                        Text(verbatim: cd.clock).font(DesignTokens.Typography.mono(14, .bold)).foregroundStyle(tint)
                        Text("距\(LS(next.deadline.type.titleKey))截稿").font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(DesignTokens.Colors.muted)
                            .lineLimit(2).minimumScaleFactor(0.75).multilineTextAlignment(.center)
                            .frame(maxWidth: 104)
                    }
                    .accessibilityElement(children: .combine)
                } else {
                    CountdownRing(fraction: 0, color: DesignTokens.Colors.muted, lineWidth: 8)
                    Text(rows.isEmpty ? "截稿待公布" : "已截止").font(.system(size: 14, weight: .bold)).foregroundStyle(DesignTokens.Colors.muted)
                        .lineLimit(2).minimumScaleFactor(0.75).multilineTextAlignment(.center).frame(maxWidth: 104)
                }
            }
            .frame(width: 128, height: 128)

            VStack(alignment: .leading, spacing: 8) {
                Text("截稿时间 · \(LS("本地时间")) (\(DeadlineClock.offsetLabel(seconds: TimeZone.current.secondsFromGMT(for: now))))")
                    .font(.system(size: 12, weight: .semibold)).foregroundStyle(DesignTokens.Colors.muted)
                    .lineLimit(1).minimumScaleFactor(0.7)
                Divider().overlay(Color.white.opacity(0.15))
                if rows.isEmpty {
                    Text("主办方尚未公布截稿日期").font(.system(size: 13)).foregroundStyle(DesignTokens.Colors.muted)
                }
                ForEach(Array(rows.prefix(4).enumerated()), id: \.offset) { _, r in
                    DeadlineLine(deadline: r.deadline, at: r.at, isNext: r.at == next?.at, passed: r.at <= now)
                }
            }
        }
    }

    private func actions(_ c: Conference) -> some View {
        let fav = model.isFavorite(c)
        return HStack(spacing: 10) {
            HoloActionButton(title: fav ? "已收藏" : "收藏", icon: fav ? "star.fill" : "star", prominent: fav) {
                model.toggleFavorite(c)
                flash(fav ? "已取消收藏" : "已收藏，截稿前会提醒你")
                if !fav { askForReviewIfDue() }
            }
            HoloActionButton(title: "加入日历", icon: "calendar.badge.plus") { calendarChoice = true }
            if let img = shareImage {
                ShareLink(item: img, preview: SharePreview(Text(verbatim: c.displayName), image: img)) {
                    HoloActionLabel(title: "分享", icon: "square.and.arrow.up", prominent: false)
                }
                .buttonStyle(.plain)
            } else {
                HoloActionButton(title: "分享", icon: "square.and.arrow.up") {}.disabled(true)
            }
            HoloActionButton(title: "官网", icon: "globe") {
                if let s = c.url, let u = URL(string: s) { openURL(u) }
            }
            .disabled(c.url == nil)
        }
    }

    /// Where the data comes from, when it was last checked, and a one-tap correction (GitHub issue form).
    private func provenance(_ c: Conference) -> some View {
        HStack(spacing: 12) {
            if let d = c.checked, !d.isEmpty {
                Label { Text("核对于 \(d)") } icon: { Image(systemName: "checkmark.seal") }
            }
            if let s = c.source, let u = URL(string: s) {
                Button { openURL(u) } label: { Label { Text("来源") } icon: { Image(systemName: "link") } }
                    .buttonStyle(.plain)
            }
            Spacer()
            Button { openURL(IssueLinks.dataError(c)) } label: {
                Label { Text("纠错") } icon: { Image(systemName: "exclamationmark.bubble") }
            }
            .buttonStyle(.plain)
            .foregroundStyle(DesignTokens.Colors.cyan)
        }
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle(DesignTokens.Colors.muted)
        .lineLimit(1).minimumScaleFactor(0.8)
    }

    /// Asks once for a rating, after the third saved conference.
    private func askForReviewIfDue() {
        let key = "confmap.review.asked"
        guard model.favoriteIds.count >= 3, !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.set(true, forKey: key)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { requestReview() }
    }

    private func footer(_ c: Conference) -> some View {
        HStack {
            Text(verbatim: c.url.map { $0.replacingOccurrences(of: "https://", with: "").replacingOccurrences(of: "http://", with: "") } ?? "")
                .lineLimit(1).truncationMode(.middle)
            Spacer()
            if let r = c.rankBadge { Text(verbatim: r).lineLimit(1) }
        }
        .font(DesignTokens.Typography.mono(12, .regular))
        .foregroundStyle(DesignTokens.Colors.muted)
    }

    private func addToCalendar(_ c: Conference, row: (deadline: Deadline, at: Date)?) {
        Task {
            switch await CalendarService.add(c, row: row, language: model.language) {
            case .added: Haptics.success(); flash("已加入日历")
            case .denied: flash("请在“设置”中允许写入日历")
            case .failed: flash("无法加入日历")
            }
        }
    }

    private func flash(_ s: LocalizedStringKey) {
        withAnimation { toast = s }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { withAnimation { toast = nil } }
    }
}

private struct DeadlineLine: View {
    let deadline: Deadline
    let at: Date
    let isNext: Bool
    let passed: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(LocalizedStringKey(deadline.type.titleKey))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(isNext ? DesignTokens.Colors.cyan : DesignTokens.Colors.ink)
                Spacer()
                Text(at, format: .dateTime.month(.twoDigits).day(.twoDigits).weekday(.abbreviated).hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
                    .font(DesignTokens.Typography.mono(14, .semibold))
                    .foregroundStyle(passed ? DesignTokens.Colors.muted : DesignTokens.Colors.ink)
                    .strikethrough(passed)
            }
            // original wall clock in the organiser's zone
            Group {
                if deadline.tzUnknown {
                    Label { Text("时区待核实 · 按最早可能时刻倒计时") } icon: { Image(systemName: "exclamationmark.triangle.fill") }
                        .foregroundStyle(DesignTokens.Colors.warn)
                } else {
                    Text("原始 \(deadline.date ?? "") \(deadline.time ?? "23:59") \(deadline.timezone ?? "")")
                        .foregroundStyle(DesignTokens.Colors.muted)
                }
            }
            .font(DesignTokens.Typography.mono(11.5, .regular))
            .lineLimit(1).minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Small pieces

struct HoloChip: ViewModifier {
    var stroke: Color = DesignTokens.Colors.cyan
    func body(content: Content) -> some View {
        content
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(DesignTokens.Colors.ink)
            .padding(.horizontal, 12).frame(height: 32)
            .background(Capsule().fill(stroke.opacity(0.08)))
            .overlay(Capsule().strokeBorder(stroke.opacity(0.45), lineWidth: 1))
    }
}

struct HoloActionLabel: View {
    let title: LocalizedStringKey
    let icon: String
    let prominent: Bool
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 20, weight: .semibold))
            Text(title).font(.system(size: 13, weight: .bold)).lineLimit(2).minimumScaleFactor(0.7)
                .multilineTextAlignment(.center).padding(.horizontal, 4)
        }
        .foregroundStyle(prominent ? DesignTokens.Colors.onCyan : DesignTokens.Colors.ink)
        .frame(maxWidth: .infinity).frame(height: 66)
        .background {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(prominent ? AnyShapeStyle(LinearGradient(colors: [DesignTokens.Colors.cyanLight, DesignTokens.Colors.cyan], startPoint: .top, endPoint: .bottom))
                                : AnyShapeStyle(Color(hex: "#1B2A6B").opacity(0.55)))
        }
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 20))
    }
}

struct HoloActionButton: View {
    let title: LocalizedStringKey
    let icon: String
    var prominent = false
    let action: () -> Void
    var body: some View {
        Button(action: action) { HoloActionLabel(title: title, icon: icon, prominent: prominent) }
            .buttonStyle(.plain)
    }
}

/// RGB-split title (Metal .layerEffect). amount 0 → no shader applied at all.
struct Chromatic: ViewModifier {
    var amount: Double
    func body(content: Content) -> some View {
        if amount > 0.05 {
            TimelineView(.animation(minimumInterval: 1 / 30)) { ctx in
                content.layerEffect(ShaderLibrary.holoChromatic(.float(amount), .float(ctx.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1000))),
                                    maxSampleOffset: CGSize(width: 12, height: 0))
            }
        } else {
            content
        }
    }
}

struct CornerBrackets: Shape {
    var length: CGFloat = 26
    func path(in r: CGRect) -> Path {
        var p = Path()
        let L = length
        p.move(to: CGPoint(x: r.minX, y: r.minY + L)); p.addLine(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.minX + L, y: r.minY))
        p.move(to: CGPoint(x: r.maxX - L, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY + L))
        p.move(to: CGPoint(x: r.minX, y: r.maxY - L)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX + L, y: r.maxY))
        p.move(to: CGPoint(x: r.maxX - L, y: r.maxY)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - L))
        return p
    }
}

/// Light beam from the card down to the venue + three expanding ground ripples.
struct BeamAndRipple: View {
    var top: CGFloat
    var ground: CGPoint
    var progress: Double
    var start: Date

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { ctx in
            let t = ctx.date.timeIntervalSince(start)
            Canvas { g, size in
                // beam
                let beamH = (ground.y - top) * progress
                let rect = CGRect(x: ground.x - 3, y: ground.y - beamH, width: 6, height: beamH)
                g.addFilter(.blur(radius: 1.5))
                g.fill(Path(rect), with: .linearGradient(Gradient(colors: [Color(hex: "#4FF5FF").opacity(0.1), Color(hex: "#4FF5FF").opacity(0.95)]),
                                                        startPoint: CGPoint(x: rect.midX, y: rect.minY), endPoint: CGPoint(x: rect.midX, y: rect.maxY)))
                let glow = CGRect(x: ground.x - 34, y: ground.y - beamH, width: 68, height: beamH)
                g.fill(Path(glow), with: .linearGradient(Gradient(colors: [.clear, Color(hex: "#4FF5FF").opacity(0.22)]),
                                                        startPoint: CGPoint(x: glow.midX, y: glow.minY), endPoint: CGPoint(x: glow.midX, y: glow.maxY)))
                // ripples (perspective ellipses), looping
                for k in 0..<3 {
                    let phase = (t * 0.45 + Double(k) / 3).truncatingRemainder(dividingBy: 1)
                    let w = 90 + 260 * phase
                    let e = CGRect(x: ground.x - w / 2, y: ground.y - w * 0.13, width: w, height: w * 0.26)
                    g.stroke(Path(ellipseIn: e), with: .color(Color(hex: "#4FF5FF").opacity(0.85 * (1 - phase) * progress)), lineWidth: 2)
                }
            }
        }
    }
}

/// Moving scanlines over the card (".holo .scan" in holo.css), clipped to the card shape.
struct HoloScanlines: View {
    var start: Date
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { ctx in
            let t = ctx.date.timeIntervalSince(start)
            Canvas { g, size in
                var y: CGFloat = 0
                var lines = Path()
                while y < size.height { lines.addRect(CGRect(x: 0, y: y, width: size.width, height: 1)); y += 3 }
                g.fill(lines, with: .color(Color(hex: "#4FF5FF").opacity(0.065)))
                let sweepY = CGFloat((t * 0.18).truncatingRemainder(dividingBy: 1.3) - 0.15) * size.height
                g.fill(Path(CGRect(x: 0, y: sweepY - 60, width: size.width, height: 120)),
                       with: .linearGradient(Gradient(colors: [.clear, Color(hex: "#4FF5FF").opacity(0.07), .clear]),
                                             startPoint: CGPoint(x: 0, y: sweepY - 60), endPoint: CGPoint(x: 0, y: sweepY + 60)))
            }
            .blendMode(.screen)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.holo, style: .continuous))
        }
    }
}

/// Glass on screen; a solid surface for ImageRenderer (which cannot draw materials / Liquid Glass).
private struct CardSurface: ViewModifier {
    var solid: Bool
    func body(content: Content) -> some View {
        if solid {
            content
                .background(RoundedRectangle(cornerRadius: DesignTokens.Radius.holo, style: .continuous).fill(Color(hex: "#0B1A36")))
                .overlay(RoundedRectangle(cornerRadius: DesignTokens.Radius.holo, style: .continuous)
                    .strokeBorder(DesignTokens.Colors.cyan.opacity(0.55), lineWidth: 1.5))
        } else {
            content.glassCard(cornerRadius: DesignTokens.Radius.holo, tint: DesignTokens.Colors.cyan,
                              stroke: DesignTokens.Colors.cyan.opacity(0.55))
        }
    }
}

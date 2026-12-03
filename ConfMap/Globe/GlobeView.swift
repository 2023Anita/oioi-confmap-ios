// OiOi ConfMap · globe container: SceneKit view + SwiftUI flag-badge overlay (clustered).

import SceneKit
import SwiftUI

struct GlobeView: View {
    var countries: [CountryCount]
    var points: [Conference]
    var focus: Conference?
    var simple: Bool
    var colorFor: (String) -> Color
    var rgbFor: (String) -> (Double, Double, Double)
    var onTapCountry: ([String]) -> Void

    @State private var clusters: [BadgeCluster] = []

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                GlobeSceneView(countries: countries, points: points, focus: focus, simple: simple, rgbFor: rgbFor) { projected in
                    let next = BadgeClusterer.cluster(projected, minDistance: 38)
                    if next != clusters { clusters = next }
                }
                .accessibilityLabel(Text("3D 地球"))
                .accessibilityHint(Text("拖动旋转，双指缩放"))

                ForEach(clusters) { cl in
                    if let cc = countries.first(where: { $0.code == cl.id }) {
                        let merged = mergedShares(cl)
                        let d = BadgeClusterer.diameter(total: cl.total, base: geo.size.width > 600 ? 40 : 34)
                        Button { Haptics.tap(); onTapCountry(cl.members) } label: {
                            FlagBadge(code: cc.code, count: cl.total, shares: merged, colorFor: colorFor,
                                      diameter: d, isGroup: cl.isGroup)
                        }
                        .buttonStyle(.plain)
                        .position(x: cl.x, y: cl.y)
                        .accessibilityLabel(Text(verbatim: cl.isGroup ? "\(countryLabel(cc)) +\(cl.members.count - 1)" : countryLabel(cc)))
                        .accessibilityValue(Text("\(cl.total) 个会议"))
                    }
                }
            }
        }
    }

    private func mergedShares(_ cl: BadgeCluster) -> [(slug: String, fraction: Double)] {
        var m: [String: Int] = [:]
        for id in cl.members { for (k, v) in countries.first(where: { $0.code == id })?.byDiscipline ?? [:] { m[k, default: 0] += v } }
        return CountryCount(code: cl.id, name: "", count: cl.total, byDiscipline: m, lat: 0, lon: 0).shares
    }
}

private struct GlobeSceneView: UIViewRepresentable {
    var countries: [CountryCount]
    var points: [Conference]
    var focus: Conference?
    var simple: Bool
    var rgbFor: (String) -> (Double, Double, Double)
    var onProjection: ([ProjectedBadge]) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> SCNView {
        let c = context.coordinator.controller
        c.onProjection = onProjection
        return c.view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {
        let ctl = context.coordinator.controller
        ctl.onProjection = onProjection
        ctl.reducedMotion = simple
        ctl.autoRotate = !simple && focus == nil
        ctl.anchors = countries.map { ($0.code, $0.lat, $0.lon, $0.count) }
        // cheap change key (this runs ~30×/s while badges move)
        var hasher = Hasher()
        hasher.combine(points.count); hasher.combine(points.first?.id); hasher.combine(points.last?.id)
        if !points.isEmpty { hasher.combine(points[points.count / 2].id) }
        let key = hasher.finalize()
        if key != context.coordinator.pointsKey {
            context.coordinator.pointsKey = key
            ctl.setPoints(points.compactMap { c in
                guard let la = c.lat, let lo = c.lon else { return nil }
                return (la, lo, rgbFor(c.discipline))
            })
        }
        if let f = focus, f.id != context.coordinator.focusedId, let la = f.lat, let lo = f.lon {
            context.coordinator.focusedId = f.id
            // put the venue a little below centre so the card above leaves room for the beam
            ctl.focus(lat: la + 12, lon: lo, animated: true)
        } else if focus == nil {
            context.coordinator.focusedId = nil
        }
    }

    final class Coordinator {
        let controller = GlobeSceneController()
        var pointsKey = 0
        var focusedId: String?
    }
}

private func countryLabel(_ c: CountryCount) -> String {
    AppLocalization.locale.localizedString(forRegionCode: c.code) ?? c.name
}

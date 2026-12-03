// OiOi ConfMap · flat map (MapKit for SwiftUI, iOS 17+). Uses the same BadgeClusterer as the globe:
// MapProxy projects each country anchor to view space on every camera change.

import MapKit
import SwiftUI

struct FlatMapView: View {
    var countries: [CountryCount]
    var focus: Conference?
    var colorFor: (String) -> Color
    var onTapCountry: ([String]) -> Void

    @State private var position: MapCameraPosition = .region(MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 25, longitude: 10),
        span: MKCoordinateSpan(latitudeDelta: 140, longitudeDelta: 300)))
    @State private var clusters: [BadgeCluster] = []

    var body: some View {
        MapReader { p in
            Map(position: $position, interactionModes: [.pan, .zoom])
                .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll, showsTraffic: false))
                .environment(\.colorScheme, .dark)
                .onMapCameraChange(frequency: .continuous) { _ in recluster(p) }
                .onAppear { DispatchQueue.main.async { recluster(p) } }
                .onChange(of: countries) { _, _ in recluster(p) }
                .onChange(of: focus?.id) { _, _ in
                    if let f = focus, let la = f.lat, let lo = f.lon {
                        withAnimation(.smooth) {
                            position = .region(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: la, longitude: lo),
                                                                  span: MKCoordinateSpan(latitudeDelta: 30, longitudeDelta: 30)))
                        }
                    }
                }
                .overlay(alignment: .topLeading) {
                    ZStack(alignment: .topLeading) {
                        ForEach(clusters) { cl in
                            if let cc = countries.first(where: { $0.code == cl.id }) {
                                Button { Haptics.tap(); onTapCountry(cl.members) } label: {
                                    FlagBadge(code: cc.code, count: cl.total, shares: cc.shares, colorFor: colorFor,
                                              diameter: BadgeClusterer.diameter(total: cl.total, base: 30), isGroup: cl.isGroup)
                                }
                                .buttonStyle(.plain)
                                .position(x: cl.x, y: cl.y)
                                .accessibilityLabel(Text(verbatim: countryLabel(cc)))
                                .accessibilityValue(Text("\(cl.total) 个会议"))
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
        }
    }

    private func recluster(_ p: MapProxy) {
        let projected: [ProjectedBadge] = countries.compactMap { c in
            guard let pt = p.convert(CLLocationCoordinate2D(latitude: c.lat, longitude: c.lon), to: .local) else { return nil }
            return ProjectedBadge(id: c.code, x: pt.x, y: pt.y, depth: 0, weight: c.count, visible: true)
        }
        let next = BadgeClusterer.cluster(projected, minDistance: 34)
        if next != clusters { clusters = next }
    }
}

private func countryLabel(_ c: CountryCount) -> String {
    AppLocalization.locale.localizedString(forRegionCode: c.code) ?? c.name
}

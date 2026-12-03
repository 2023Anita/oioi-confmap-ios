// OiOi ConfMap · globe layout (pure math, renderer-agnostic).
//
// Layout is decoupled from rendering: this file decides WHERE things go (lat/lon → 3D, sphere mesh
// with known UVs, screen-space badge clustering). GlobeSceneController (SceneKit) only draws the
// mesh/texture and reports projected points; the SwiftUI overlay draws the flag badges.

import Foundation

struct Vec3: Equatable, Sendable {
    var x: Double, y: Double, z: Double
    static func dot(_ a: Vec3, _ b: Vec3) -> Double { a.x * b.x + a.y * b.y + a.z * b.z }
    var length: Double { (x * x + y * y + z * z).squareRoot() }
    func scaled(_ s: Double) -> Vec3 { Vec3(x: x * s, y: y * s, z: z * s) }
}

enum GlobeMath {
    /// Unit vector for a geographic point. Convention (right-handed, +Y = north pole):
    /// lon 0 / lat 0 → +Z (faces the default camera), lon +90°E → +X.
    static func unitVector(lat: Double, lon: Double) -> Vec3 {
        let la = lat * .pi / 180, lo = lon * .pi / 180
        return Vec3(x: cos(la) * sin(lo), y: sin(la), z: cos(la) * cos(lo))
    }

    /// Inverse of unitVector.
    static func latLon(_ v: Vec3) -> (lat: Double, lon: Double) {
        let l = max(1e-12, v.length)
        return (asin(max(-1, min(1, v.y / l))) * 180 / .pi, atan2(v.x, v.z) * 180 / .pi)
    }

    /// Equirectangular texture coordinates for a point (u: 0 at −180°, v: 0 at the north pole).
    static func uv(lat: Double, lon: Double) -> (u: Double, v: Double) {
        ((lon + 180) / 360, (90 - lat) / 180)
    }

    /// Camera yaw/pitch (radians) that puts a lat/lon at the centre of the view, for a camera that
    /// looks at the origin from +Z after rotating the GLOBE by (pitch about X, then yaw about Y).
    static func globeRotation(toFace lat: Double, lon: Double) -> (yaw: Double, pitch: Double) {
        (-lon * .pi / 180, lat * .pi / 180)
    }

    /// Point visible from a camera at `camera` (outside the unit sphere): on the near hemisphere.
    static func isVisible(_ p: Vec3, camera: Vec3) -> Bool {
        // For a unit sphere the horizon seen from c is where p·c == 1.
        Vec3.dot(p, camera) > 1
    }

    /// UV sphere mesh with exact equirectangular UVs (seam duplicated). Rendering-agnostic arrays.
    static func sphereMesh(segmentsLon: Int = 96, segmentsLat: Int = 48)
        -> (positions: [Float], uvs: [Float], indices: [UInt32]) {
        var pos: [Float] = [], uvs: [Float] = [], idx: [UInt32] = []
        pos.reserveCapacity((segmentsLon + 1) * (segmentsLat + 1) * 3)
        for j in 0...segmentsLat {
            let lat = 90 - Double(j) * 180 / Double(segmentsLat)
            for i in 0...segmentsLon {
                let lon = -180 + Double(i) * 360 / Double(segmentsLon)
                let v = unitVector(lat: lat, lon: lon)
                pos += [Float(v.x), Float(v.y), Float(v.z)]
                uvs += [Float(Double(i) / Double(segmentsLon)), Float(Double(j) / Double(segmentsLat))]
            }
        }
        let row = UInt32(segmentsLon + 1)
        for j in 0..<UInt32(segmentsLat) {
            for i in 0..<UInt32(segmentsLon) {
                let a = j * row + i, b = a + row
                // counter-clockwise when seen from outside
                idx += [a, b, a + 1, a + 1, b, b + 1]
            }
        }
        return (pos, uvs, idx)
    }
}

// MARK: - Screen-space badge clustering

struct ProjectedBadge: Equatable, Sendable {
    var id: String          // country code
    var x: Double           // points, view space
    var y: Double
    var depth: Double       // 0 = nearest
    var weight: Int         // conference count
    var visible: Bool
}

struct BadgeCluster: Equatable, Identifiable, Sendable {
    /// The anchor (largest member) id.
    var id: String
    var members: [String]
    var x: Double
    var y: Double
    var depth: Double
    var total: Int
    var isGroup: Bool { members.count > 1 }
}

enum BadgeClusterer {
    /// Greedy clustering: heavier badges claim space first; any lighter visible badge whose centre is
    /// within `minDistance` of an accepted anchor joins it. Deterministic (ties broken by id) so the
    /// overlay does not flicker between frames.
    static func cluster(_ points: [ProjectedBadge], minDistance: Double) -> [BadgeCluster] {
        let vis = points.filter(\.visible).sorted {
            $0.weight != $1.weight ? $0.weight > $1.weight : $0.id < $1.id
        }
        var out: [BadgeCluster] = []
        let d2 = minDistance * minDistance
        for p in vis {
            if let k = out.firstIndex(where: { ($0.x - p.x) * ($0.x - p.x) + ($0.y - p.y) * ($0.y - p.y) < d2 }) {
                out[k].members.append(p.id)
                out[k].total += p.weight
            } else {
                out.append(BadgeCluster(id: p.id, members: [p.id], x: p.x, y: p.y, depth: p.depth, total: p.weight))
            }
        }
        // draw far → near so nearer badges sit on top
        return out.sorted { $0.depth > $1.depth }
    }

    /// Badge diameter (points) for a cluster: grows gently with count, clamped.
    static func diameter(total: Int, base: Double = 34) -> Double {
        min(base * 1.45, base + 4 * log2(Double(max(1, total))))
    }
}

// MARK: - Discipline ring

enum DisciplineRing {
    /// Arc segments (start, end) in 0…1 for a badge ring, with a small gap between segments.
    static func segments(_ shares: [(slug: String, fraction: Double)], gap: Double = 0.015)
        -> [(slug: String, start: Double, end: Double)] {
        guard !shares.isEmpty else { return [] }
        if shares.count == 1 { return [(shares[0].slug, 0, 1)] }
        var t = 0.0
        var out: [(String, Double, Double)] = []
        for s in shares {
            let s0 = t + gap / 2, s1 = t + s.fraction - gap / 2
            if s1 > s0 { out.append((s.slug, s0, s1)) }
            t += s.fraction
        }
        return out
    }
}

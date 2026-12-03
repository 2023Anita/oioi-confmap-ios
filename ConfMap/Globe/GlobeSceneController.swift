// OiOi ConfMap · 3D night globe (SceneKit).
//
// Why SceneKit (not RealityKit): on iOS 18 RealityKit's RealityView needs iOS 18 APIs that are
// fine, but SceneKit gives a battle-tested SCNView in a UIViewRepresentable, cheap custom geometry,
// shader modifiers for the atmosphere, and `projectPoint` for the SwiftUI badge overlay — and it is
// what OiOi Data Cosmos already ships. (SceneKit is soft-deprecated at WWDC25 but fully supported on
// iOS 26.) All placement math lives in Core/Logic/GlobeLayout.swift, so swapping the renderer later
// only touches this file.
//
// Coordinate convention (GlobeMath.unitVector): +Y north, lon 0/lat 0 → +Z, lon +90 → +X.
// The sphere mesh is generated with exact equirectangular UVs (u: −180→180, v: north→south).

import SceneKit
import UIKit

final class GlobeSceneController: NSObject, SCNSceneRendererDelegate {
    let view: SCNView
    private let scene = SCNScene()
    private let globe = SCNNode()
    private let cameraNode = SCNNode()
    private var pointsNode: SCNNode?

    // Orientation state (radians); applied as eulerAngles = (pitch, yaw, 0).
    private var yaw: Double = -105 * .pi / 180     // start facing the Americas/Atlantic like the mock-up
    private var pitch: Double = 22 * .pi / 180
    private var velocity = (yaw: 0.0, pitch: 0.0)
    private var distance: Double = 3.1
    private var interacting = false
    private var animatingTo = false
    private var lastTime: TimeInterval = 0
    private var lastProjection: TimeInterval = 0

    var autoRotate = true
    var reducedMotion = false

    /// Country anchors to project: id → (lat, lon, weight). Set on the main thread, read on the render thread.
    var anchors: [(id: String, lat: Double, lon: Double, weight: Int)] {
        get { projLock.lock(); defer { projLock.unlock() }; return _anchors }
        set { projLock.lock(); _anchors = newValue; projLock.unlock() }
    }
    private var _anchors: [(id: String, lat: Double, lon: Double, weight: Int)] = []
    /// Called on the main thread ~30×/s with projected anchors (view points).
    var onProjection: (([ProjectedBadge]) -> Void)?
    /// Guards _anchors and the "a projection is already queued for the main thread" flag.
    private let projLock = NSLock()
    private var projectionQueued = false
    private var stepQueued = false

    override init() {
        view = SCNView(frame: .zero, options: [SCNView.Option.preferredRenderingAPI.rawValue: SCNRenderingAPI.metal.rawValue])
        super.init()
        view.scene = scene
        view.backgroundColor = .clear
        view.isOpaque = false
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond = 60
        view.rendersContinuously = true
        view.isPlaying = true
        view.delegate = self
        scene.background.contents = UIColor.clear
        buildScene()
        installGestures()
        applyOrientation()
    }

    // MARK: Scene

    private func buildScene() {
        let cam = SCNCamera()
        cam.fieldOfView = 38
        cam.zNear = 0.1; cam.zFar = 50
        cam.wantsHDR = false
        cameraNode.camera = cam
        cameraNode.position = SCNVector3(0, 0, Float(distance))
        scene.rootNode.addChildNode(cameraNode)

        // Globe mesh with known UVs
        let mesh = GlobeMath.sphereMesh(segmentsLon: 128, segmentsLat: 64)
        var verts: [SCNVector3] = [], uvs: [CGPoint] = []
        verts.reserveCapacity(mesh.positions.count / 3)
        for i in stride(from: 0, to: mesh.positions.count, by: 3) {
            verts.append(SCNVector3(mesh.positions[i], mesh.positions[i + 1], mesh.positions[i + 2]))
        }
        for i in stride(from: 0, to: mesh.uvs.count, by: 2) { uvs.append(CGPoint(x: CGFloat(mesh.uvs[i]), y: CGFloat(mesh.uvs[i + 1]))) }
        let geo = SCNGeometry(sources: [SCNGeometrySource(vertices: verts), SCNGeometrySource(normals: verts),
                                        SCNGeometrySource(textureCoordinates: uvs)],
                              elements: [SCNGeometryElement(indices: mesh.indices, primitiveType: .triangles)])
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = UIImage(named: "EarthNight") ?? UIColor(red: 0.04, green: 0.08, blue: 0.19, alpha: 1)
        m.diffuse.mipFilter = .linear
        m.diffuse.wrapS = .repeat
        // lift oceans to the mock-up's teal-navy and add a soft day-side gradient
        m.shaderModifiers = [.fragment: """
            float3 n = normalize(_surface.normal);
            float3 v = normalize(_surface.view);
            float rim = pow(1.0 - max(dot(n, v), 0.0), 2.2);
            _output.color.rgb = _output.color.rgb * 1.15 + float3(0.02, 0.07, 0.12) + rim * float3(0.10, 0.55, 0.75);
            """]
        geo.materials = [m]
        globe.geometry = geo
        scene.rootNode.addChildNode(globe)

        // Atmosphere: back-face shell with a fresnel rim (additive)
        let atmo = SCNSphere(radius: 1.075)
        atmo.segmentCount = 96
        let am = SCNMaterial()
        am.lightingModel = .constant
        am.isDoubleSided = false
        am.cullMode = .front
        am.blendMode = .add
        am.writesToDepthBuffer = false
        am.diffuse.contents = UIColor.black
        am.shaderModifiers = [.fragment: """
            float3 n = normalize(_surface.normal);
            float3 v = normalize(_surface.view);
            float f = pow(clamp(1.0 - abs(dot(n, v)), 0.0, 1.0), 3.0);
            _output.color = float4(float3(0.31, 0.96, 1.0) * f * 1.4, f);
            """]
        atmo.materials = [am]
        scene.rootNode.addChildNode(SCNNode(geometry: atmo))
    }

    /// Glowing conference dots (one draw call), coloured by discipline.
    func setPoints(_ pts: [(lat: Double, lon: Double, rgb: (Double, Double, Double))]) {
        pointsNode?.removeFromParentNode()
        guard !pts.isEmpty else { return }
        var verts: [SCNVector3] = [], colors: [SCNVector3] = []
        for p in pts {
            let v = GlobeMath.unitVector(lat: p.lat, lon: p.lon).scaled(1.004)
            verts.append(SCNVector3(Float(v.x), Float(v.y), Float(v.z)))
            colors.append(SCNVector3(Float(p.rgb.0), Float(p.rgb.1), Float(p.rgb.2)))
        }
        let colorData = colors.withUnsafeBufferPointer { Data(buffer: $0) }
        let colorSrc = SCNGeometrySource(data: colorData, semantic: .color, vectorCount: colors.count,
                                         usesFloatComponents: true, componentsPerVector: 3,
                                         bytesPerComponent: MemoryLayout<Float>.size, dataOffset: 0,
                                         dataStride: MemoryLayout<SCNVector3>.stride)
        let idx = (0..<UInt32(verts.count)).map { $0 }
        let el = SCNGeometryElement(indices: idx, primitiveType: .point)
        el.pointSize = 6
        el.minimumPointScreenSpaceRadius = 1.5
        el.maximumPointScreenSpaceRadius = 4
        let g = SCNGeometry(sources: [SCNGeometrySource(vertices: verts), colorSrc], elements: [el])
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.blendMode = .add
        m.writesToDepthBuffer = false
        g.materials = [m]
        let n = SCNNode(geometry: g)
        globe.addChildNode(n)
        pointsNode = n
    }

    // MARK: Orientation

    private func applyOrientation() {
        globe.eulerAngles = SCNVector3(Float(pitch), Float(yaw), 0)
        cameraNode.position = SCNVector3(0, 0, Float(distance))
    }

    /// Rotate so `lat/lon` faces the camera (used when a card opens).
    func focus(lat: Double, lon: Double, animated: Bool) {
        let r = GlobeMath.globeRotation(toFace: lat, lon: lon)
        // shortest way round
        var dy = r.yaw - yaw
        while dy > .pi { dy -= 2 * .pi }
        while dy < -.pi { dy += 2 * .pi }
        yaw += dy
        pitch = max(-1.2, min(1.2, r.pitch))
        velocity = (0, 0)
        if animated && !reducedMotion {
            animatingTo = true
            SCNTransaction.begin()
            SCNTransaction.animationDuration = 0.9
            SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            SCNTransaction.completionBlock = { [weak self] in self?.animatingTo = false }
            applyOrientation()
            SCNTransaction.commit()
        } else {
            applyOrientation()
        }
    }

    // MARK: Gestures

    private func installGestures() {
        let pan = UIPanGestureRecognizer(target: self, action: #selector(onPan(_:)))
        pan.maximumNumberOfTouches = 1
        view.addGestureRecognizer(pan)
        view.addGestureRecognizer(UIPinchGestureRecognizer(target: self, action: #selector(onPinch(_:))))
        let dbl = UITapGestureRecognizer(target: self, action: #selector(onDoubleTap))
        dbl.numberOfTapsRequired = 2
        view.addGestureRecognizer(dbl)
    }

    private var radiansPerPoint: Double {
        // roughly: the globe's screen radius in points
        let h = max(1, Double(view.bounds.height))
        return (distance - 1) * 1.1 / h * 2.2
    }

    @objc private func onPan(_ g: UIPanGestureRecognizer) {
        switch g.state {
        case .began: interacting = true; velocity = (0, 0)
        case .changed:
            let t = g.translation(in: view)
            g.setTranslation(.zero, in: view)
            yaw += Double(t.x) * radiansPerPoint
            pitch = max(-1.2, min(1.2, pitch + Double(t.y) * radiansPerPoint))
            applyOrientation()
        case .ended, .cancelled:
            interacting = false
            if !reducedMotion {
                let v = g.velocity(in: view)
                velocity = (Double(v.x) * radiansPerPoint, Double(v.y) * radiansPerPoint)
            }
        default: break
        }
    }

    @objc private func onPinch(_ g: UIPinchGestureRecognizer) {
        if g.state == .changed {
            distance = max(1.9, min(5.0, distance / Double(g.scale)))
            g.scale = 1
            applyOrientation()
        }
        interacting = g.state == .began || g.state == .changed
    }

    @objc private func onDoubleTap() {
        distance = distance > 2.6 ? 2.2 : 3.1
        SCNTransaction.begin(); SCNTransaction.animationDuration = reducedMotion ? 0 : 0.4
        applyOrientation()
        SCNTransaction.commit()
    }

    // MARK: Render loop (render thread)
    //
    // Projection of the country badges runs HERE, on SceneKit's render thread, where reading
    // `.presentation` and calling projectPoint is cheap (the scene lock is already held). It used to run
    // on the main thread, where every `.presentation` read waits for the render thread to finish a
    // frame: with rendersContinuously at 60 fps the main thread spent nearly all its time blocked
    // there, so SwiftUI animations (the hologram card's scan reveal) crawled and the card looked frozen.
    // Main-thread work per frame is now only the orientation step, and both hops are coalesced so a
    // busy main thread never builds up a queue.

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        let dt = lastTime == 0 ? 1 / 60 : min(0.05, time - lastTime)
        lastTime = time
        projLock.lock()
        let queue = !stepQueued
        stepQueued = true
        projLock.unlock()
        guard queue else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.projLock.lock(); self.stepQueued = false; self.projLock.unlock()
            self.step(dt: dt)
        }
    }

    func renderer(_ renderer: SCNSceneRenderer, didApplyAnimationsAtTime time: TimeInterval) {
        guard time - lastProjection > 1.0 / 30 else { return }
        projLock.lock()
        let list = _anchors
        let busy = projectionQueued
        if !busy { projectionQueued = true }
        projLock.unlock()
        guard !busy else { return }
        lastProjection = time
        let camWorld = cameraNode.presentation.worldPosition
        let cam = Vec3(x: Double(camWorld.x), y: Double(camWorld.y), z: Double(camWorld.z))
        let node = globe.presentation
        var out: [ProjectedBadge] = []
        out.reserveCapacity(list.count)
        for a in list {
            let v = GlobeMath.unitVector(lat: a.lat, lon: a.lon)
            let w = node.convertPosition(SCNVector3(Float(v.x), Float(v.y), Float(v.z)), to: nil)
            let wv = Vec3(x: Double(w.x), y: Double(w.y), z: Double(w.z))
            let p = renderer.projectPoint(w)
            out.append(ProjectedBadge(id: a.id, x: Double(p.x), y: Double(p.y), depth: Double(p.z), weight: a.weight,
                                      visible: GlobeMath.isVisible(wv, camera: cam)))
        }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.projLock.lock(); self.projectionQueued = false; self.projLock.unlock()
            self.onProjection?(out)
        }
    }

    private func step(dt: Double) {
        guard !interacting, !animatingTo else { return }
        var changed = false
        if abs(velocity.yaw) > 1e-4 || abs(velocity.pitch) > 1e-4 {
            yaw += velocity.yaw * dt
            pitch = max(-1.2, min(1.2, pitch + velocity.pitch * dt))
            let k = pow(0.05, dt)   // inertia decay
            velocity = (velocity.yaw * k, velocity.pitch * k)
            changed = true
        } else if autoRotate && !reducedMotion {
            yaw += 0.035 * dt
            changed = true
        }
        if changed { applyOrientation() }
    }

    /// Screen point of a lat/lon right now (for the hologram beam), nil if on the far side.
    func screenPoint(lat: Double, lon: Double) -> CGPoint? {
        let v = GlobeMath.unitVector(lat: lat, lon: lon)
        let w = globe.presentation.convertPosition(SCNVector3(Float(v.x), Float(v.y), Float(v.z)), to: nil)
        let c = cameraNode.presentation.worldPosition
        guard GlobeMath.isVisible(Vec3(x: Double(w.x), y: Double(w.y), z: Double(w.z)),
                                  camera: Vec3(x: Double(c.x), y: Double(c.y), z: Double(c.z))) else { return nil }
        let p = view.projectPoint(w)
        return CGPoint(x: CGFloat(p.x), y: CGFloat(p.y))
    }
}

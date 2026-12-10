import QuartzCore
import SceneKit
import SpriteKit
import UIKit

// MARK: - Vista de SceneKit que pasa los toques al mundo

final class GameSCNView: SCNView {
    weak var world: GameWorld?

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touches.first else { return }
        if (event?.allTouches?.count ?? 1) > 1 {
            world?.touchEnded()
            return
        }
        world?.touchBegan(t.location(in: self))
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touches.first else { return }
        if (event?.allTouches?.count ?? 1) > 1 { return }
        world?.touchMoved(t.location(in: self))
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { world?.touchEnded() }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { world?.touchEnded() }
}

// MARK: - Mundo 3D

final class GameWorld: NSObject {
    let game: GameState
    let view: GameSCNView
    let scene = SCNScene()
    let overlay: OverlayScene

    private let world = SCNNode()
    private let cameraNode = SCNNode()
    private let sun = SCNNode()
    private var terrain: VoxelTerrain?
    private let terrainMaterial = VoxelTerrain.makeMaterial()
    private var envNode: SCNNode?
    private var groundPhysics = SCNNode()
    private var builtGeneration = -1
    private var link: CADisplayLink?

    private var W: Int { game.gridW }
    private var H: Int { game.gridH }
    private var D: Int { game.gridD }

    // Cámara
    private var hudTop: CGFloat = 150
    private var hudBottom: CGFloat = 690
    private var coinTarget = CGPoint(x: 50, y: 80)
    private var fitDirty = true
    private var lastViewSize = CGSize.zero
    private var goalTarget = SIMD3<Float>(0, 0, 0)
    private var goalDist: Float = 50
    private var goalElev: Float = 0.85
    private var curTarget = SIMD3<Float>(0, 0, 0)
    private var curDist: Float = 50
    private var curYaw: Float = 0.3
    private var curElev: Float = 0.85
    private var userYaw: Float = 0
    private var panStartYaw: Float = 0
    private let baseYaw: Float = 0.32
    private let fovDeg: Float = 44
    private var fittedProgress: Double = -1
    private var shakeAmount: Float = 0
    private var cameraSnapped = false

    // Herramienta / máquina
    private let cursorRing = SCNNode()
    private let toolRig = SCNNode()
    private let toolPivot = SCNNode()
    private var toolModel: SCNNode?
    private var shownTool = -1
    private var machineRig: SCNNode?
    private var machineBody: SCNNode?
    private var machineArm: SCNNode?
    private var machineArmRest: Float = 0.35
    private var machineS: Float = 0
    private var machineGoalS: Float = 0
    private var machineLook = SIMD3<Float>(0, 0, 0)

    // Camión
    private let truckRig = SCNNode()
    private var truckWheels: [(node: SCNNode, axis: SIMD3<Float>)] = []
    private var wheelRadius: Float = 0.6
    private let mound = SCNNode()
    private var moundBase = SIMD3<Float>(0, 0, 0)
    private var moundSize = SIMD3<Float>(1, 1, 1)
    private var truckPark = SIMD3<Float>(0, 0, 0)
    private var truckX: Float = 0
    private var truckPhase = 0          // 0 estacionado, 1 se va, 2 afuera, 3 vuelve
    private var truckPhaseTime: CFTimeInterval = 0
    private var shownFill: Float = 0
    private var tripFill: Float?

    // Obreros
    private var workerNodes: [(root: SCNNode, body: SCNNode, anchor: (Int, Int), animated: Bool)] = []
    private var shownWorkers = -1

    // Efectos
    private let fxRoot = SCNNode()
    private var clodPool: [SCNNode] = []
    private var liveClods: [(node: SCNNode, death: CFTimeInterval)] = []
    private var clodGeos: [SCNGeometry] = []
    private var emitters: [SCNNode] = []
    private var emitterIndex = 0
    private var dustSystems: [SCNParticleSystem] = []
    private var sparkSystem: SCNParticleSystem?
    private var goldSystem: SCNParticleSystem?
    private var liveProps: [(node: SCNNode, death: CFTimeInterval)] = []

    // Estado del juego
    private var touchPoint: CGPoint?
    private var lastDig: CFTimeInterval = 0
    private var lastWorker: CFTimeInterval = 0
    private var lastFullHint: CFTimeInterval = 0
    private var lastTick: CFTimeInterval = 0
    private var now: CFTimeInterval = 0
    private var startTime: CFTimeInterval = 0
    private var everTouched = false
    private var demoTouch = false
    private var comboBlocks = 0
    private var comboLevel = 0
    private var lastBreak: CFTimeInterval = 0
    private var lastHit: VoxelHit?
    private var lastProgressSave: CFTimeInterval = 0

    init(game: GameState) {
        self.game = game
        view = GameSCNView(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        overlay = OverlayScene(size: CGSize(width: 393, height: 852))
        super.init()
        if game.voxHP.isEmpty { game.generateGrid() }
        setupView()
        setupScene()
        rebuildLot()
        demoTouch = game.demoMode == "partida"
        let l = CADisplayLink(target: self, selector: #selector(tick(_:)))
        l.preferredFramesPerSecond = 60
        l.add(to: .main, forMode: .common)
        link = l
    }

    // MARK: Armado

    private func setupView() {
        view.world = self
        view.scene = scene
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond = 60
        view.rendersContinuously = true
        view.isPlaying = true
        view.backgroundColor = Palette.skyHorizon
        view.autoenablesDefaultLighting = false
        view.allowsCameraControl = false
        view.isMultipleTouchEnabled = true
        view.overlaySKScene = overlay
        let pan = UIPanGestureRecognizer(target: self, action: #selector(twoFingerPan(_:)))
        pan.minimumNumberOfTouches = 2
        pan.maximumNumberOfTouches = 2
        view.addGestureRecognizer(pan)
    }

    private func setupScene() {
        scene.rootNode.addChildNode(world)
        // Cielo: gradiente en un cubemap (arriba azul, horizonte claro)
        let sky = Self.skyCube()
        scene.background.contents = sky
        scene.lightingEnvironment.contents = sky
        scene.lightingEnvironment.intensity = 1.1
        scene.fogColor = Palette.skyHorizon
        scene.fogStartDistance = 75
        scene.fogEndDistance = 230
        scene.fogDensityExponent = 1.3
        scene.physicsWorld.gravity = SCNVector3(0, -24, 0)

        // Cámara
        let cam = SCNCamera()
        cam.projectionDirection = .horizontal
        cam.fieldOfView = CGFloat(fovDeg)
        cam.zNear = 0.5
        cam.zFar = 500
        cam.wantsHDR = false
        cameraNode.camera = cam
        scene.rootNode.addChildNode(cameraNode)
        view.pointOfView = cameraNode

        // Sol con sombras suaves
        let light = SCNLight()
        light.type = .directional
        light.intensity = 980
        light.color = UIColor(red: 1.0, green: 0.96, blue: 0.88, alpha: 1)
        light.castsShadow = true
        light.shadowMode = .forward
        light.shadowSampleCount = 8
        light.shadowRadius = 2.2
        light.shadowMapSize = CGSize(width: 2048, height: 2048)
        light.shadowColor = UIColor(red: 0.12, green: 0.1, blue: 0.22, alpha: 0.5)
        light.shadowBias = 0.6
        light.automaticallyAdjustsShadowProjection = false
        light.zNear = 1
        light.zFar = 400
        sun.light = light
        scene.rootNode.addChildNode(sun)

        let amb = SCNNode()
        amb.light = SCNLight()
        amb.light?.type = .ambient
        amb.light?.intensity = 420
        amb.light?.color = UIColor(red: 0.78, green: 0.84, blue: 1.0, alpha: 1)
        scene.rootNode.addChildNode(amb)

        // Luz de relleno del lado opuesto (sin sombra) para que las paredes en sombra no queden negras
        let fill = SCNNode()
        fill.light = SCNLight()
        fill.light?.type = .directional
        fill.light?.intensity = 220
        fill.light?.color = UIColor(red: 0.75, green: 0.85, blue: 1.0, alpha: 1)
        fill.eulerAngles = SCNVector3(-0.5, 2.6, 0)
        scene.rootNode.addChildNode(fill)

        world.addChildNode(fxRoot)
        world.addChildNode(truckRig)
        world.addChildNode(toolRig)
        toolRig.addChildNode(toolPivot)
        toolRig.opacity = 0

        // Aro que marca el alcance de la herramienta
        let ring = SCNTorus(ringRadius: 1, pipeRadius: 0.035)
        ring.ringSegmentCount = 40
        ring.pipeSegmentCount = 6
        let rm = SCNMaterial()
        rm.lightingModel = .constant
        rm.diffuse.contents = UIColor(hex: 0xFFE066, alpha: 0.85)
        rm.readsFromDepthBuffer = false
        rm.writesToDepthBuffer = false
        ring.materials = [rm]
        cursorRing.geometry = ring
        cursorRing.renderingOrder = 50
        cursorRing.castsShadow = false
        cursorRing.opacity = 0
        world.addChildNode(cursorRing)

        setupEffects()
    }

    private static func skyCube() -> [UIImage] {
        let top = UIColor(hex: 0x3D9BF0), mid = UIColor(hex: 0x86CCFA), hor = UIColor(hex: 0xDDF3FF)
        let low = UIColor(hex: 0xCDE9D9)
        let s = CGSize(width: 64, height: 64)
        let side = Art.render(s, opaque: true) { ctx in
            Art.gradient(ctx, in: CGRect(origin: .zero, size: s), colors: [top, mid, hor, low],
                         locations: [0, 0.32, 0.5, 1])
        }
        let up = Art.render(s, opaque: true) { ctx in
            ctx.setFillColor(top.cgColor)
            ctx.fill(CGRect(origin: .zero, size: s))
        }
        let down = Art.render(s, opaque: true) { ctx in
            ctx.setFillColor(low.cgColor)
            ctx.fill(CGRect(origin: .zero, size: s))
        }
        return [side, side, up, down, side, side]
    }

    /// Arma (o rearma) todo lo que depende del tamaño del lote.
    private func rebuildLot() {
        builtGeneration = game.gridGeneration
        terrain?.root.removeFromParentNode()
        let t = VoxelTerrain(game: game, material: terrainMaterial)
        terrain = t
        world.addChildNode(t.root)
        t.flush(now: 0, withPhysics: true)

        buildEnvironment()
        buildTruck()
        shownWorkers = -1
        shownTool = -1
        refreshWorkers()
        refreshTool()

        // Sol apuntando al centro del lote
        let center = SIMD3<Float>(Float(W) / 2, -Float(H) * 0.3, Float(D) / 2)
        let sunDir = simd_normalize(SIMD3<Float>(0.55, -1.25, -0.75))
        sun.simdPosition = center - sunDir * 150
        sun.simdLook(at: center)
        sun.light?.orthographicScale = CGFloat(Float(max(W, D)) * 0.5 + 16)

        fitDirty = true
        cameraSnapped = false
        startTime = now
    }

    // MARK: Ambiente (pasto, calle, casas, árboles, alambrado…)

    private func buildEnvironment() {
        envNode?.removeFromParentNode()
        groundPhysics.removeFromParentNode()
        groundPhysics = SCNNode()
        let holder = SCNNode()
        let ground = SCNNode()     // pisos (cada uno con su material repetido)
        let env = SCNNode()        // utilería estática: se junta en pocas mallas
        let Wf = Float(W), Df = Float(D)
        let far: Float = 150
        let yardX0: Float = -9, yardX1 = Wf + 9, yardZ0: Float = -10
        let apron: Float = 5.5

        func plane(_ x0: Float, _ x1: Float, _ z0: Float, _ z1: Float, y: Float, image: UIImage, tile: Float,
                   physics: Bool) {
            let w = x1 - x0, l = z1 - z0
            guard w > 0.01, l > 0.01 else { return }
            let p = SCNPlane(width: CGFloat(w), height: CGFloat(l))
            let m = SCNMaterial()
            m.lightingModel = .lambert
            m.diffuse.contents = image
            m.diffuse.wrapS = .repeat
            m.diffuse.wrapT = .repeat
            m.diffuse.mipFilter = .linear
            m.diffuse.maxAnisotropy = 8
            m.diffuse.contentsTransform = SCNMatrix4MakeScale(w / tile, l / tile, 1)
            p.materials = [m]
            let n = SCNNode(geometry: p)
            n.eulerAngles.x = -.pi / 2
            n.simdPosition = SIMD3((x0 + x1) / 2, y, (z0 + z1) / 2)
            n.castsShadow = false
            ground.addChildNode(n)
            guard physics else { return }
            // Piso físico para los terrones que caen afuera del pozo
            let box = SCNBox(width: CGFloat(w), height: 1, length: CGFloat(l), chamferRadius: 0)
            let body = SCNPhysicsBody(type: .static, shape: SCNPhysicsShape(geometry: box, options: nil))
            body.categoryBitMask = 1
            body.collisionBitMask = 2
            let pn = SCNNode()
            pn.simdPosition = SIMD3((x0 + x1) / 2, -0.5, (z0 + z1) / 2)
            pn.physicsBody = body
            groundPhysics.addChildNode(pn)
        }
        // Pasto alrededor (cuatro rectángulos que dejan el hueco del lote)
        let grass = TerrainAtlas.grassImage()
        plane(-far, Wf + far, -far, 0, y: 0, image: grass, tile: 8, physics: true)
        plane(-far, Wf + far, Df, Df + far, y: 0, image: grass, tile: 8, physics: true)
        plane(-far, 0, 0, Df, y: 0, image: grass, tile: 8, physics: true)
        plane(Wf, Wf + far, 0, Df, y: 0, image: grass, tile: 8, physics: true)
        // Tierra apisonada del obrador alrededor del pozo
        let dirt = TerrainAtlas.packedDirtImage()
        plane(-apron, Wf + apron, -apron, 0, y: 0.012, image: dirt, tile: 4, physics: false)
        plane(-apron, 0, 0, Df + 0.8, y: 0.012, image: dirt, tile: 4, physics: false)
        plane(Wf, Wf + apron, 0, Df + 0.8, y: 0.012, image: dirt, tile: 4, physics: false)
        plane(0, Wf, Df, Df + 0.8, y: 0.012, image: dirt, tile: 4, physics: false)

        // Borde del lote: tablones de madera que marcan dónde se cava
        let wood = Mat.color(0xD9A75E), wood2 = Mat.color(0xB9834A)
        let t: CGFloat = 0.32
        env.addChildNode(Prim.box(CGFloat(Wf) + 2 * t, 0.3, t, wood, chamfer: 0.06, at: SCNVector3(Wf / 2, 0.15, -Float(t) / 2)))
        env.addChildNode(Prim.box(CGFloat(Wf) + 2 * t, 0.3, t, wood, chamfer: 0.06, at: SCNVector3(Wf / 2, 0.15, Df + Float(t) / 2)))
        env.addChildNode(Prim.box(t, 0.3, CGFloat(Df), wood2, chamfer: 0.06, at: SCNVector3(-Float(t) / 2, 0.15, Df / 2)))
        env.addChildNode(Prim.box(t, 0.3, CGFloat(Df), wood2, chamfer: 0.06, at: SCNVector3(Wf + Float(t) / 2, 0.15, Df / 2)))
        let stake = Mat.color(0xFF7B1C)
        for (cx, cz) in [(Float(-0.2), Float(-0.2)), (Wf + 0.2, -0.2), (-0.2, Df + 0.2), (Wf + 0.2, Df + 0.2)] {
            env.addChildNode(Prim.box(0.3, 0.9, 0.3, stake, chamfer: 0.06, at: SCNVector3(cx, 0.45, cz)))
        }

        // Vereda y calle adelante del lote
        let roadZ = Df + 6.2
        env.addChildNode(Prim.box(CGFloat(Wf + 2 * far), 0.16, 2.0, Mat.color(0xDCD4C2), chamfer: 0.02,
                                  at: SCNVector3(Wf / 2, 0.06, Df + 1.9)))
        env.addChildNode(Prim.box(CGFloat(Wf + 2 * far), 0.24, 0.3, Mat.color(0xBFB8A8), chamfer: 0.03,
                                  at: SCNVector3(Wf / 2, 0.08, Df + 3.0)))
        env.addChildNode(Prim.box(CGFloat(Wf + 2 * far), 0.1, 6.0, Mat.color(0x4E535C), chamfer: 0,
                                  at: SCNVector3(Wf / 2, 0.0, roadZ)))
        env.addChildNode(Prim.box(CGFloat(Wf + 2 * far), 0.24, 0.3, Mat.color(0xBFB8A8), chamfer: 0.03,
                                  at: SCNVector3(Wf / 2, 0.08, roadZ + 3.1)))
        env.addChildNode(Prim.box(CGFloat(Wf + 2 * far), 0.16, 2.0, Mat.color(0xDCD4C2), chamfer: 0.02,
                                  at: SCNVector3(Wf / 2, 0.06, roadZ + 4.3)))
        var x: Float = -far
        let dash = Mat.unlit(UIColor(hex: 0xF4E7B0), key: "dash")
        while x < Wf + far {
            env.addChildNode(Prim.box(2.2, 0.02, 0.22, dash, chamfer: 0, at: SCNVector3(x, 0.06, roadZ)))
            x += 5
        }
        truckPark = SIMD3(Wf * 0.5 + 1, 0.05, roadZ - 1.3)

        // Alambrado del obrador (atrás y a los costados)
        var fx = yardX0 + 2
        while fx <= yardX1 - 2 + 0.01 {
            let f = ModelLibrary.instance("fence", fit: .length(4))
            f.simdPosition = SIMD3(fx, 0, yardZ0)
            env.addChildNode(f)
            fx += 4
        }
        var fz = yardZ0 + 2
        while fz <= Df - 1 {
            for side in [yardX0, yardX1] {
                let f = ModelLibrary.instance("fence", fit: .length(4))
                f.simdPosition = SIMD3(side, 0, fz)
                f.eulerAngles.y = .pi / 2
                env.addChildNode(f)
            }
            fz += 4
        }

        // Casas del barrio (lejos del pozo, alrededor)
        let houseNames = ["house_1", "house_2", "house_3"]
        var k = 0
        var hx: Float = -34
        while hx < Wf + 36 {
            let h = ModelLibrary.instance(houseNames[k % 3], fit: .height(Float(7.5 + Double(k % 2) * 1.3)))
            h.simdPosition = SIMD3(hx, 0, yardZ0 - 10)
            h.eulerAngles.y = Float(k % 2) * 0.08
            env.addChildNode(h)
            hx += 15
            k += 1
        }
        for (i, z) in [Df * 0.1, Df * 0.75].enumerated() {
            let a = ModelLibrary.instance(houseNames[(i + 1) % 3], fit: .height(7.5))
            a.simdPosition = SIMD3(yardX0 - 12, 0, z)
            a.eulerAngles.y = .pi / 2
            env.addChildNode(a)
            let b = ModelLibrary.instance(houseNames[(i + 2) % 3], fit: .height(8))
            b.simdPosition = SIMD3(yardX1 + 12, 0, z + 3)
            b.eulerAngles.y = -.pi / 2
            env.addChildNode(b)
        }
        for (i, hx2) in [Wf * 0.5 - 30, Wf * 0.5 - 15, Wf * 0.5, Wf * 0.5 + 15, Wf * 0.5 + 30].enumerated() {
            let h = ModelLibrary.instance(houseNames[i % 3], fit: .height(7.5))
            h.simdPosition = SIMD3(hx2, 0, roadZ + 13)
            h.eulerAngles.y = .pi
            env.addChildNode(h)
        }

        // Árboles y arbustos
        var rng = SeededRNG(seed: UInt64(W * 31 + D))
        var trees: [(Float, Float)] = [
            (yardX0 - 4, yardZ0 - 3), (yardX1 + 4, yardZ0 - 4), (Wf * 0.5 - 8, yardZ0 - 5), (Wf * 0.5 + 7, yardZ0 - 4),
            (yardX0 - 5, Df * 0.45), (yardX1 + 5, Df * 0.5), (yardX0 - 3, Df + 1.5), (yardX1 + 3, Df + 1.2),
            (-30, yardZ0 - 7), (Wf + 30, yardZ0 - 7), (Wf * 0.5 - 9, roadZ + 6.5), (Wf * 0.5 + 9, roadZ + 6.5),
            (yardX0 - 16, yardZ0 - 2), (yardX1 + 16, yardZ0 - 1), (yardX0 - 7, Df + 1.6), (yardX1 + 8, Df + 1.4),
        ]
        for _ in 0..<4 {
            trees.append((Float.random(in: -60 ... -18, using: &rng), Float.random(in: -50...Df, using: &rng)))
            trees.append((Float.random(in: (Wf + 18)...(Wf + 60), using: &rng), Float.random(in: -50...Df, using: &rng)))
        }
        for (i, t) in trees.enumerated() {
            let tr = ModelLibrary.instance("tree_\(i % 3 + 1)", fit: .height(6.5))
            tr.simdPosition = SIMD3(t.0, 0, t.1)
            let sc = Float.random(in: 0.8...1.25, using: &rng)
            tr.scale = SCNVector3(sc, sc, sc)
            tr.eulerAngles.y = Float(i) * 1.7
            env.addChildNode(tr)
        }
        for i in 0..<10 {
            let b = ModelLibrary.instance("bush", fit: .height(1.3))
            let side = i % 2 == 0 ? yardX0 - 1.2 : yardX1 + 1.2
            b.simdPosition = SIMD3(side, 0, yardZ0 + 3 + Float(i / 2) * (Df + 6) / 5)
            b.eulerAngles.y = Float(i) * 2.1
            env.addChildNode(b)
        }

        // Obrador: casilla, baño químico, tanque, ladrillos, arena, caños, conos, carretilla
        func put(_ name: String, _ fit: ModelLibrary.Fit, _ px: Float, _ pz: Float, yaw: Float = 0) {
            let n = ModelLibrary.instance(name, fit: fit)
            n.simdPosition = SIMD3(px, 0, pz)
            n.eulerAngles.y = yaw
            env.addChildNode(n)
        }
        put("site_office", .length(6), yardX1 - 4.2, yardZ0 + 2.0)
        put("toilet", .height(2.3), yardX0 + 1.4, yardZ0 + 1.4, yaw: 0.3)
        put("toilet", .height(2.3), yardX0 + 2.8, yardZ0 + 1.3, yaw: 0.1)
        put("water_tank", .height(7), yardX0 + 2.0, Df * 0.3)
        put("bricks", .length(2.2), yardX1 - 1.8, Df - 2.5, yaw: 0.2)
        put("bricks", .length(2.2), yardX1 - 1.8, Df - 5.2, yaw: 0.5)
        put("sand", .length(4), yardX1 - 2.2, Df * 0.32)
        put("pipes", .length(4), yardX0 + 1.8, Df - 3.5)
        put("wheelbarrow", .length(2.0), -4.6, Df + 0.2, yaw: 0.7)
        for cx in [-1.4, Wf + 1.4, truckPark.x - 6, truckPark.x + 6] {
            put("cone", .height(1.0), cx, Df + 1.6)
        }

        holder.addChildNode(ground)
        holder.addChildNode(MeshMerge.merge(env))
        addClouds(to: holder)
        world.addChildNode(holder)
        world.addChildNode(groundPhysics)
        envNode = holder
    }

    private func addClouds(to node: SCNNode) {
        var rng = SeededRNG(seed: 11)
        for k in 0..<7 {
            guard let img = Art.image("cloud_\(k % 3 + 1)") else { continue }
            let w = CGFloat.random(in: 26...44, using: &rng)
            let p = SCNPlane(width: w, height: w * 0.5)
            let m = SCNMaterial()
            m.lightingModel = .constant
            m.diffuse.contents = img
            m.isDoubleSided = true
            m.writesToDepthBuffer = false
            p.materials = [m]
            let n = SCNNode(geometry: p)
            n.castsShadow = false
            n.simdPosition = SIMD3(Float.random(in: -120...160, using: &rng), Float.random(in: 38...70, using: &rng),
                                   Float.random(in: -240 ... -150, using: &rng))
            n.constraints = [SCNBillboardConstraint()]
            node.addChildNode(n)
        }
    }

    // MARK: Camión

    private func buildTruck() {
        truckRig.childNodes.forEach { $0.removeFromParentNode() }
        truckWheels = []
        let model = ModelLibrary.instance("truck", fit: .length(7.6))
        truckRig.addChildNode(model)
        truckRig.simdPosition = truckPark
        truckX = truckPark.x
        truckPhase = 0
        tripFill = nil
        game.truckAway = false

        model.enumerateHierarchy { n, _ in
            if let name = n.name?.lowercased(), name.hasPrefix("wheel") {
                let a = n.convertVector(SCNVector3(0, 0, 1), from: self.truckRig)
                let axis = simd_normalize(SIMD3<Float>(Float(a.x), Float(a.y), Float(a.z)))
                self.truckWheels.append((n, axis))
            }
        }
        if let b = ModelLibrary.bounds(of: model) { wheelRadius = max(0.3, (b.max.y - b.min.y) * 0.17) }

        // Montículo de tierra en la caja
        let bed = model.childNode(withName: "dump_bed", recursively: true)
        var lo = SIMD3<Float>(-3.5, 1.3, -1.2), hi = SIMD3<Float>(1.1, 3.0, 1.2)
        if let bed = bed, let b = ModelLibrary.bounds(of: bed, in: truckRig) {
            lo = b.min
            hi = b.max
        } else if let b = ModelLibrary.bounds(of: model, in: truckRig) {
            let len = b.max.x - b.min.x
            lo = SIMD3(b.min.x + len * 0.04, b.min.y + (b.max.y - b.min.y) * 0.4, b.min.z)
            hi = SIMD3(b.min.x + len * 0.6, b.max.y, b.max.z)
        }
        moundBase = SIMD3((lo.x + hi.x) / 2, lo.y + (hi.y - lo.y) * 0.22, (lo.z + hi.z) / 2)
        moundSize = SIMD3((hi.x - lo.x) * 0.47, (hi.y - lo.y) * 0.95, (hi.z - lo.z) * 0.43)
        mound.geometry = Self.heapGeometry()
        mound.castsShadow = true
        mound.simdPosition = moundBase
        mound.isHidden = true
        if let bed = bed {
            // Que el montículo siga a la caja si se inclina
            let p = bed.convertPosition(SCNVector3(moundBase), from: truckRig)
            mound.position = p
            bed.addChildNode(mound)
        } else {
            truckRig.addChildNode(mound)
        }
        shownFill = -1
    }

    /// Pila de tierra (malla de alturas con bultos), de -1…1 en X/Z y altura 1.
    private static func heapGeometry() -> SCNGeometry {
        let nx = 18, nz = 12
        func h(_ u: Float, _ v: Float) -> Float {
            let r = min(1, sqrt(u * u + v * v * 1.1))
            let base = max(0, 1 - pow(r, 2.4))
            let bumps = 0.1 * sin(u * 7 + 1) * cos(v * 6) + 0.06 * sin(u * 13 + v * 9) + 0.05 * cos(v * 11 - u * 4)
            return max(0, base * (1 + bumps)) + (r < 0.97 ? 0.04 : 0)
        }
        var pos: [Float] = [], nor: [Float] = [], uv: [Float] = [], col: [Float] = []
        var idx: [UInt32] = []
        let e: Float = 0.02
        for j in 0...nz {
            for i in 0...nx {
                let u = -1 + 2 * Float(i) / Float(nx), v = -1 + 2 * Float(j) / Float(nz)
                let y = h(u, v)
                pos += [u, y, v]
                let n = simd_normalize(SIMD3<Float>(-(h(u + e, v) - h(u - e, v)) / (2 * e), 1,
                                                    -(h(u, v + e) - h(u, v - e)) / (2 * e)))
                nor += [n.x, n.y, n.z]
                uv += [u * 2, v * 2]
                let shade = 0.72 + 0.3 * y + 0.06 * sin(u * 23 + v * 17)
                col += [shade, shade * 0.97, shade * 0.95, 1]
            }
        }
        for j in 0..<nz {
            for i in 0..<nx {
                let a = UInt32(j * (nx + 1) + i), b = a + 1, c = a + UInt32(nx + 1), d = c + 1
                idx += [a, c, b, b, c, d]
            }
        }
        let g = SCNGeometry(sources: [MeshMerge.source(pos, .vertex, 3), MeshMerge.source(nor, .normal, 3),
                                      MeshMerge.source(uv, .texcoord, 2), MeshMerge.source(col, .color, 4)],
                            elements: [SCNGeometryElement(indices: idx, primitiveType: .triangles)])
        let m = SCNMaterial()
        m.lightingModel = .lambert
        m.diffuse.contents = Art.image("hole_bg") ?? UIColor(hex: 0x7A4E2C)
        m.diffuse.wrapS = .repeat
        m.diffuse.wrapT = .repeat
        m.multiply.contents = UIColor(red: 1.0, green: 0.82, blue: 0.62, alpha: 1)
        m.isDoubleSided = true
        g.materials = [m]
        return g
    }

    private func updateTruck(dt: Float) {
        let away: Float = 95
        let t = Float(now - truckPhaseTime)
        let oldX = truckX
        switch truckPhase {
        case 1:
            let d: Float = 1.7
            let k = min(1, t / d)
            truckX = truckPark.x + away * k * k
            if k >= 1 {
                truckPhase = 2
                truckPhaseTime = now
                tripFill = 0
            }
        case 2:
            truckX = truckPark.x + away
            if t > 0.5 {
                truckPhase = 3
                truckPhaseTime = now
                truckX = truckPark.x - away
            }
        case 3:
            let d: Float = 1.8
            let k = min(1, t / d)
            let e = 1 - (1 - k) * (1 - k)
            truckX = truckPark.x - away * (1 - e)
            if k >= 1 {
                truckPhase = 0
                tripFill = nil
                game.truckAway = false
                truckRig.runAction(.sequence([.moveBy(x: 0, y: 0.12, z: 0, duration: 0.07),
                                              .moveBy(x: 0, y: -0.12, z: 0, duration: 0.1)]))
            }
        default:
            truckX = truckPark.x
        }
        truckRig.simdPosition.x = truckX
        // Ruedas: giran según lo que avanzó el camión
        var dx = truckX - oldX
        if abs(dx) > 50 { dx = 0 }
        if abs(dx) > 0.0001 {
            let angle = -dx / wheelRadius
            for w in truckWheels {
                w.node.simdLocalRotate(by: simd_quatf(angle: angle, axis: w.axis))
            }
        }
        // Montículo de la caja
        let target = tripFill ?? Float(min(1, Double(game.load) / Double(max(game.capacity, 1))))
        if abs(shownFill - target) > 0.002 {
            shownFill = shownFill < 0 ? target : shownFill + (target - shownFill) * min(1, dt * 8)
            mound.isHidden = shownFill < 0.01
            let f = max(0.03, shownFill)
            mound.scale = SCNVector3(moundSize.x, moundSize.y * f, moundSize.z)
        }
    }

    // MARK: Herramienta en la mano o máquina

    private func refreshTool() {
        guard shownTool != game.toolIndex else { return }
        shownTool = game.toolIndex
        let tool = game.tool
        toolModel?.removeFromParentNode()
        toolModel = nil
        machineRig?.removeFromParentNode()
        machineRig = nil
        machineArm = nil
        machineBody = nil

        // Aro de alcance
        if let torus = cursorRing.geometry as? SCNTorus {
            torus.ringRadius = CGFloat(tool.radius)
        }

        if tool.isMachine {
            let size: Float = game.toolIndex >= 5 ? 9 : (game.toolIndex == 4 ? 7.5 : 5)
            let m = ModelLibrary.instance(tool.model, fit: .length(size))
            let rig = SCNNode()
            let body = SCNNode()
            body.addChildNode(m)
            rig.addChildNode(body)
            world.addChildNode(rig)
            machineRig = rig
            machineBody = body
            machineArm = m.childNode(withName: "arm", recursively: true)
            machineArmRest = Float(machineArm?.eulerAngles.x ?? 0)
            machineS = perimeterLength * 0.5
            machineGoalS = machineS
            machineLook = SIMD3(Float(W) / 2, -2, Float(D) / 2)
            placeMachine(dt: 1)
        } else {
            let m = ModelLibrary.instance(tool.model, fit: .height(game.toolIndex == 1 ? 2.6 : 2.2))
            toolModel = m
            toolPivot.addChildNode(m)
            if tool.model == "tool_pickaxe" {
                m.simdPosition = SIMD3(0, 0, 0)
                toolPivot.simdPosition = SIMD3(0, 0.7, 1.9)
                toolPivot.simdEulerAngles = SIMD3(0.2, 0, 0)
            } else {
                let h: Float = game.toolIndex == 1 ? 2.6 : 2.2
                m.simdPosition = SIMD3(0, -h, 0)
                toolPivot.simdPosition = SIMD3(0, 1.6, 1.15)
                toolPivot.simdEulerAngles = SIMD3(0.62, 0, 0)
            }
            if game.toolIndex == 1 { m.scale = SCNVector3(1.35, 1, 1.35) }
        }
        fitDirty = true
    }

    /// Recorrido de la máquina por el borde del pozo: costado izquierdo, fondo y costado derecho.
    private var perimeterLength: Float { Float(D + 2) * 2 + Float(W + 8) }

    private func perimeterPoint(_ s: Float) -> (pos: SIMD3<Float>, inward: SIMD3<Float>) {
        let off: Float = 3.4
        let left = Float(D + 2), back = Float(W + 8)
        if s < left {
            return (SIMD3(-off, 0, Float(D) - 1 - s), SIMD3(1, 0, 0))
        } else if s < left + back {
            let u = s - left
            return (SIMD3(-off - 0.6 + u, 0, -off), SIMD3(0, 0, 1))
        } else {
            let u = s - left - back
            return (SIMD3(Float(W) + off, 0, -1 - 2 + u), SIMD3(-1, 0, 0))
        }
    }

    private func nearestPerimeterS(to p: SIMD3<Float>) -> Float {
        var best: Float = 0, bestD = Float.greatestFiniteMagnitude
        var s: Float = 0
        while s <= perimeterLength {
            let q = perimeterPoint(s).pos
            let d = simd_length_squared(SIMD2(q.x - p.x, q.z - p.z))
            if d < bestD { bestD = d; best = s }
            s += 0.5
        }
        return best
    }

    private func placeMachine(dt: Float) {
        guard let rig = machineRig else { return }
        let diff = machineGoalS - machineS
        let step = min(abs(diff), 14 * dt)
        machineS += diff > 0 ? step : -step
        let (pos, inward) = perimeterPoint(machineS)
        rig.simdPosition = pos
        var toPoint = machineLook - pos
        toPoint.y = 0
        let dir = simd_length(toPoint) > 0.1 ? simd_normalize(toPoint) : inward
        let blend = simd_normalize(dir * 0.75 + inward * 0.25)
        let yaw = atan2(blend.x, blend.z)
        let cur = rig.simdEulerAngles.y
        var dy = yaw - cur
        while dy > .pi { dy -= 2 * .pi }
        while dy < -.pi { dy += 2 * .pi }
        rig.simdEulerAngles.y = cur + dy * min(1, dt * 8)
    }

    private func animateMachineDig(at p: SIMD3<Float>) {
        guard let rig = machineRig, let body = machineBody else { return }
        machineLook = p
        machineGoalS = nearestPerimeterS(to: p)
        let dur = max(0.08, min(0.2, game.digInterval * 0.9))
        if let arm = machineArm {
            let horiz = simd_length(SIMD2(p.x - rig.simdPosition.x, p.z - rig.simdPosition.z))
            let drop = 2.5 - p.y
            let target = max(0.15, min(1.3, atan2(drop, max(horiz, 1)) + 0.1))
            arm.removeAction(forKey: "dig")
            let down = SCNAction.rotateTo(x: CGFloat(target), y: CGFloat(arm.eulerAngles.y),
                                          z: CGFloat(arm.eulerAngles.z), duration: dur * 0.45)
            down.timingMode = .easeIn
            let up = SCNAction.rotateTo(x: CGFloat(machineArmRest - 0.1), y: CGFloat(arm.eulerAngles.y),
                                        z: CGFloat(arm.eulerAngles.z), duration: dur * 0.55)
            up.timingMode = .easeOut
            arm.runAction(.sequence([down, up]), forKey: "dig")
        }
        // Todo el equipo "empuja" un poco hacia el punto
        body.removeAction(forKey: "dig")
        let lunge = SCNAction.group([.moveBy(x: 0, y: 0, z: 0.35, duration: dur * 0.4),
                                     .rotateTo(x: 0.07, y: 0, z: 0, duration: dur * 0.4)])
        let back = SCNAction.group([.move(to: SCNVector3Zero, duration: dur * 0.6),
                                    .rotateTo(x: 0, y: 0, z: 0, duration: dur * 0.6)])
        body.runAction(.sequence([lunge, back]), forKey: "dig")
    }

    private func animateHandTool() {
        guard toolModel != nil else { return }
        let dur = max(0.09, min(0.2, game.digInterval * 0.95))
        toolPivot.removeAction(forKey: "swing")
        let isPick = game.tool.model == "tool_pickaxe"
        let raised: CGFloat = isPick ? 0.25 : -0.15
        let strike: CGFloat = isPick ? -1.85 : 0.62
        let a = SCNAction.rotateTo(x: raised, y: 0, z: 0, duration: dur * 0.35)
        a.timingMode = .easeOut
        let b = SCNAction.rotateTo(x: strike, y: 0, z: 0, duration: dur * 0.65)
        b.timingMode = .easeIn
        toolPivot.runAction(.sequence([a, b]), forKey: "swing")
    }

    // MARK: Obreros

    private func refreshWorkers() {
        let n = min(game.workers, 8)
        guard n != shownWorkers else { return }
        shownWorkers = n
        workerNodes.forEach { $0.root.removeFromParentNode() }
        workerNodes = []
        let Wf = Float(W), Df = Float(D)
        let spots: [(SIMD3<Float>, Float, (Int, Int))] = [
            (SIMD3(-1.0, 0, Df * 0.32), .pi / 2, (0, Int(Df * 0.32))),
            (SIMD3(Wf * 0.3, 0, -1.0), 0, (Int(Wf * 0.3), 0)),
            (SIMD3(Wf + 1.0, 0, Df * 0.4), -.pi / 2, (W - 1, Int(Df * 0.4))),
            (SIMD3(Wf * 0.72, 0, -1.0), 0, (Int(Wf * 0.72), 0)),
            (SIMD3(-1.0, 0, Df * 0.7), .pi / 2, (0, Int(Df * 0.7))),
            (SIMD3(Wf + 1.0, 0, Df * 0.78), -.pi / 2, (W - 1, Int(Df * 0.78))),
            (SIMD3(Wf * 0.12, 0, Df + 1.0), .pi, (Int(Wf * 0.12), D - 1)),
            (SIMD3(Wf * 0.88, 0, Df + 1.0), .pi, (Int(Wf * 0.88), D - 1)),
        ]
        for i in 0..<n {
            let (pos, yaw, anchor) = spots[i]
            let root = SCNNode()
            root.simdPosition = pos
            root.eulerAngles.y = yaw
            let body = SCNNode()
            root.addChildNode(body)
            var model = ModelLibrary.instance("worker", fit: .height(2.4))
            var animated = false
            model.enumerateHierarchy { node, _ in
                for key in node.animationKeys {
                    if let player = node.animationPlayer(forKey: key) {
                        player.animation.repeatCount = .greatestFiniteMagnitude
                        player.speed = CGFloat(0.9 + 0.05 * Double(i))
                        player.play()
                        animated = true
                    }
                }
            }
            if !animated { model = MeshMerge.merge(model) }
            body.addChildNode(model)
            if !animated {
                // Pala en las manos
                let shovel = ModelLibrary.instance("tool_shovel", fit: .height(1.9))
                shovel.simdPosition = SIMD3(0.35, 0.05, 0.75)
                shovel.simdEulerAngles = SIMD3(0.35, 0, -0.1)
                body.addChildNode(shovel)
                body.runAction(.sequence([.wait(duration: Double(i) * 0.23),
                                          .repeatForever(.sequence([.rotateTo(x: 0.03, y: 0, z: 0.03, duration: 0.9),
                                                                    .rotateTo(x: 0, y: 0, z: -0.03, duration: 0.9)]))]))
            }
            world.addChildNode(root)
            workerNodes.append((root, body, anchor, animated))
        }
    }

    private func animateWorkerDig(_ w: (root: SCNNode, body: SCNNode, anchor: (Int, Int), animated: Bool)) {
        guard !w.animated else { return }
        w.body.removeAction(forKey: "dig")
        let down = SCNAction.rotateTo(x: 0.42, y: 0, z: 0, duration: 0.14)
        down.timingMode = .easeIn
        let up = SCNAction.rotateTo(x: -0.12, y: 0, z: 0, duration: 0.22)
        up.timingMode = .easeOut
        let rest = SCNAction.rotateTo(x: 0, y: 0, z: 0, duration: 0.2)
        w.body.runAction(.sequence([down, up, rest]), forKey: "dig")
    }

    // MARK: Efectos (terrones físicos, polvo, chispas, destellos)

    private func setupEffects() {
        let colors: [UInt32] = [0x8A5A33, 0xC9A66B, 0x7C828C, 0xFFD23F]
        let images = ["block_tierra_1", "block_tosca_1", "block_piedra_1", "block_tesoro_1"]
        for (i, c) in colors.enumerated() {
            let g = SCNBox(width: 0.38, height: 0.38, length: 0.38, chamferRadius: 0.07)
            g.chamferSegmentCount = 1
            let m = SCNMaterial()
            m.lightingModel = .lambert
            m.diffuse.contents = Art.image(images[i]) ?? UIColor(hex: c)
            g.materials = [m]
            clodGeos.append(g)
        }
        for _ in 0..<70 {
            let n = SCNNode(geometry: clodGeos[0])
            n.castsShadow = false
            let body = SCNPhysicsBody(type: .dynamic, shape: SCNPhysicsShape(geometry: SCNBox(width: 0.38, height: 0.38, length: 0.38, chamferRadius: 0), options: nil))
            body.mass = 0.3
            body.restitution = 0.25
            body.friction = 0.8
            body.rollingFriction = 0.3
            body.damping = 0.05
            body.angularDamping = 0.3
            body.categoryBitMask = 2
            body.collisionBitMask = 1
            body.contactTestBitMask = 0
            n.physicsBody = body
            clodPool.append(n)
        }
        let soft = Art.softCircle(64)
        for c in colors {
            dustSystems.append(makeDust(color: UIColor(hex: c), image: soft))
        }
        sparkSystem = makeSparks(image: Art.softCircle(32, color: UIColor(hex: 0xFFE9A0)))
        goldSystem = makeGold(image: Art.star(64, color: UIColor(hex: 0xFFE27A)))
        for _ in 0..<10 {
            let n = SCNNode()
            fxRoot.addChildNode(n)
            emitters.append(n)
        }
    }

    private func fade(_ values: [NSNumber], _ times: [NSNumber]) -> SCNParticlePropertyController {
        let a = CAKeyframeAnimation()
        a.values = values
        a.keyTimes = times
        return SCNParticlePropertyController(animation: a)
    }

    private func makeDust(color: UIColor, image: UIImage) -> SCNParticleSystem {
        let p = SCNParticleSystem()
        p.loops = false
        p.birthRate = 320
        p.emissionDuration = 0.06
        p.particleLifeSpan = 0.75
        p.particleLifeSpanVariation = 0.3
        p.particleImage = image
        p.particleSize = 0.38
        p.particleSizeVariation = 0.2
        p.particleColor = color.withAlphaComponent(0.75)
        p.particleColorVariation = SCNVector4(0, 0, 0.12, 0)
        p.particleVelocity = 3.2
        p.particleVelocityVariation = 2.2
        p.spreadingAngle = 75
        p.emittingDirection = SCNVector3(0, 1, 0)
        p.acceleration = SCNVector3(0, -3, 0)
        p.dampingFactor = 2.5
        p.blendMode = .alpha
        p.sortingMode = .none
        p.isLightingEnabled = false
        p.emitterShape = SCNSphere(radius: 0.45)
        p.propertyControllers = [.opacity: fade([0.9, 0.6, 0], [0, 0.5, 1])]
        return p
    }

    private func makeSparks(image: UIImage) -> SCNParticleSystem {
        let p = SCNParticleSystem()
        p.loops = false
        p.birthRate = 300
        p.emissionDuration = 0.04
        p.particleLifeSpan = 0.35
        p.particleLifeSpanVariation = 0.15
        p.particleImage = image
        p.particleSize = 0.12
        p.particleColor = UIColor(hex: 0xFFC94A)
        p.particleVelocity = 9
        p.particleVelocityVariation = 4
        p.spreadingAngle = 80
        p.emittingDirection = SCNVector3(0, 1, 0)
        p.acceleration = SCNVector3(0, -18, 0)
        p.blendMode = .additive
        p.sortingMode = .none
        p.isLightingEnabled = false
        p.stretchFactor = 0.05
        return p
    }

    private func makeGold(image: UIImage) -> SCNParticleSystem {
        let p = SCNParticleSystem()
        p.loops = false
        p.birthRate = 300
        p.emissionDuration = 0.1
        p.particleLifeSpan = 0.9
        p.particleLifeSpanVariation = 0.3
        p.particleImage = image
        p.particleSize = 0.7
        p.particleSizeVariation = 0.3
        p.particleColor = UIColor(hex: 0xFFE27A)
        p.particleVelocity = 6
        p.particleVelocityVariation = 3
        p.spreadingAngle = 180
        p.acceleration = SCNVector3(0, -4, 0)
        p.particleAngularVelocity = 200
        p.blendMode = .additive
        p.sortingMode = .none
        p.isLightingEnabled = false
        p.propertyControllers = [.opacity: fade([1, 1, 0], [0, 0.6, 1])]
        return p
    }

    private func burst(_ system: SCNParticleSystem?, at p: SIMD3<Float>) {
        guard let system = system, let copy = system.copy() as? SCNParticleSystem else { return }
        let n = emitters[emitterIndex]
        emitterIndex = (emitterIndex + 1) % emitters.count
        n.removeAllParticleSystems()
        n.simdPosition = p
        n.addParticleSystem(copy)
    }

    private func spawnClod(at p: SIMD3<Float>, kind: CellKind, velocity v: SIMD3<Float>) {
        guard let n = clodPool.popLast() else { return }
        n.geometry = clodGeos[kind.rawValue]
        n.removeAllActions()
        n.opacity = 1
        let s = Float.random(in: 0.7...1.3)
        n.scale = SCNVector3(s, s, s)
        n.simdPosition = p
        n.simdEulerAngles = SIMD3(Float.random(in: 0...3), Float.random(in: 0...3), 0)
        fxRoot.addChildNode(n)
        n.physicsBody?.resetTransform()
        n.physicsBody?.velocity = SCNVector3(v)
        n.physicsBody?.angularVelocity = SCNVector4(Float.random(in: -1...1), 1, Float.random(in: -1...1),
                                                    Float.random(in: 4...12))
        n.runAction(.sequence([.wait(duration: 1.0), .fadeOut(duration: 0.3)]))
        liveClods.append((n, now + 1.35))
    }

    private func updateEffects() {
        if !liveClods.isEmpty {
            var keep: [(node: SCNNode, death: CFTimeInterval)] = []
            keep.reserveCapacity(liveClods.count)
            for c in liveClods {
                if now >= c.death || c.node.presentation.simdWorldPosition.y < -60 {
                    c.node.removeAllActions()
                    c.node.removeFromParentNode()
                    c.node.physicsBody?.velocity = SCNVector3Zero
                    clodPool.append(c.node)
                } else {
                    keep.append(c)
                }
            }
            liveClods = keep
        }
        if !liveProps.isEmpty {
            liveProps.removeAll { p in
                if now >= p.death {
                    p.node.removeFromParentNode()
                    return true
                }
                return false
            }
        }
    }

    private func popTreasure(at p: SIMD3<Float>) {
        let name = Bool.random() ? "gold_nugget" : "relic_coin"
        let n = ModelLibrary.instance(name, fit: .maxDim(1.3))
        n.simdPosition = p
        n.scale = SCNVector3(0.01, 0.01, 0.01)
        world.addChildNode(n)
        let rise = SCNAction.moveBy(x: 0, y: 3.2, z: 0, duration: 0.7)
        rise.timingMode = .easeOut
        n.runAction(.sequence([
            .group([.scale(to: 1.3, duration: 0.2), rise, .rotateBy(x: 0, y: .pi * 4, z: 0, duration: 1.1)]),
            .group([.scale(to: 0.01, duration: 0.3), .fadeOut(duration: 0.3)]),
        ]))
        liveProps.append((n, now + 1.5))
        burst(goldSystem, at: p + SIMD3(0, 0.6, 0))
    }

    private func shake(_ amount: Float) {
        shakeAmount = max(shakeAmount, amount)
    }

    // MARK: Pantalla <-> mundo

    private func screen(_ p: SIMD3<Float>) -> CGPoint {
        let s = view.projectPoint(SCNVector3(p))
        return CGPoint(x: CGFloat(s.x), y: CGFloat(s.y))
    }

    private func ray(at point: CGPoint) -> (SIMD3<Float>, SIMD3<Float>) {
        let a = view.unprojectPoint(SCNVector3(Float(point.x), Float(point.y), 0))
        let b = view.unprojectPoint(SCNVector3(Float(point.x), Float(point.y), 1))
        let o = SIMD3<Float>(Float(a.x), Float(a.y), Float(a.z))
        let e = SIMD3<Float>(Float(b.x), Float(b.y), Float(b.z))
        return (o, e - o)
    }

    // MARK: HUD

    func setHUD(topEdge: CGFloat, bottomEdge: CGFloat, coin: CGPoint) {
        if abs(topEdge - hudTop) > 1 || abs(bottomEdge - hudBottom) > 1 { fitDirty = true }
        hudTop = topEdge
        hudBottom = bottomEdge
        coinTarget = coin
    }

    // MARK: Toques

    func touchBegan(_ p: CGPoint) {
        demoTouch = false
        everTouched = true
        overlay.hideHint()
        let hits = view.hitTest(p, options: [.rootNode: truckRig, .boundingBoxOnly: true, .ignoreHiddenNodes: true])
        if !hits.isEmpty {
            sellLoad()
            return
        }
        touchPoint = p
        lastDig = 0
    }

    func touchMoved(_ p: CGPoint) {
        guard touchPoint != nil else { return }
        touchPoint = p
    }

    func touchEnded() {
        touchPoint = nil
    }

    @objc private func twoFingerPan(_ g: UIPanGestureRecognizer) {
        switch g.state {
        case .began:
            touchPoint = nil
            panStartYaw = userYaw
        case .changed:
            let dx = Float(g.translation(in: view).x)
            userYaw = max(-0.75, min(0.75, panStartYaw - dx / 260))
            fitDirty = true
        default:
            break
        }
    }

    // MARK: Bucle principal

    @objc private func tick(_ l: CADisplayLink) {
        let t = l.timestamp
        let dt = Float(lastTick == 0 ? 1.0 / 60 : min(0.1, t - lastTick))
        lastTick = t
        now = t
        if startTime == 0 { startTime = t }

        if builtGeneration != game.gridGeneration { rebuildLot() }
        let size = view.bounds.size
        if size != lastViewSize, size.width > 10 {
            lastViewSize = size
            overlay.size = size
            fitDirty = true
        }
        refreshTool()
        refreshWorkers()

        // Toque simulado para las capturas del modo demo
        if demoTouch, t - startTime > 1.2, size.width > 10 {
            let k = t - startTime
            let px = size.width * CGFloat(0.5 + 0.18 * sin(k * 1.7))
            let py = hudTop + (hudBottom - hudTop) * CGFloat(0.42 + 0.05 * cos(k * 2.3))
            touchPoint = CGPoint(x: px, y: py)
        }

        if let p = touchPoint, t - lastDig >= game.digInterval {
            lastDig = t
            digAt(screen: p)
        }
        if touchPoint == nil {
            cursorRing.opacity = max(0, cursorRing.opacity - CGFloat(dt * 5))
            toolRig.opacity = max(0, toolRig.opacity - CGFloat(dt * 5))
        }
        if game.workers > 0, t - lastWorker >= game.workerInterval {
            lastWorker = t
            workersDig()
        }

        terrain?.flush(now: t, withPhysics: true)
        updateTruck(dt: dt)
        placeMachine(dt: dt)
        updateEffects()
        updateCamera(dt: dt)

        // Fin del combo
        if comboLevel > 0 && t - lastBreak > 1.0 {
            comboLevel = 0
            comboBlocks = 0
            overlay.hideCombo()
        }
        // Ayuda inicial
        if !everTouched && game.progress < 0.02 && t - startTime > 1.5 && game.offlineEarnings == 0
            && game.demoMode != "partida" && !game.showObraComplete {
            // Abajo del lote, sobre el borde de adelante (sin tapar la tierra)
            let front = screen(SIMD3(Float(W) * 0.5, 0, Float(D) - 1.5))
            overlay.showHint(at: CGPoint(x: size.width / 2, y: front.y))
        }
    }

    // MARK: Cámara

    private var progressFactor: Float { Float(min(1, game.progress / GameState.goal)) }

    private func elevation(for p: Float) -> Float { 0.86 + 0.2 * p }

    private func fitPoints() -> [SIMD3<Float>] {
        let Wf = Float(W), Df = Float(D)
        var pts: [SIMD3<Float>] = [
            SIMD3(0, 0, 0), SIMD3(Wf, 0, 0), SIMD3(0, 0, Df), SIMD3(Wf, 0, Df),
            SIMD3(Wf / 2, 0, -3.5),
            truckPark + SIMD3(-3.8, 0, 1.6), truckPark + SIMD3(3.8, 0, 1.6),
            truckPark + SIMD3(0, 3.2, 0),
        ]
        if machineRig != nil { pts.append(SIMD3(Wf / 2, 4.5, -3.5)) }
        return pts
    }

    private func computeFit() {
        let size = view.bounds.size
        guard size.width > 10, size.height > 10 else { return }
        fitDirty = false
        fittedProgress = game.progress
        let aspect = Float(size.width / size.height)
        let tanH = tan(fovDeg * .pi / 360)
        let tanV = tanH / aspect
        let p = progressFactor
        let yaw = baseYaw + userYaw
        let elev = elevation(for: p)
        let dir = SIMD3<Float>(sin(yaw) * cos(elev), sin(elev), cos(yaw) * cos(elev))
        let pts = fitPoints()
        let pad: CGFloat = 8
        let yTop = Float(1 - 2 * (hudTop + pad) / size.height)
        let yBot = Float(1 - 2 * (hudBottom - pad) / size.height)
        let xLim: Float = 0.99
        var target = SIMD3<Float>(Float(W) / 2, -Float(H) * 0.25 * p, Float(D) / 2 + 2)
        var dist: Float = 60

        func extents(_ d: Float, _ tgt: SIMD3<Float>) -> (Float, Float, Float, Float) {
            let cam = tgt + dir * d
            let f = -dir
            let r = simd_normalize(simd_cross(f, SIMD3(0, 1, 0)))
            let u = simd_cross(r, f)
            var x0 = Float.greatestFiniteMagnitude, x1 = -Float.greatestFiniteMagnitude
            var y0 = Float.greatestFiniteMagnitude, y1 = -Float.greatestFiniteMagnitude
            for q in pts {
                let v = q - cam
                let z = max(0.1, simd_dot(v, f))
                let x = simd_dot(v, r) / (z * tanH)
                let y = simd_dot(v, u) / (z * tanV)
                x0 = min(x0, x); x1 = max(x1, x)
                y0 = min(y0, y); y1 = max(y1, y)
            }
            return (x0, x1, y0, y1)
        }

        for _ in 0..<5 {
            var lo: Float = 8, hi: Float = 400
            for _ in 0..<26 {
                let mid = (lo + hi) / 2
                let (x0, x1, y0, y1) = extents(mid, target)
                if x1 - x0 <= 2 * xLim && y1 - y0 <= (yTop - yBot) { hi = mid } else { lo = mid }
            }
            dist = hi
            let (x0, x1, y0, y1) = extents(dist, target)
            let f = -dir
            let r = simd_normalize(simd_cross(f, SIMD3(0, 1, 0)))
            let u = simd_cross(r, f)
            let cx = (x0 + x1) / 2
            let cy = (y0 + y1) / 2 - (yTop + yBot) / 2
            target += r * (cx * dist * tanH) + u * (cy * dist * tanV)
        }
        goalTarget = target
        goalDist = dist
        goalElev = elev
        if !cameraSnapped {
            cameraSnapped = true
            curTarget = goalTarget
            curDist = goalDist
            curElev = goalElev
            curYaw = yaw
        }
    }

    private func updateCamera(dt: Float) {
        if fitDirty || abs(game.progress - fittedProgress) > 0.01 { computeFit() }
        let k = min(1, dt * 3.5)
        curTarget += (goalTarget - curTarget) * k
        curDist += (goalDist - curDist) * k
        curElev += (goalElev - curElev) * k
        curYaw += (baseYaw + userYaw - curYaw) * min(1, dt * 8)
        let dir = SIMD3<Float>(sin(curYaw) * cos(curElev), sin(curElev), cos(curYaw) * cos(curElev))
        var pos = curTarget + dir * curDist
        if shakeAmount > 0.001 {
            pos += SIMD3(Float.random(in: -1...1), Float.random(in: -1...1), Float.random(in: -1...1)) * shakeAmount
            shakeAmount *= exp(-dt * 14)
        }
        cameraNode.simdPosition = pos
        cameraNode.simdLook(at: curTarget + (pos - curTarget - dir * curDist))
    }

    // MARK: Excavar

    private func isExposed(_ x: Int, _ y: Int, _ z: Int) -> Bool {
        if y == 0 { return true }
        let hp = game.voxHP
        let W = self.W, D = self.D, H = self.H
        @inline(__always) func air(_ x: Int, _ y: Int, _ z: Int) -> Bool {
            if y < 0 { return true }
            if y >= H || x < 0 || z < 0 || x >= W || z >= D { return false }
            return hp[(y * D + z) * W + x] == 0
        }
        return air(x, y - 1, z) || air(x, y + 1, z) || air(x - 1, y, z) || air(x + 1, y, z)
            || air(x, y, z - 1) || air(x, y, z + 1)
    }

    private func digAt(screen p: CGPoint) {
        guard let terrain = terrain else { return }
        let (o, d) = ray(at: p)
        guard let hit = terrain.raycast(origin: o, direction: d) else {
            cursorRing.opacity = max(0, cursorRing.opacity - 0.2)
            return
        }
        lastHit = hit
        // Indicador y herramienta
        cursorRing.simdPosition = hit.point + hit.normal * 0.06
        let up = SIMD3<Float>(0, 1, 0)
        let n = hit.normal
        if abs(simd_dot(n, up)) > 0.99 {
            cursorRing.simdOrientation = simd_quatf(angle: 0, axis: up)
        } else {
            cursorRing.simdOrientation = simd_quatf(from: up, to: n)
        }
        cursorRing.opacity = 1
        if machineRig == nil {
            toolRig.simdPosition = hit.point
            toolRig.simdEulerAngles = SIMD3(0, curYaw, 0)
            toolRig.opacity = 1
            animateHandTool()
        } else {
            animateMachineDig(at: hit.point)
        }
        guard hit.y >= 0 else { return }   // tocó el fondo del pozo
        if game.isFull {
            showFullHint()
            return
        }

        let tool = game.tool
        let r = tool.radius + 0.2
        let c = hit.point - hit.normal * 0.4
        let W = self.W, H = self.H, D = self.D
        let y0 = max(0, Int(floor(-(c.y + r)))), y1 = min(H - 1, Int(floor(-(c.y - r))))
        let x0 = max(0, Int(floor(c.x - r))), x1 = min(W - 1, Int(floor(c.x + r)))
        let z0 = max(0, Int(floor(c.z - r))), z1 = min(D - 1, Int(floor(c.z + r)))
        guard y0 <= y1, x0 <= x1, z0 <= z1 else { return }
        var targets: [(Int, Int, Int, Float)] = []
        for y in y0...y1 {
            for z in z0...z1 {
                for x in x0...x1 {
                    let i = game.voxIndex(x, y, z)
                    guard game.voxHP[i] > 0 else { continue }
                    let ctr = SIMD3<Float>(Float(x) + 0.5, -Float(y) - 0.5, Float(z) + 0.5)
                    let dd = simd_length_squared(ctr - c)
                    guard dd <= r * r, isExposed(x, y, z) else { continue }
                    targets.append((x, y, z, dd))
                }
            }
        }
        targets.sort { $0.3 < $1.3 }

        var broke = 0
        var brokenKinds = [Int](repeating: 0, count: 4)
        var hitHard = false, hitStone = false
        var treasure: SIMD3<Float>?
        var clods = 0
        for (x, y, z, _) in targets {
            if game.isFull { break }
            let i = game.voxIndex(x, y, z)
            let kind = CellKind(rawValue: Int(game.voxKind[i])) ?? .tierra
            let hp = Int(game.voxHP[i]) - tool.power
            let ctr = SIMD3<Float>(Float(x) + 0.5, -Float(y) - 0.5, Float(z) + 0.5)
            if hp <= 0 {
                game.voxHP[i] = 0
                game.remainingBlocks -= 1
                game.addLoad(value: kind.value(depth: Double(y) / Double(max(H - 1, 1))))
                broke += 1
                brokenKinds[kind.rawValue] += 1
                if kind == .tesoro { treasure = ctr }
                if clods < 3 {
                    clods += 1
                    let out = hit.normal * 3 + SIMD3(Float.random(in: -2.5...2.5), Float.random(in: 4...7.5),
                                                     Float.random(in: -2.5...2.5))
                    spawnClod(at: ctr + hit.normal * 0.3, kind: kind, velocity: out)
                }
            } else {
                game.voxHP[i] = UInt8(hp)
                hitHard = true
                if kind == .piedra { hitStone = true }
            }
            terrain.markDirty(x: x, y: y, z: z)
        }

        let fxPoint = hit.point + hit.normal * 0.2
        if broke > 0 {
            Haptics.tap()
            let main = brokenKinds.enumerated().max { $0.element < $1.element }?.offset ?? 0
            burst(dustSystems[main], at: fxPoint)
            if brokenKinds[CellKind.piedra.rawValue] > 0 {
                shake(0.12)
                burst(sparkSystem, at: fxPoint)
            }
            registerCombo(broke, at: hit.point)
            game.updateProgress()
        } else if hitHard {
            Haptics.hit(hitStone ? 0.8 : 0.5)
            if hitStone {
                burst(sparkSystem, at: fxPoint)
                shake(0.08)
            } else {
                burst(dustSystems[CellKind.tosca.rawValue], at: fxPoint)
            }
        }
        if let tr = treasure {
            Haptics.success()
            popTreasure(at: tr)
            shake(0.3)
            overlay.floatText("¡TESORO!", at: screen(tr + SIMD3(0, 2, 0)), color: Palette.gold, size: 28, rise: 60)
        }
        if game.isFull { showFullHint() }
    }

    private func registerCombo(_ broke: Int, at p: SIMD3<Float>) {
        if now - lastBreak > 1.0 { comboBlocks = 0 }
        lastBreak = now
        comboBlocks += broke
        let level = min(9, 1 + comboBlocks / 30)
        guard level > comboLevel else { return }
        comboLevel = level
        guard level >= 2 else { return }
        overlay.showCombo(level: level, at: CGPoint(x: view.bounds.width / 2, y: hudTop + 34))
        Haptics.hit(0.4)
    }

    private func showFullHint() {
        guard now - lastFullHint > 1.6 else { return }
        lastFullHint = now
        Haptics.hit(0.3)
        let msg = game.truckAway ? "¡Carretilla llena! Esperá el camión" : "¡Carretilla llena! Tocá VENDER"
        overlay.floatText(msg, at: CGPoint(x: view.bounds.width / 2, y: hudBottom - 40), color: Palette.cream,
                          size: 21, rise: 30)
    }

    private func workersDig() {
        guard game.remainingBlocks > 0, !workerNodes.isEmpty, let terrain = terrain else { return }
        let hits = min(game.workers * 3, 45)
        var raw = 0.0
        var lastPos: SIMD3<Float>?
        var tossed = 0
        let W = self.W, H = self.H, D = self.D
        func topSolid(_ x: Int, _ z: Int) -> Int? {
            for y in 0..<H where game.voxHP[game.voxIndex(x, y, z)] > 0 { return y }
            return nil
        }
        for h in 0..<hits {
            let w = workerNodes[h % workerNodes.count]
            if h < workerNodes.count { animateWorkerDig(w) }
            var found: (Int, Int, Int)?
            for attempt in 0..<10 {
                let spread = attempt < 6 ? 3 : 9
                let x = max(0, min(W - 1, w.anchor.0 + Int.random(in: -spread...spread)))
                let z = max(0, min(D - 1, w.anchor.1 + Int.random(in: -spread...spread)))
                if let y = topSolid(x, z) { found = (x, y, z); break }
            }
            if found == nil {
                for _ in 0..<20 {
                    let x = Int.random(in: 0..<W), z = Int.random(in: 0..<D)
                    if let y = topSolid(x, z) { found = (x, y, z); break }
                }
            }
            guard let f = found else { continue }
            let (x, y, z) = f
            let i = game.voxIndex(x, y, z)
            let kind = CellKind(rawValue: Int(game.voxKind[i])) ?? .tierra
            let ctr = SIMD3<Float>(Float(x) + 0.5, -Float(y) - 0.5, Float(z) + 0.5)
            if game.voxHP[i] <= 1 {
                game.voxHP[i] = 0
                game.remainingBlocks -= 1
                raw += kind.value(depth: Double(y) / Double(max(H - 1, 1)))
                if tossed < 4 {
                    tossed += 1
                    var toward = w.root.simdPosition - ctr
                    toward.y = 0
                    let dir = simd_length(toward) > 0.1 ? simd_normalize(toward) : SIMD3(0, 0, 1)
                    spawnClod(at: ctr + SIMD3(0, 0.6, 0), kind: kind,
                              velocity: dir * Float.random(in: 2...3.5) + SIMD3(0, Float.random(in: 6...8.5), 0))
                }
            } else {
                game.voxHP[i] -= 1
            }
            terrain.markDirty(x: x, y: y, z: z)
            lastPos = ctr
        }
        if raw > 0 {
            let amount = game.earnFromWorkers(raw: raw)
            if let p = lastPos {
                overlay.floatText("+" + Fmt.money(amount), at: screen(p + SIMD3(0, 2.2, 0)), color: Palette.cream,
                                  size: 16, rise: 34)
            }
            game.updateProgress()
        }
    }

    // MARK: Vender

    func sellLoad() {
        let truckScreen = screen(truckRig.simdPosition + SIMD3(0, 4.2, 0))
        if game.truckAway || truckPhase != 0 {
            overlay.floatText("¡El camión está en viaje!", at: CGPoint(x: view.bounds.width / 2, y: hudBottom - 40),
                              color: Palette.cream, size: 20, rise: 30)
            Haptics.error()
            return
        }
        guard game.load > 0 else {
            overlay.floatText("Carretilla vacía", at: truckScreen, color: Palette.cream, size: 19)
            Haptics.error()
            truckRig.runAction(.sequence([.moveBy(x: -0.15, y: 0, z: 0, duration: 0.05),
                                          .moveBy(x: 0.3, y: 0, z: 0, duration: 0.07),
                                          .moveBy(x: -0.15, y: 0, z: 0, duration: 0.05)]))
            return
        }
        let fill = Float(min(1, Double(game.load) / Double(max(game.capacity, 1))))
        let amount = game.sell()
        Haptics.success()
        tripFill = max(fill, 0.15)
        game.truckAway = true
        truckPhase = 1
        truckPhaseTime = now
        truckRig.runAction(.sequence([.moveBy(x: 0, y: 0.15, z: 0, duration: 0.06),
                                      .moveBy(x: 0, y: -0.15, z: 0, duration: 0.08)]))
        burst(dustSystems[0], at: truckRig.simdPosition + SIMD3(-3.5, 0.4, 0))
        overlay.floatText("+" + Fmt.money(amount), at: truckScreen, color: Palette.gold, size: 34, rise: 60)
        overlay.flyCoins(from: truckScreen, to: coinTarget, count: min(12, 5 + game.capacity / 300)) { [weak self] in
            self?.game.coinPulse += 1
        }
    }
}

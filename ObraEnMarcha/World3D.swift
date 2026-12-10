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
    private var terrain: HeightTerrain?
    private let terrainMaterial = HeightTerrain.makeMaterial()
    private var treasureNodes: [Int: SCNNode] = [:]
    private var envNode: SCNNode?
    private var groundPhysics = SCNNode()
    private var builtGeneration = -1
    private var link: CADisplayLink?

    private var W: Int { game.lotW }
    private var H: Int { game.lotH }
    private var D: Int { game.lotD }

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
    private var toolBit: SCNNode?
    private var toolBitRest = SCNVector3Zero
    private var shownTool = -1
    private var toolID: ToolID = .hand
    private var machineRig: SCNNode?
    private var machineBody: SCNNode?
    private var machineArm: SCNNode?
    private var machineArmRest = simd_quatf(angle: 0, axis: SIMD3(1, 0, 0))
    private var machineStick: SCNNode?
    private var machineStickRest = simd_quatf(angle: 0, axis: SIMD3(1, 0, 0))
    private var machineBoom: SCNNode?
    private var machineBoomRest = simd_quatf(angle: 0, axis: SIMD3(1, 0, 0))
    private var machineWheel: SCNNode?
    private var machineWheelRest = simd_quatf(angle: 0, axis: SIMD3(1, 0, 0))
    private var machineWheels: [SCNNode] = []
    private var wheelAngle: Float = 0
    private var boomAngle: Float = 0
    private var skidArm: Float = 0.3
    private var armAxis = SIMD3<Float>(1, 0, 0)
    private var armSign: Float = 1
    private var armStart: CFTimeInterval = -10
    private var armDur: Double = 0.2
    private var armAmp: Float = 0.4
    private var machineS: Float = 0
    private var machineGoalS: Float = 0
    private var machineLook = SIMD3<Float>(0, 0, 0)
    private var machineReach: Float = 5
    private var machineOff: Float = 3.4
    private var machineEnter: Float = 0
    private var machineScale: Float = 1
    // Minicargadora (anda por adentro del lote)
    private var skidPos = SIMD3<Float>(0, 0, 0)
    private var skidYaw: Float = .pi
    private var skidTarget: SIMD3<Float>?
    private var skidTravel: Float = 0
    // Martillo, retro/excavadora y rotopala
    private var drillPoint: SIMD3<Float>?
    private var lastBuzz: CFTimeInterval = 0
    private var pendingBite: (point: SIMD3<Float>, normal: SIMD3<Float>, time: CFTimeInterval)?
    private var wheelPoint: SIMD3<Float>?
    // Dinamita
    private var chargeNodes: [SCNNode] = []
    private var chargeRingMaterial: SCNMaterial?
    private var smokeMaterial: SCNMaterial?
    private var demoFrozen = false
    private var detonator: SCNNode?
    private var detonatorPlunger: SCNNode?
    private var detonating = false
    private let blastLight = SCNNode()
    private var sparkImage: UIImage?
    private var fireMaterial: SCNMaterial?

    // Camión
    private let truckRig = SCNNode()
    private var truckWheels: [(node: SCNNode, axis: SIMD3<Float>)] = []
    private var wheelRadius: Float = 0.6
    private let mound = SCNNode()
    private var dumpLoad: SCNNode?
    private var truckBed: SCNNode?
    private var dumpFill: Float = 0
    private var dumpDusted = false
    private var moundBase = SIMD3<Float>(0, 0, 0)
    private var moundSize = SIMD3<Float>(1, 1, 1)
    private var truckPark = SIMD3<Float>(0, 0, 0)
    private var truckX: Float = 0
    private var truckPhase = 0          // 0 estacionado, 1 se va, 2 afuera, 3 vuelve
    private var truckPhaseTime: CFTimeInterval = 0
    private var shownFill: Float = 0
    private var tripFill: Float?

    // Obreros
    private struct WorkerRig {
        let root: SCNNode
        let body: SCNNode
        let anchor: SIMD2<Float>
        let inward: SIMD2<Float>
        let animated: Bool
        let model: SCNNode
    }
    private var workerNodes: [WorkerRig] = []
    private var shownWorkers = -1

    // Efectos
    private let fxRoot = SCNNode()
    private var clodPool: [SCNNode] = []
    private var liveClods: [(node: SCNNode, death: CFTimeInterval)] = []
    private var rockGeos: [[SCNGeometry]] = []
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
    private var comboVolume = 0.0
    private var lastHardHint: CFTimeInterval = 0
    private var comboLevel = 0
    private var lastBreak: CFTimeInterval = 0
    private var lastHit: TerrainHit?
    private var lastProgressSave: CFTimeInterval = 0
    private var queuedTap: CGPoint?
    private var demoStep = 0
    private var demoNext: CFTimeInterval = 0
    private lazy var cheerClip: [String: SCNAnimation] = Self.loadClip("worker_cheer")

    init(game: GameState) {
        self.game = game
        view = GameSCNView(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        overlay = OverlayScene(size: CGSize(width: 393, height: 852))
        super.init()
        if game.lotDepth.isEmpty { game.generateLot() }
        setupView()
        setupScene()
        rebuildLot()
        demoTouch = ["partida", "herramientas", "rotopala"].contains(game.demoMode ?? "")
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
        // Postproceso: HDR con bloom suave, oclusión ambiental, más color y viñeta leve
        cam.wantsHDR = true
        cam.wantsExposureAdaptation = false
        cam.exposureOffset = 0
        cam.bloomIntensity = 0.3
        cam.bloomThreshold = 0.95
        cam.bloomBlurRadius = 10
        cam.screenSpaceAmbientOcclusionIntensity = 0.85
        cam.screenSpaceAmbientOcclusionRadius = 1.2
        cam.screenSpaceAmbientOcclusionBias = 0.05
        cam.saturation = 1.25
        cam.contrast = 0.18
        cam.vignettingIntensity = 0.25
        cam.vignettingPower = 0.8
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
        amb.light?.intensity = 340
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
        let bl = SCNLight()
        bl.type = .omni
        bl.intensity = 0
        bl.color = UIColor(hex: 0xFFB060)
        bl.attenuationStartDistance = 3
        bl.attenuationEndDistance = 34
        blastLight.light = bl
        world.addChildNode(blastLight)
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
        let t = HeightTerrain(game: game, material: terrainMaterial)
        terrain = t
        world.addChildNode(t.root)
        t.flush(now: 0, withPhysics: true)
        buildTreasures()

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

    // MARK: Tesoros enterrados

    private func buildTreasures() {
        treasureNodes.values.forEach { $0.removeFromParentNode() }
        treasureNodes = [:]
        for (k, t) in game.treasures.enumerated() where !game.foundTreasures.contains(k) {
            let size: Float = t.kind == 2 ? 3.4 : (t.kind == 1 ? 0.9 : 0.8)
            let n = ModelLibrary.instance(t.model, fit: .maxDim(size))
            let wrap = SCNNode()
            wrap.addChildNode(n)
            let hgt = ModelLibrary.bounds(of: n).map { $0.max.y - $0.min.y } ?? 0.5
            wrap.simdPosition = SIMD3(t.x, -t.depth - hgt * 0.2, t.z)
            wrap.simdEulerAngles = SIMD3(t.kind == 1 ? 1.0 : 0.15, t.yaw, t.kind == 1 ? 0.3 : 0)
            world.addChildNode(wrap)
            treasureNodes[k] = wrap
        }
    }

    /// Revisa si el terreno ya bajó hasta algún tesoro cercano.
    private func checkTreasures(near p: SIMD3<Float>, radius: Float) {
        for (k, t) in game.treasures.enumerated() where !game.foundTreasures.contains(k) {
            let dx = t.x - p.x, dz = t.z - p.z
            guard dx * dx + dz * dz < (radius + 2.5) * (radius + 2.5) else { continue }
            guard game.depthAt(x: t.x, z: t.z) >= t.depth - 0.1 else { continue }
            game.foundTreasures.insert(k)
            let amount = game.earnTreasure(t.value)
            let pos = SIMD3<Float>(t.x, -t.depth, t.z)
            popTreasure(k, at: pos, big: t.kind == 2)
            Haptics.success()
            shake(t.kind == 2 ? 0.45 : 0.3)
            cheerWorkers()
            let title = t.kind == 2 ? "¡FÓSIL DE GLIPTODONTE!" : (t.kind == 1 ? "¡MONEDA ANTIGUA!" : "¡PEPITA DE ORO!")
            let sp = screen(pos + SIMD3(0, 2.5, 0))
            overlay.floatText(title, at: sp, color: Palette.gold, size: t.kind == 2 ? 24 : 22, rise: 70)
            overlay.floatText("+" + Fmt.money(amount), at: CGPoint(x: sp.x, y: sp.y + 34), color: .white, size: 26, rise: 60)
            overlay.flyCoins(from: sp, to: coinTarget, count: t.kind == 2 ? 12 : 6) { [weak self] in
                self?.game.coinPulse += 1
            }
        }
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
        let grass = TerrainTextures.grassImage()
        plane(-far, Wf + far, -far, 0, y: 0, image: grass, tile: 8, physics: true)
        plane(-far, Wf + far, Df, Df + far, y: 0, image: grass, tile: 8, physics: true)
        plane(-far, 0, 0, Df, y: 0, image: grass, tile: 8, physics: true)
        plane(Wf, Wf + far, 0, Df, y: 0, image: grass, tile: 8, physics: true)
        // Tierra apisonada del obrador alrededor del pozo
        let dirt = TerrainTextures.packedDirtImage()
        plane(-apron, Wf + apron, -apron, 0, y: 0.012, image: dirt, tile: 4, physics: false)
        plane(-apron, 0, 0, Df + 0.8, y: 0.012, image: dirt, tile: 4, physics: false)
        plane(Wf, Wf + apron, 0, Df + 0.8, y: 0.012, image: dirt, tile: 4, physics: false)
        plane(0, Wf, Df, Df + 0.8, y: 0.012, image: dirt, tile: 4, physics: false)

        // Borde del lote: tablones de madera bajos que marcan dónde se cava
        let wood = Mat.color(0xC99A5B), wood2 = Mat.color(0xB0834A)
        let t: CGFloat = 0.3
        env.addChildNode(Prim.box(CGFloat(Wf) + 2 * t, 0.22, t, wood, chamfer: 0.06, at: SCNVector3(Wf / 2, 0.11, -Float(t) / 2)))
        env.addChildNode(Prim.box(CGFloat(Wf) + 2 * t, 0.22, t, wood, chamfer: 0.06, at: SCNVector3(Wf / 2, 0.11, Df + Float(t) / 2)))
        env.addChildNode(Prim.box(t, 0.22, CGFloat(Df), wood2, chamfer: 0.06, at: SCNVector3(-Float(t) / 2, 0.11, Df / 2)))
        env.addChildNode(Prim.box(t, 0.22, CGFloat(Df), wood2, chamfer: 0.06, at: SCNVector3(Wf + Float(t) / 2, 0.11, Df / 2)))

        // Vereda y calle adelante del lote
        let roadZ = Df + 6.2
        let curb = Mat.color(0xBFB8A8), walk = Mat.color(0xDCD4C2)
        env.addChildNode(Prim.box(CGFloat(Wf + 2 * far), 0.16, 2.0, walk, chamfer: 0.02, at: SCNVector3(Wf / 2, 0.06, Df + 1.9)))
        env.addChildNode(Prim.box(CGFloat(Wf + 2 * far), 0.24, 0.3, curb, chamfer: 0.03, at: SCNVector3(Wf / 2, 0.08, Df + 3.0)))
        env.addChildNode(Prim.box(CGFloat(Wf + 2 * far), 0.1, 6.0, Mat.color(0x4E535C), chamfer: 0, at: SCNVector3(Wf / 2, 0.0, roadZ)))
        env.addChildNode(Prim.box(CGFloat(Wf + 2 * far), 0.24, 0.3, curb, chamfer: 0.03, at: SCNVector3(Wf / 2, 0.08, roadZ + 3.1)))
        env.addChildNode(Prim.box(CGFloat(Wf + 2 * far), 0.16, 2.0, walk, chamfer: 0.02, at: SCNVector3(Wf / 2, 0.06, roadZ + 4.3)))
        var x: Float = -far
        let dash = Mat.unlit(UIColor(hex: 0xF4E7B0), key: "dash")
        while x < Wf + far {
            env.addChildNode(Prim.box(2.2, 0.02, 0.22, dash, chamfer: 0, at: SCNVector3(x, 0.06, roadZ)))
            x += 5
        }
        truckPark = SIMD3(Wf * 0.5 + 1, 0.05, roadZ - 1.3)

        // Los USDZ van aparte (sin juntar): así se ven siempre con sus materiales originales
        let props = SCNNode()
        func put(_ name: String, _ fit: ModelLibrary.Fit, _ px: Float, _ pz: Float, yaw: Float = 0) {
            let n = ModelLibrary.instance(name, fit: fit)
            n.simdPosition = SIMD3(px, 0, pz)
            n.eulerAngles.y = yaw
            (ModelLibrary.fromBundle[name] == true ? props : env).addChildNode(n)
        }
        let m = ModelLibrary.meters

        // Alambrado olímpico continuo (atrás y a los costados del obrador)
        let fenceLen: Float = 3.12 * m
        var fx = yardX0 + fenceLen / 2
        while fx < yardX1 {
            put("fence", .scale(m), fx, yardZ0)
            fx += fenceLen
        }
        var fz = yardZ0 + fenceLen / 2
        while fz < Df - 1 {
            put("fence", .scale(m), yardX0, fz, yaw: .pi / 2)
            put("fence", .scale(m), yardX1, fz, yaw: .pi / 2)
            fz += fenceLen
        }

        // Barrio: una fila de casas detrás del alambrado, algunas a los costados y enfrente
        let houseNames = ["house_1", "house_2", "house_3"]
        var k = 0
        var hx: Float = -26
        while hx < Wf + 28 {
            put(houseNames[k % 3], .scale(m), hx, yardZ0 - 7.5, yaw: 0)
            hx += 14
            k += 1
        }
        put("house_2", .scale(m), yardX0 - 10, Df * 0.25, yaw: .pi / 2)
        put("house_3", .scale(m), yardX1 + 10, Df * 0.3, yaw: -.pi / 2)
        put("house_1", .scale(m), yardX0 - 10, Df * 0.85, yaw: .pi / 2)
        put("house_2", .scale(m), yardX1 + 10, Df * 0.9, yaw: -.pi / 2)
        for (i, hx2) in [Wf * 0.5 - 14, Wf * 0.5, Wf * 0.5 + 14].enumerated() {
            put(houseNames[(i + 1) % 3], .scale(m), hx2, roadZ + 13, yaw: .pi)
        }
        // Árboles: pocos y bien puestos
        let trees: [(String, Float, Float)] = [
            ("tree_1", yardX0 - 3.5, yardZ0 - 2), ("tree_1", yardX1 + 3.5, yardZ0 - 3),
            ("tree_3", Wf * 0.5 + 7.5, yardZ0 - 2.5), ("tree_1", yardX0 - 4, Df * 0.5), ("tree_3", yardX1 + 4, Df * 0.6),
            ("tree_1", yardX1 + 3.5, Df + 1.0),
        ]
        for (i, t) in trees.enumerated() {
            put(t.0, .scale(m * (0.9 + 0.08 * Float(i % 3))), t.1, t.2, yaw: Float(i) * 1.7)
        }

        // Obrador: tanque elevado, ladrillos, conos, carretilla y una pila de tierra
        put("water_tank", .scale(m), yardX0 + 2.2, yardZ0 + 2.2)
        put("bricks", .scale(m * 1.3), yardX1 - 2.0, Df - 2.5, yaw: 0.2)
        put("bricks", .scale(m * 1.3), yardX1 - 2.0, Df - 4.3, yaw: -0.15)
        put("bricks", .scale(m * 1.3), yardX1 - 3.5, Df - 3.3, yaw: 0.5)
        for cx in [-0.8, Wf + 0.8, truckPark.x - 6, truckPark.x + 6] {
            put("cone", .scale(m * 1.3), cx, Df + 1.6)
        }
        put("cone", .scale(m * 1.3), -1.2, -1.2)
        put("cone", .scale(m * 1.3), Wf + 1.2, -1.2)
        put("wheelbarrow", .scale(m), -3.6, Df - 1.2, yaw: 0.6)

        // Matas de pasto en 3D (unas hojitas finas), sólo en el pasto
        var trng = SeededRNG(seed: 77)
        let blade1 = Mat.color(0x5FB83C), blade2 = Mat.color(0x86D152)
        var placed = 0, tries = 0
        while placed < 170 && tries < 2000 {
            tries += 1
            let px = Float.random(in: (yardX0 - 14)...(yardX1 + 14), using: &trng)
            let pz = Float.random(in: (yardZ0 - 12)...(Df + 0.6), using: &trng)
            if px > -apron - 0.6 && px < Wf + apron + 0.6 && pz > -apron - 0.6 { continue }
            placed += 1
            let tuft = SCNNode()
            tuft.simdPosition = SIMD3(px, 0, pz)
            let blades = Int.random(in: 4...6, using: &trng)
            for b in 0..<blades {
                let h = CGFloat.random(in: 0.3...0.55, using: &trng)
                let c = Prim.cone(0.05, 0, h, b % 2 == 0 ? blade1 : blade2, at: SCNVector3(0, Float(h) / 2, 0), segments: 3)
                let pivot = SCNNode()
                pivot.addChildNode(c)
                pivot.simdEulerAngles = SIMD3(Float.random(in: -0.5...0.5, using: &trng), Float(b) * 1.3,
                                              Float.random(in: -0.5...0.5, using: &trng))
                tuft.addChildNode(pivot)
            }
            env.addChildNode(tuft)
        }

        holder.addChildNode(ground)
        holder.addChildNode(MeshMerge.merge(env))
        holder.addChildNode(props)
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
        let model = ModelLibrary.instance("truck", fit: .scale(ModelLibrary.meters))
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
        // El camión de verdad trae su propia carga ("dump_load"): se usa esa y se esconde la pila procedural
        dumpLoad = model.childNode(withName: "dump_load", recursively: true)
        if dumpLoad != nil { mound.removeFromParentNode() }
        truckBed = bed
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

    /// Polvo del volcado: una sola vez por viaje.
    private func dumpedDustDone(_ t: Float) -> Bool {
        if dumpDusted || t < 0.45 { return true }
        dumpDusted = true
        return false
    }

    private func updateTruck(dt: Float) {
        let away: Float = 95
        let t = Float(now - truckPhaseTime)
        let oldX = truckX
        switch truckPhase {
        case 4:
            // Vuelca la caja antes de irse
            func ease(_ x: Float) -> Float { let k = min(1, max(0, x)); return k * k * (3 - 2 * k) }
            let a: Float = t < 0.35 ? 0.7 * ease(t / 0.35) : (t < 0.8 ? 0.7 : 0.7 * (1 - ease((t - 0.8) / 0.35)))
            truckBed?.eulerAngles.z = a
            if t > 0.3 { tripFill = max(0, dumpFill * (1 - (t - 0.3) / 0.4)) }
            if !dumpedDustDone(t) {
                let rear = truckRig.simdPosition + SIMD3(-3.8, 0.6, 0)
                burst(dustSystems[0], at: rear)
                for _ in 0..<5 {
                    spawnClod(at: rear + SIMD3(0, 1.2, Float.random(in: -0.8...0.8)), kind: .tierra,
                              velocity: SIMD3(Float.random(in: -4 ... -2), Float.random(in: 1...3), Float.random(in: -1...1)))
                }
            }
            if t >= 1.15 {
                truckBed?.eulerAngles.z = 0
                truckPhase = 1
                truckPhaseTime = now
                tripFill = 0
            }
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
            let f = max(0.03, shownFill)
            if let load = dumpLoad {
                load.isHidden = shownFill < 0.01
                let w = 0.72 + 0.28 * min(1, f * 1.5)
                load.scale = SCNVector3(w, f, w)
            } else {
                mound.isHidden = shownFill < 0.01
                mound.scale = SCNVector3(moundSize.x, moundSize.y * f, moundSize.z)
            }
        }
    }

    // MARK: Herramienta en la mano o máquina

    private static let up = SIMD3<Float>(0, 1, 0)

    /// Dirección horizontal desde el centro del lote hacia un punto (para entrar y salir por el borde).
    private func outward(from p: SIMD3<Float>) -> SIMD3<Float> {
        var d = p - SIMD3(Float(W) / 2, 0, Float(D) / 2)
        d.y = 0
        return simd_length(d) > 0.1 ? simd_normalize(d) : SIMD3(0, 0, -1)
    }

    private func usageHint(_ id: ToolID) -> String {
        switch id {
        case .hand: return "Arrastrá para cavar con la mano"
        case .shovel: return "Arrastrá para palear"
        case .pickaxe: return "El pico parte la tosca"
        case .jackhammer: return "Mantené apretado para perforar"
        case .skidsteer: return "Arrastrá en línea para barrer"
        case .backhoe: return "Tocá un punto para cavar"
        case .dynamite: return "Tocá para poner cartuchos"
        case .excavator: return "Tocá o arrastrá: ¡mordiscos enormes!"
        case .bucketwheel: return "Arrastrá: la rueda no para"
        }
    }

    private func refreshTool() {
        guard shownTool != game.selectedTool else { return }
        let first = shownTool < 0
        shownTool = game.selectedTool
        let tool = game.tool
        toolID = tool.id
        pendingBite = nil
        drillPoint = nil
        wheelPoint = nil
        skidTarget = nil
        clearCharges()
        detonating = false

        // Herramienta de mano anterior
        toolModel?.removeFromParentNode()
        toolModel = nil
        toolBit = nil
        toolPivot.removeAllActions()
        toolPivot.simdPosition = .zero
        toolPivot.simdOrientation = simd_quatf(angle: 0, axis: Self.up)
        // La máquina anterior se va por el borde del lote
        if let old = machineRig {
            if first {
                old.removeFromParentNode()
            } else {
                let out = outward(from: old.simdPosition) * 16
                let go = SCNAction.move(by: SCNVector3(out.x, 0, out.z), duration: 0.6)
                go.timingMode = .easeIn
                old.runAction(.sequence([.group([go, .sequence([.wait(duration: 0.3), .fadeOut(duration: 0.3)])]),
                                         .removeFromParentNode()]))
            }
        }
        machineRig = nil
        machineBody = nil
        machineArm = nil
        machineStick = nil
        machineBoom = nil
        machineWheel = nil
        machineWheels = []
        if let det = detonator {
            if first {
                det.removeFromParentNode()
            } else {
                det.runAction(.sequence([.scale(to: 0.01, duration: 0.25), .removeFromParentNode()]))
            }
        }
        detonator = nil
        detonatorPlunger = nil

        if let torus = cursorRing.geometry as? SCNTorus {
            torus.ringRadius = CGFloat(game.toolRadius)
        }

        switch tool.id {
        case .hand, .shovel, .pickaxe, .jackhammer:
            buildHandTool(tool.id)
        case .dynamite:
            buildDetonator(animated: !first)
        case .skidsteer, .backhoe, .excavator, .bucketwheel:
            buildMachine(tool, animated: !first)
        }
        fitDirty = true
        if !first {
            overlay.floatText(usageHint(tool.id), at: CGPoint(x: view.bounds.width / 2, y: hudTop + 70),
                              color: Palette.cream, size: 19, rise: 26)
        }
    }

    private func buildHandTool(_ id: ToolID) {
        switch id {
        case .hand:
            // Guante: la punta del índice (+X del modelo) apunta lejos de la cámara y hacia el suelo
            let m = ModelLibrary.instance("tool_hand", fit: .length(2.2))
            let spin = SCNNode()
            spin.addChildNode(m)
            m.simdPosition = SIMD3(-1.0, -0.36, 0)
            spin.eulerAngles.y = .pi / 2
            toolPivot.addChildNode(spin)
            toolPivot.simdPosition = SIMD3(0, 0.15, 0.1)
            toolPivot.simdEulerAngles = SIMD3(-0.5, 0, 0)
            toolModel = spin
        case .jackhammer:
            let m = ModelLibrary.instance("tool_jackhammer", fit: .height(3.6))
            toolPivot.addChildNode(m)
            toolPivot.simdEulerAngles = SIMD3(0.16, 0, 0)
            toolBit = m.childNode(withName: "bit", recursively: true)
            toolBitRest = toolBit?.position ?? SCNVector3Zero
            toolModel = m
        case .pickaxe:
            let m = ModelLibrary.instance("tool_pickaxe", fit: .height(2.3))
            toolPivot.addChildNode(m)
            toolPivot.simdPosition = SIMD3(0, 0.7, 1.9)
            toolPivot.simdEulerAngles = SIMD3(0.2, 0, 0)
            toolModel = m
        default:
            let m = ModelLibrary.instance("tool_shovel", fit: .height(2.4))
            m.simdPosition = SIMD3(0, -2.4, 0)
            toolPivot.addChildNode(m)
            toolPivot.simdPosition = SIMD3(0, 1.6, 1.15)
            toolPivot.simdEulerAngles = SIMD3(0.62, 0, 0)
            toolModel = m
        }
    }

    private func buildMachine(_ tool: Tool, animated: Bool) {
        let k: Float
        switch tool.id {
        case .skidsteer: k = 1.4
        case .backhoe: k = 1.15
        case .bucketwheel: k = 0.5
        default: k = 1.2
        }
        machineScale = ModelLibrary.meters * k
        let m = ModelLibrary.instance(tool.model, fit: .scale(machineScale))
        let rig = SCNNode()
        let body = SCNNode()
        body.addChildNode(m)
        rig.addChildNode(body)
        world.addChildNode(rig)
        machineRig = rig
        machineBody = body
        machineArm = m.childNode(withName: "arm", recursively: true)
        machineStick = machineArm?.childNode(withName: "stick", recursively: true)
        machineArmRest = machineArm?.simdOrientation ?? machineArmRest
        machineStickRest = machineStick?.simdOrientation ?? machineStickRest
        machineBoom = m.childNode(withName: "boom", recursively: true)
        machineBoomRest = machineBoom?.simdOrientation ?? machineBoomRest
        machineWheel = machineBoom?.childNode(withName: "wheel", recursively: true)
        machineWheelRest = machineWheel?.simdOrientation ?? machineWheelRest
        wheelAngle = 0
        boomAngle = 0
        machineWheels = []
        m.enumerateHierarchy { n, _ in
            if let name = n.name, name.hasPrefix("wheel_") { self.machineWheels.append(n) }
        }
        // Los USDZ tienen el brazo a lo largo de X (gira en Z); el de reemplazo, a lo largo de Z (gira en X)
        if ModelLibrary.fromBundle[tool.model] == true {
            armAxis = SIMD3(0, 0, 1)
            armSign = tool.model == "machine_backhoe" ? 1 : -1
        } else {
            armAxis = SIMD3(1, 0, 0)
            armSign = 1
        }
        // Alcance: dónde queda el balde (o la rueda) respecto de la máquina
        let tip = machineWheel ?? machineStick?.childNode(withName: "bucket", recursively: true) ?? machineArm
        if let tip = tip {
            let q = tip.convertPosition(SCNVector3Zero, to: rig)
            machineReach = max(2, simd_length(SIMD2<Float>(Float(q.x), Float(q.z))))
        } else {
            machineReach = 4
        }
        machineOff = tool.id == .bucketwheel ? 6.5 : 3.4
        machineEnter = animated ? 16 : 0

        if tool.id == .skidsteer {
            // Entra manejando desde la vereda hasta el medio del lote
            let start = SIMD3<Float>(Float(W) * 0.5, 0, Float(D) + 4.5)
            skidPos = animated ? start : SIMD3(Float(W) * 0.5, -game.depthAt(x: Float(W) * 0.5, z: Float(D) * 0.7), Float(D) * 0.7)
            skidYaw = .pi
            skidTarget = animated ? SIMD3(Float(W) * 0.5, 0, Float(D) * 0.62) : nil
            skidArm = 0.3
            updateSkid(dt: 0.001, touching: false)
        } else {
            machineS = perimeterLength * 0.5
            machineGoalS = machineS
            machineLook = SIMD3(Float(W) / 2, -2, Float(D) / 2)
            placeMachine(dt: 1)
        }
        if animated {
            body.opacity = 0
            body.runAction(.fadeIn(duration: 0.25))
        }
    }

    private func buildDetonator(animated: Bool) {
        let m = ModelLibrary.instance("detonator", fit: .height(2.4))
        let wrap = SCNNode()
        wrap.addChildNode(m)
        wrap.simdPosition = SIMD3(Float(W) * 0.18, 0, Float(D) + 1.3)
        wrap.eulerAngles.y = -0.4
        world.addChildNode(wrap)
        detonator = wrap
        detonatorPlunger = m.childNode(withName: "plunger", recursively: true)
        if animated {
            wrap.scale = SCNVector3(0.01, 0.01, 0.01)
            let pop = SCNAction.scale(to: 1, duration: 0.3)
            pop.timingMode = .easeOut
            wrap.runAction(pop)
        }
    }

    /// Recorrido de la máquina por el borde del pozo: costado izquierdo, fondo y costado derecho.
    private var perimeterLength: Float { Float(D + 2) * 2 + Float(W + 8) }

    private func perimeterPoint(_ s: Float) -> (pos: SIMD3<Float>, inward: SIMD3<Float>) {
        let off = machineOff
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

    /// El punto del borde desde donde el brazo (o la rueda) llega mejor al punto tocado.
    private func bestPerimeterS(to p: SIMD3<Float>) -> Float {
        var best: Float = 0, bestD = Float.greatestFiniteMagnitude
        var s: Float = 0
        let reach = machineReach
        while s <= perimeterLength {
            let q = perimeterPoint(s).pos
            let d = simd_length(SIMD2(q.x - p.x, q.z - p.z))
            // preferir llegar justo con el brazo, sin alejarse mucho de donde está
            let cost = (d - reach) * (d - reach) + 0.02 * abs(s - machineS)
            if cost < bestD { bestD = cost; best = s }
            s += 0.5
        }
        return best
    }

    private func placeMachine(dt: Float) {
        guard let rig = machineRig, toolID != .skidsteer else { return }
        let diff = machineGoalS - machineS
        let step = min(abs(diff), (toolID == .bucketwheel ? 9 : 14) * dt)
        machineS += diff > 0 ? step : -step
        let (pos, inward) = perimeterPoint(machineS)
        if machineEnter > 0 {
            machineEnter = max(0, machineEnter - dt * max(6, machineEnter * 4))
        }
        rig.simdPosition = pos - inward * machineEnter
        var toPoint = machineLook - pos
        toPoint.y = 0
        let dir = simd_length(toPoint) > 0.1 ? simd_normalize(toPoint) : inward
        let blend = simd_normalize(dir * 0.75 + inward * 0.25)
        let yaw = atan2(blend.x, blend.z)
        let cur = rig.simdEulerAngles.y
        var dy = yaw - cur
        while dy > .pi { dy -= 2 * .pi }
        while dy < -.pi { dy += 2 * .pi }
        rig.simdEulerAngles.y = cur + dy * min(1, dt * (toolID == .bucketwheel ? 3 : 8))
    }

    private func animateMachineDig(at p: SIMD3<Float>, duration: Double) {
        guard let rig = machineRig, let body = machineBody else { return }
        machineLook = p
        machineGoalS = bestPerimeterS(to: p)
        if machineArm != nil {
            let horiz = simd_length(SIMD2(p.x - rig.simdPosition.x, p.z - rig.simdPosition.z))
            armAmp = 0.35 + 0.35 * min(1, max(0, -p.y) / 6) + 0.1 * min(1, horiz / 10)
            armStart = now
            armDur = duration
        }
        // Todo el equipo "empuja" un poco hacia el punto
        let dur = min(0.3, duration * 0.5)
        body.removeAction(forKey: "dig")
        let lunge = SCNAction.group([.moveBy(x: 0, y: 0, z: 0.35, duration: dur * 0.4),
                                     .rotateTo(x: 0.07, y: 0, z: 0, duration: dur * 0.4)])
        let back = SCNAction.group([.move(to: SCNVector3Zero, duration: dur * 0.6),
                                    .rotateTo(x: 0, y: 0, z: 0, duration: dur * 0.6)])
        body.runAction(.sequence([.wait(duration: duration * 0.35), lunge, back]), forKey: "dig")
    }

    /// Brazo y balde de la máquina: baja hacia el punto y vuelve (cuadro a cuadro).
    private func updateMachineArm() {
        guard let arm = machineArm, toolID != .skidsteer else { return }
        let t = Float((now - armStart) / armDur)
        var a: Float = 0
        if t < 0.45 {
            let k = t / 0.45
            a = armAmp * k * k
        } else if t < 1 {
            let k = (t - 0.45) / 0.55
            a = armAmp * (1 - k) - 0.12 * sin(k * .pi)
        }
        let q = simd_quatf(angle: a * armSign, axis: armAxis)
        arm.simdOrientation = q * machineArmRest
        if let stick = machineStick {
            stick.simdOrientation = simd_quatf(angle: -a * armSign * 0.6, axis: armAxis) * machineStickRest
        }
    }

    /// Rotopala: la rueda gira (rápido mientras cava) y la pluma baja hacia el pozo.
    private func updateBucketWheel(dt: Float, touching: Bool) {
        guard toolID == .bucketwheel else { return }
        wheelAngle += (touching ? 2.4 : 0.35) * dt
        if let w = machineWheel {
            w.simdOrientation = simd_quatf(angle: -wheelAngle, axis: SIMD3(0, 0, 1)) * machineWheelRest
        }
        var goal: Float = 0.06
        if touching, let p = wheelPoint {
            goal = -min(0.32, max(0, -p.y) / 18) - 0.04
        }
        boomAngle += (goal - boomAngle) * min(1, dt * 3)
        if let b = machineBoom {
            b.simdOrientation = simd_quatf(angle: boomAngle, axis: SIMD3(0, 0, 1)) * machineBoomRest
        }
        // Vibración leve de todo el equipo mientras cava
        if touching, let body = machineBody {
            body.simdPosition = SIMD3(Float.random(in: -0.03...0.03), Float.random(in: 0...0.04), 0)
        }
    }

    private func surfaceY(_ x: Float, _ z: Float) -> Float {
        let inLot = x > 0 && x < Float(W) && z > 0 && z < Float(D)
        return inLot ? -game.depthAt(x: x, z: z) : 0
    }

    /// Minicargadora: maneja hacia el dedo apoyada en el terreno y raspa con el balde.
    private func updateSkid(dt: Float, touching: Bool) {
        guard toolID == .skidsteer, let rig = machineRig else { return }
        var moved: Float = 0
        if let tgt = skidTarget {
            var d = tgt - skidPos
            d.y = 0
            let dist = simd_length(d)
            if dist > 0.3 {
                let dir = d / dist
                let want = atan2(dir.x, dir.z)
                var dy = want - skidYaw
                while dy > .pi { dy -= 2 * .pi }
                while dy < -.pi { dy += 2 * .pi }
                skidYaw += dy * min(1, dt * 7)
                let speed = Float(8 * game.tool.interval / max(0.01, game.toolInterval)) * (abs(dy) > 1.2 ? 0.35 : 1)
                let step = min(dist, speed * dt)
                skidPos += SIMD3(sin(skidYaw), 0, cos(skidYaw)) * step
                moved = step
            } else if !touching {
                skidTarget = nil
            }
        }
        skidPos.x = min(max(skidPos.x, -4), Float(W) + 4)
        skidPos.z = min(max(skidPos.z, -4), Float(D) + 6)
        let fwd = SIMD3<Float>(sin(skidYaw), 0, cos(skidYaw))
        let y = surfaceY(skidPos.x, skidPos.z)
        skidPos.y += (y - skidPos.y) * min(1, dt * 12)
        let ahead = surfaceY(skidPos.x + fwd.x * 1.3, skidPos.z + fwd.z * 1.3)
        let behind = surfaceY(skidPos.x - fwd.x * 1.3, skidPos.z - fwd.z * 1.3)
        let pitch = max(-0.6, min(0.6, atan2(behind - ahead, 2.6)))
        rig.simdPosition = skidPos
        rig.simdOrientation = simd_quatf(angle: skidYaw, axis: Self.up) * simd_quatf(angle: pitch, axis: SIMD3(1, 0, 0))
        if moved > 0 {
            let r = 0.38 * machineScale
            for w in machineWheels {
                w.simdLocalRotate(by: simd_quatf(angle: -moved / r, axis: SIMD3(0, 0, 1)))
            }
        }
        // Brazos: el balde baja mientras raspa
        let armGoal: Float = touching ? -0.1 : 0.3
        skidArm += (armGoal - skidArm) * min(1, dt * 6)
        if let arm = machineArm {
            arm.simdOrientation = simd_quatf(angle: skidArm, axis: SIMD3(0, 0, 1)) * machineArmRest
        }
        guard touching else { return }
        skidTravel += moved
        if skidTravel >= 0.45 {
            skidTravel = 0
            sweepDig(fwd: fwd, factor: 1)
        } else if moved < 0.001, now - lastDig > max(0.25, game.toolInterval * 4) {
            sweepDig(fwd: fwd, factor: 0.5)
        }
    }

    /// Franja ancha y poco profunda delante del balde de la minicargadora.
    private func sweepDig(fwd: SIMD3<Float>, factor: Float) {
        lastDig = now
        let right = SIMD3<Float>(fwd.z, 0, -fwd.x)
        let r = game.toolRadius
        let front = skidPos + fwd * (1.4 * machineScale)
        var first = true
        for k in [-1, 0, 1] {
            let q = front + right * (Float(k) * r * 0.95)
            guard q.x > 0, q.x < Float(W), q.z > 0, q.z < Float(D) else { continue }
            let p = SIMD3(q.x, -game.depthAt(x: q.x, z: q.z), q.z)
            performDig(at: p, normal: Self.up, radius: r, depth: game.toolDepth * factor,
                       clods: first ? 2 : 1, haptic: first, ring: first)
            first = false
        }
    }

    private func animateHandTool() {
        guard toolModel != nil else { return }
        let dur = max(0.09, min(0.26, game.toolInterval * 0.95))
        toolPivot.removeAction(forKey: "swing")
        switch toolID {
        case .hand:
            let a = SCNAction.group([.rotateTo(x: -0.3, y: 0, z: 0, duration: dur * 0.4),
                                     .move(to: SCNVector3(0, 0.35, 0.35), duration: dur * 0.4)])
            let b = SCNAction.group([.rotateTo(x: -0.62, y: 0, z: 0, duration: dur * 0.6),
                                     .move(to: SCNVector3(0, 0.1, -0.1), duration: dur * 0.6)])
            a.timingMode = .easeOut
            b.timingMode = .easeIn
            toolPivot.runAction(.sequence([a, b]), forKey: "swing")
        case .pickaxe:
            let a = SCNAction.rotateTo(x: 0.45, y: 0, z: 0, duration: dur * 0.45)
            a.timingMode = .easeOut
            let b = SCNAction.rotateTo(x: -1.85, y: 0, z: 0, duration: dur * 0.55)
            b.timingMode = .easeIn
            toolPivot.runAction(.sequence([a, b]), forKey: "swing")
        case .jackhammer:
            break
        default:
            let a = SCNAction.rotateTo(x: -0.15, y: 0, z: 0, duration: dur * 0.35)
            a.timingMode = .easeOut
            let b = SCNAction.rotateTo(x: 0.62, y: 0, z: 0, duration: dur * 0.65)
            b.timingMode = .easeIn
            toolPivot.runAction(.sequence([a, b]), forKey: "swing")
        }
    }

    /// Martillo neumático: el cincel golpetea y todo el equipo tiembla.
    private func updateJackhammer(active: Bool) {
        guard toolID == .jackhammer, let model = toolModel else { return }
        if active {
            let phase = sin(Float(now) * 95)
            if let bit = toolBit {
                bit.position = SCNVector3(toolBitRest.x, toolBitRest.y + (phase > 0 ? -0.035 : 0), toolBitRest.z)
            }
            model.simdPosition = SIMD3(Float.random(in: -0.035...0.035), phase > 0 ? 0.05 : 0,
                                       Float.random(in: -0.035...0.035))
        } else {
            toolBit?.position = toolBitRest
            model.simdPosition = .zero
        }
    }

    // MARK: Dinamita

    private func clearCharges() {
        chargeNodes.forEach { $0.removeFromParentNode() }
        chargeNodes = []
        if game.placedCharges != 0 { game.placedCharges = 0 }
    }

    private func placeCharge(screen p: CGPoint) {
        guard !detonating, let terrain = terrain else { return }
        let (o, d) = ray(at: p)
        guard let hit = terrain.raycast(origin: o, direction: d) else { return }
        placeCharge(at: hit.point, normal: hit.normal)
    }

    private func placeCharge(at point: SIMD3<Float>, normal: SIMD3<Float>) {
        let limit = min(game.chargesPerBlast, game.charges)
        let msgAt = screen(point + SIMD3(0, 2.5, 0))
        if game.charges <= chargeNodes.count {
            overlay.floatText(game.charges == 0 ? "Sin cartuchos: comprá en la tienda" : "No quedan más cartuchos",
                              at: msgAt, color: Palette.cream, size: 18, rise: 30)
            Haptics.error()
            return
        }
        if chargeNodes.count >= limit {
            overlay.floatText("¡Máximo \(limit)! Apretá DETONAR", at: msgAt, color: Palette.cream, size: 18, rise: 30)
            Haptics.error()
            return
        }
        let bundle = game.level(Catalog.index(of: .dynamite), .blast) >= 3
        let m = ModelLibrary.instance(bundle ? "dynamite_bundle" : "dynamite", fit: .height(2.3))
        let wrap = SCNNode()
        wrap.addChildNode(m)
        let lean = simd_normalize(Self.up * 2.5 + normal)
        wrap.simdOrientation = simd_quatf(from: Self.up, to: lean) * simd_quatf(angle: Float.random(in: 0...6.28), axis: Self.up)
        let rest = point - SIMD3(0, 0.35, 0)
        wrap.simdPosition = rest + SIMD3(0, 2.2, 0)
        // Chispa de la mecha
        if sparkImage == nil { sparkImage = Art.softCircle(48, color: UIColor(hex: 0xFFB347)) }
        let sp = SCNPlane(width: 0.9, height: 0.9)
        let sm = SCNMaterial()
        sm.lightingModel = .constant
        sm.diffuse.contents = sparkImage
        sm.blendMode = .add
        sm.writesToDepthBuffer = false
        sp.materials = [sm]
        let spark = SCNNode(geometry: sp)
        spark.position = SCNVector3(0, 2.35, 0)
        spark.constraints = [SCNBillboardConstraint()]
        spark.castsShadow = false
        spark.runAction(.repeatForever(.sequence([.scale(to: 1.5, duration: 0.09), .scale(to: 0.7, duration: 0.11)])))
        wrap.addChildNode(spark)
        // Aro rojo pulsante en el piso: muestra dónde va a explotar y cuánto abarca
        if chargeRingMaterial == nil {
            let rm = SCNMaterial()
            rm.lightingModel = .constant
            rm.diffuse.contents = UIColor(hex: 0xFF4A2E, alpha: 0.95)
            rm.readsFromDepthBuffer = false
            rm.writesToDepthBuffer = false
            chargeRingMaterial = rm
        }
        let tor = SCNTorus(ringRadius: CGFloat(max(1.2, game.toolRadius * 0.55)), pipeRadius: 0.09)
        tor.ringSegmentCount = 36
        tor.pipeSegmentCount = 6
        tor.materials = [chargeRingMaterial!]
        let mark = SCNNode(geometry: tor)
        mark.renderingOrder = 55
        mark.castsShadow = false
        mark.simdOrientation = wrap.simdOrientation.inverse
        mark.simdPosition = wrap.simdOrientation.inverse.act(SIMD3(0, 0.4, 0))
        mark.runAction(.repeatForever(.sequence([
            .group([.scale(to: 1.18, duration: 0.35), .fadeOpacity(to: 0.55, duration: 0.35)]),
            .group([.scale(to: 0.92, duration: 0.35), .fadeOpacity(to: 1, duration: 0.35)]),
        ])))
        wrap.addChildNode(mark)
        world.addChildNode(wrap)
        let drop = SCNAction.move(to: SCNVector3(rest), duration: 0.22)
        drop.timingMode = .easeIn
        wrap.runAction(.sequence([drop, .moveBy(x: 0, y: 0.15, z: 0, duration: 0.06), .moveBy(x: 0, y: -0.15, z: 0, duration: 0.08)]))
        chargeNodes.append(wrap)
        game.placedCharges = chargeNodes.count
        Haptics.hit(0.5)
        burst(dustSystems[CellKind.tierra.rawValue], at: point + SIMD3(0, 0.2, 0))
        overlay.hideHint()
    }

    /// Botón ¡DETONAR!: explotan todos los cartuchos puestos, uno atrás del otro.
    func detonate() {
        guard toolID == .dynamite, !detonating, !chargeNodes.isEmpty else { return }
        detonating = true
        let list = chargeNodes
        chargeNodes = []
        game.charges = max(0, game.charges - list.count)
        game.placedCharges = 0
        let power = DigPower(force: game.toolForce, tosca: game.tool.toscaMult, piedra: game.tool.piedraMult)
        let radius = game.toolRadius, depth = game.toolDepth
        if let pl = detonatorPlunger {
            pl.removeAllActions()
            let down = SCNAction.moveBy(x: 0, y: -0.14, z: 0, duration: 0.1)
            down.timingMode = .easeIn
            pl.runAction(.sequence([down, .wait(duration: 0.8), .moveBy(x: 0, y: 0.14, z: 0, duration: 0.35)]))
        }
        Haptics.hit(0.9)
        for (k, n) in list.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2 + 0.17 * Double(k)) { [weak self] in
                self?.explode(n, radius: radius, depth: depth, power: power)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5 + 0.17 * Double(list.count)) { [weak self] in
            self?.detonating = false
            self?.game.save()
        }
    }

    private func explode(_ node: SCNNode, radius R: Float, depth: Float, power: DigPower) {
        guard let terrain = terrain else { return }
        let p = node.simdPosition + SIMD3(0, 0.35, 0)
        node.removeFromParentNode()
        let res = terrain.dig(at: p, radius: R, amount: depth, power: power)
        if res.total > 0.004 {
            game.addVolume(res.total, value: res.value)
            registerCombo(res.total, at: p)
            game.updateProgress()
            checkTreasures(near: p, radius: R + 0.5)
        }
        // Destello: luz fuerte, bola de fuego, polvo, chispas y terrones volando
        blastLight.simdPosition = p + SIMD3(0, 2.5, 0)
        let dur: CGFloat = 0.7
        blastLight.removeAllActions()
        blastLight.runAction(.customAction(duration: Double(dur)) { n, t in
            n.light?.intensity = 12000 * max(0, 1 - t / dur)
        })
        if fireMaterial == nil {
            let fm = SCNMaterial()
            fm.lightingModel = .constant
            fm.diffuse.contents = UIColor(hex: 0xFFC24A)
            fm.blendMode = .add
            fm.writesToDepthBuffer = false
            fireMaterial = fm
        }
        let ball = SCNSphere(radius: 1)
        ball.segmentCount = 16
        ball.materials = [fireMaterial!]
        let fire = SCNNode(geometry: ball)
        fire.castsShadow = false
        fire.simdPosition = p + SIMD3(0, 0.8, 0)
        fire.scale = SCNVector3(0.3, 0.3, 0.3)
        let s = CGFloat(R * 1.1)
        let grow = SCNAction.scale(to: s, duration: 0.16)
        grow.timingMode = .easeOut
        fire.runAction(.sequence([grow, .scale(to: s * 1.12, duration: 0.22),
                                  .group([.scale(to: s * 1.4, duration: 0.45), .fadeOut(duration: 0.45)])]))
        fxRoot.addChildNode(fire)
        liveProps.append((fire, now + 1.0))
        // Núcleo blanco caliente
        let coreBall = SCNSphere(radius: 1)
        coreBall.segmentCount = 12
        let cm = fireMaterial!.copy() as! SCNMaterial
        cm.diffuse.contents = UIColor(hex: 0xFFF6D0)
        coreBall.materials = [cm]
        let core = SCNNode(geometry: coreBall)
        core.castsShadow = false
        core.simdPosition = fire.simdPosition
        core.scale = SCNVector3(0.2, 0.2, 0.2)
        core.runAction(.sequence([.scale(to: s * 0.6, duration: 0.12), .group([.scale(to: s * 0.4, duration: 0.3), .fadeOut(duration: 0.3)])]))
        fxRoot.addChildNode(core)
        liveProps.append((core, now + 0.6))
        // Humo oscuro que sube y se queda un rato
        if smokeMaterial == nil {
            let m = SCNMaterial()
            m.lightingModel = .constant
            m.diffuse.contents = UIColor(hex: 0x4A403A)
            m.writesToDepthBuffer = false
            smokeMaterial = m
        }
        for j in 0..<3 {
            let puff = SCNNode(geometry: SCNSphere(radius: 1))
            (puff.geometry as? SCNSphere)?.segmentCount = 12
            puff.geometry?.materials = [smokeMaterial!]
            puff.castsShadow = false
            let off = SIMD3(Float.random(in: -0.6...0.6), 0, Float.random(in: -0.6...0.6)) * R * 0.4
            puff.simdPosition = p + SIMD3(0, 1.2 + Float(j) * 0.9, 0) + off
            puff.scale = SCNVector3(0.2, 0.2, 0.2)
            puff.opacity = 0
            let ps = CGFloat(R) * CGFloat(0.55 + 0.15 * Float(j))
            let rise = SCNAction.moveBy(x: 0, y: CGFloat(2.5 + Float(j)), z: 0, duration: 1.8)
            rise.timingMode = .easeOut
            puff.runAction(.sequence([.wait(duration: 0.12 + 0.06 * Double(j)),
                                      .group([.fadeOpacity(to: 0.7, duration: 0.2), .scale(to: ps, duration: 0.5), rise,
                                              .sequence([.wait(duration: 0.8), .fadeOut(duration: 1.0)])])]))
            fxRoot.addChildNode(puff)
            liveProps.append((puff, now + 2.2))
        }
        let big = dustSystems[res.total > 0.004 ? res.mainKind.rawValue : 0].copy() as? SCNParticleSystem
        if let b = big {
            b.particleSize = 1.1
            b.particleSizeVariation = 0.5
            b.birthRate = 900
            b.particleVelocity = 9
            b.particleVelocityVariation = 5
            b.particleLifeSpan = 1.6
            b.emitterShape = SCNSphere(radius: CGFloat(R * 0.5))
            let n = emitters[emitterIndex]
            emitterIndex = (emitterIndex + 1) % emitters.count
            n.removeAllParticleSystems()
            n.simdPosition = p + SIMD3(0, 0.5, 0)
            n.addParticleSystem(b)
        }
        burst(sparkSystem, at: p + SIMD3(0, 0.6, 0))
        let kind = res.total > 0.004 ? res.mainKind : .tierra
        for _ in 0..<12 {
            let a = Float.random(in: 0...(2 * .pi))
            let out = SIMD3(cos(a), 0, sin(a)) * Float.random(in: 3...8) + SIMD3(0, Float.random(in: 9...15), 0)
            let k: CellKind = Float.random(in: 0...1) < 0.6 ? kind : game.layer(x: p.x, z: p.z, depth: max(0, -p.y))
            spawnClod(at: p + SIMD3(cos(a) * 0.6, 0.6, sin(a) * 0.6), kind: k, velocity: out)
        }
        shake(1.0)
        Haptics.heavy(1)
        overlay.flash()
        if game.isFull { showFullHint() }
    }

    /// Para el modo demo: pone cartuchos en puntos fijos del lote.
    private func demoPlaceCharges() {
        let spots: [(Float, Float)] = [(0.3, 0.32), (0.52, 0.26), (0.72, 0.38), (0.4, 0.55), (0.64, 0.6)]
        for (u, v) in spots {
            let x = Float(W) * u, z = Float(D) * v
            placeCharge(at: SIMD3(x, -game.depthAt(x: x, z: z), z), normal: Self.up)
        }
    }

    // MARK: Obreros que festejan

    private static func loadClip(_ file: String) -> [String: SCNAnimation] {
        guard let url = Bundle.main.url(forResource: file, withExtension: "usdz")
                ?? Bundle.main.url(forResource: file, withExtension: "usdz", subdirectory: "Models"),
              let src = try? SCNScene(url: url, options: [.checkConsistency: false]) else { return [:] }
        var out: [String: SCNAnimation] = [:]
        src.rootNode.enumerateHierarchy { n, _ in
            if let name = n.name, let key = n.animationKeys.first, let p = n.animationPlayer(forKey: key) {
                out[name] = p.animation
            }
        }
        return out
    }

    private func cheerWorkers() {
        let clip = cheerClip
        guard !clip.isEmpty else {
            // Sin el clip: un saltito
            for w in workerNodes {
                w.root.runAction(.sequence([.moveBy(x: 0, y: 0.6, z: 0, duration: 0.15), .moveBy(x: 0, y: -0.6, z: 0, duration: 0.2)]))
            }
            return
        }
        for w in workerNodes where w.animated {
            guard w.model.action(forKey: "cheering") == nil else { continue }
            let tool = w.model.childNode(withName: "held_tool", recursively: true)
            tool?.isHidden = true
            w.model.enumerateHierarchy { n, _ in
                guard let name = n.name, let anim = clip[name]?.copy() as? SCNAnimation else { return }
                for key in n.animationKeys where key != "cheer" {
                    n.animationPlayer(forKey: key)?.paused = true
                }
                anim.repeatCount = 1
                anim.blendInDuration = 0.15
                anim.blendOutDuration = 0.2
                anim.isRemovedOnCompletion = false
                let player = SCNAnimationPlayer(animation: anim)
                n.removeAnimation(forKey: "cheer")
                n.addAnimationPlayer(player, forKey: "cheer")
                player.play()
            }
            let model = w.model
            model.runAction(.sequence([.wait(duration: 1.9), .run { m in
                DispatchQueue.main.async {
                    m.enumerateHierarchy { n, _ in
                        guard n.animationKeys.contains("cheer") else { return }
                        n.removeAnimation(forKey: "cheer", blendOutDuration: 0.2)
                        for key in n.animationKeys where key != "cheer" {
                            n.animationPlayer(forKey: key)?.paused = false
                        }
                    }
                    tool?.isHidden = false
                }
            }]), forKey: "cheering")
        }
    }

    // MARK: Obreros

    private func refreshWorkers() {
        let n = min(game.workers, 8)
        guard n != shownWorkers else { return }
        shownWorkers = n
        workerNodes.forEach { $0.root.removeFromParentNode() }
        workerNodes = []
        let Wf = Float(W), Df = Float(D)
        // (posición en el borde, mirada, punto donde cava, dirección hacia adentro)
        let spots: [(SIMD3<Float>, Float, SIMD2<Float>, SIMD2<Float>)] = [
            (SIMD3(-0.9, 0, Df * 0.34), .pi / 2, SIMD2(1.2, Df * 0.34), SIMD2(1, 0)),
            (SIMD3(Wf * 0.3, 0, -0.9), 0, SIMD2(Wf * 0.3, 1.2), SIMD2(0, 1)),
            (SIMD3(Wf + 0.9, 0, Df * 0.42), -.pi / 2, SIMD2(Wf - 1.2, Df * 0.42), SIMD2(-1, 0)),
            (SIMD3(Wf * 0.7, 0, -0.9), 0, SIMD2(Wf * 0.7, 1.2), SIMD2(0, 1)),
            (SIMD3(-0.9, 0, Df * 0.72), .pi / 2, SIMD2(1.2, Df * 0.72), SIMD2(1, 0)),
            (SIMD3(Wf + 0.9, 0, Df * 0.8), -.pi / 2, SIMD2(Wf - 1.2, Df * 0.8), SIMD2(-1, 0)),
            (SIMD3(Wf * 0.12, 0, -0.9), 0, SIMD2(Wf * 0.12, 1.2), SIMD2(0, 1)),
            (SIMD3(Wf * 0.88, 0, -0.9), 0, SIMD2(Wf * 0.88, 1.2), SIMD2(0, 1)),
        ]
        for i in 0..<n {
            let (pos, yaw, anchor, inward) = spots[i]
            let root = SCNNode()
            root.simdPosition = pos
            root.eulerAngles.y = yaw
            let body = SCNNode()
            root.addChildNode(body)
            let model = ModelLibrary.freshInstance("worker_dig", fit: .height(3.1))
            var animated = false
            model.enumerateHierarchy { node, _ in
                for key in node.animationKeys {
                    guard let player = node.animationPlayer(forKey: key),
                          let anim = player.animation.copy() as? SCNAnimation else { continue }
                    anim.repeatCount = .greatestFiniteMagnitude
                    anim.timeOffset = 0.37 * Double(i)
                    let p2 = SCNAnimationPlayer(animation: anim)
                    p2.speed = CGFloat(0.92 + 0.04 * Double(i % 4))
                    node.removeAnimation(forKey: key)
                    node.addAnimationPlayer(p2, forKey: key)
                    p2.play()
                    animated = true
                }
            }
            body.addChildNode(animated ? model : MeshMerge.merge(model))
            if !animated {
                // Reemplazo procedural: pala en las manos y vaivén por código
                let shovel = ModelLibrary.instance("tool_shovel", fit: .height(1.9))
                shovel.simdPosition = SIMD3(0.35, 0.05, 0.75)
                shovel.simdEulerAngles = SIMD3(0.35, 0, -0.1)
                body.addChildNode(shovel)
                body.runAction(.sequence([.wait(duration: Double(i) * 0.23),
                                          .repeatForever(.sequence([.rotateTo(x: 0.03, y: 0, z: 0.03, duration: 0.9),
                                                                    .rotateTo(x: 0, y: 0, z: -0.03, duration: 0.9)]))]))
            }
            world.addChildNode(root)
            workerNodes.append(WorkerRig(root: root, body: body, anchor: anchor, inward: inward, animated: animated,
                                         model: model))
        }
    }

    private func animateWorkerDig(_ w: WorkerRig) {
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

    /// Piedra/terrón low-poly: icosaedro subdividido, deformado con ruido y con caras planas.
    private static func makeRock(radius: Float, seed: UInt64, squash: Float, material: SCNMaterial) -> SCNGeometry {
        var rng = seed &* 6364136223846793005 &+ 1442695040888963407
        func rnd() -> Float {
            rng = rng &* 6364136223846793005 &+ 1442695040888963407
            return Float((rng >> 33) & 0xFFFFFF) / Float(0xFFFFFF)
        }
        let t: Float = (1 + sqrt(5)) / 2
        var v: [SIMD3<Float>] = [
            SIMD3(-1, t, 0), SIMD3(1, t, 0), SIMD3(-1, -t, 0), SIMD3(1, -t, 0),
            SIMD3(0, -1, t), SIMD3(0, 1, t), SIMD3(0, -1, -t), SIMD3(0, 1, -t),
            SIMD3(t, 0, -1), SIMD3(t, 0, 1), SIMD3(-t, 0, -1), SIMD3(-t, 0, 1),
        ].map { simd_normalize($0) }
        var f: [(Int, Int, Int)] = [
            (0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2),
            (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5),
            (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1),
        ]
        var mid: [Int: Int] = [:]
        func midpoint(_ a: Int, _ b: Int) -> Int {
            let key = min(a, b) * 1000 + max(a, b)
            if let m = mid[key] { return m }
            v.append(simd_normalize((v[a] + v[b]) * 0.5))
            mid[key] = v.count - 1
            return v.count - 1
        }
        var nf: [(Int, Int, Int)] = []
        for (a, b, c) in f {
            let ab = midpoint(a, b), bc = midpoint(b, c), ca = midpoint(c, a)
            nf += [(a, ab, ca), (b, bc, ab), (c, ca, bc), (ab, bc, ca)]
        }
        f = nf
        // Deformación: escala general irregular + bultos por vértice
        let stretch = SIMD3<Float>(1 + 0.25 * rnd(), squash * (0.8 + 0.2 * rnd()), 1 + 0.25 * rnd())
        v = v.map { p in p * stretch * (0.82 + 0.3 * rnd()) * radius }
        var pos: [SIMD3<Float>] = []
        var nor: [SIMD3<Float>] = []
        pos.reserveCapacity(f.count * 3)
        for (a, b, c) in f {
            let n = simd_normalize(simd_cross(v[b] - v[a], v[c] - v[a]))
            pos += [v[a], v[b], v[c]]
            nor += [n, n, n]
        }
        let idx = (0..<Int32(pos.count)).map { $0 }
        let g = SCNGeometry(sources: [MeshMerge.source(pos.flatMap { [$0.x, $0.y, $0.z] }, .vertex, 3),
                                     MeshMerge.source(nor.flatMap { [$0.x, $0.y, $0.z] }, .normal, 3)],
                            elements: [SCNGeometryElement(indices: idx, primitiveType: .triangles)])
        g.materials = [material]
        return g
    }

    private func setupEffects() {
        let colors: [UInt32] = [0x8A5A33, 0xC9A66B, 0x8E939B, 0xFFD23F]
        for (i, c) in colors.enumerated() {
            let m = SCNMaterial()
            m.lightingModel = i == 3 ? .physicallyBased : .lambert
            m.diffuse.contents = UIColor(hex: c)
            if i == 3 {
                m.metalness.contents = 0.6
                m.roughness.contents = 0.35
            }
            var list: [SCNGeometry] = []
            for k in 0..<3 {
                list.append(Self.makeRock(radius: i == 2 ? 0.24 : 0.2, seed: UInt64(i * 7 + k + 1),
                                          squash: i == 2 ? 0.8 : 0.7, material: m))
            }
            rockGeos.append(list)
        }
        let shape = SCNPhysicsShape(geometry: SCNSphere(radius: 0.18), options: nil)
        for _ in 0..<70 {
            let n = SCNNode(geometry: rockGeos[0][0])
            n.castsShadow = false
            let body = SCNPhysicsBody(type: .dynamic, shape: shape)
            body.mass = 0.3
            body.restitution = 0.2
            body.friction = 0.9
            body.rollingFriction = 0.4
            body.damping = 0.05
            body.angularDamping = 0.4
            body.categoryBitMask = 2
            body.collisionBitMask = 1
            body.contactTestBitMask = 0
            n.physicsBody = body
            clodPool.append(n)
        }
        let soft = Art.softCircle(64)
        for c in colors {
            // Polvo más claro que la tierra (si no, queda como manchas oscuras)
            let base = UIColor(hex: c)
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            base.getRed(&r, green: &g, blue: &b, alpha: &a)
            let light = UIColor(red: r * 0.6 + 0.4 * 0.93, green: g * 0.6 + 0.4 * 0.86, blue: b * 0.6 + 0.4 * 0.75, alpha: 1)
            dustSystems.append(makeDust(color: light, image: soft))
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
        p.birthRate = 220
        p.emissionDuration = 0.05
        p.particleLifeSpan = 0.6
        p.particleLifeSpanVariation = 0.25
        p.particleImage = image
        p.particleSize = 0.3
        p.particleSizeVariation = 0.2
        p.particleColor = color.withAlphaComponent(0.5)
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
        p.propertyControllers = [.opacity: fade([0.8, 0.4, 0], [0, 0.4, 1])]
        return p
    }

    private func makeSparks(image: UIImage) -> SCNParticleSystem {
        let p = SCNParticleSystem()
        p.loops = false
        p.birthRate = 160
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
        p.birthRate = 160
        p.emissionDuration = 0.08
        p.particleLifeSpan = 0.55
        p.particleLifeSpanVariation = 0.2
        p.particleImage = image
        p.particleSize = 0.32
        p.particleSizeVariation = 0.12
        p.particleColor = UIColor(hex: 0xF5C542)
        p.particleVelocity = 4.5
        p.particleVelocityVariation = 2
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
        let set = rockGeos[kind.rawValue]
        n.geometry = set[Int.random(in: 0..<set.count)]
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

    private func popTreasure(_ k: Int, at p: SIMD3<Float>, big: Bool) {
        guard let n = treasureNodes.removeValue(forKey: k) else {
            burst(goldSystem, at: p + SIMD3(0, 0.6, 0))
            return
        }
        n.removeAllActions()
        let rise = SCNAction.moveBy(x: 0, y: big ? 3.0 : 3.4, z: 0, duration: big ? 1.0 : 0.7)
        rise.timingMode = .easeOut
        let spin = SCNAction.rotateBy(x: 0, y: .pi * (big ? 2 : 4), z: 0, duration: big ? 1.6 : 1.1)
        let grow = SCNAction.scale(to: big ? 1.15 : 1.6, duration: 0.25)
        n.runAction(.sequence([
            .group([grow, rise, spin]),
            .wait(duration: big ? 0.6 : 0.1),
            .group([.scale(to: 0.01, duration: 0.3), .fadeOut(duration: 0.3)]),
        ]))
        liveProps.append((n, now + (big ? 2.6 : 1.6)))
        burst(goldSystem, at: p + SIMD3(0, 0.6, 0))
        if big {
            burst(dustSystems[CellKind.tosca.rawValue], at: p + SIMD3(0, 0.5, 0))
        }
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
        switch toolID {
        case .dynamite:
            placeCharge(screen: p)
            return
        case .backhoe, .excavator:
            queuedTap = p          // un toque = un mordisco (apenas termine la espera)
        default:
            lastDig = 0
        }
        touchPoint = p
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
        if demoFrozen { return }

        if builtGeneration != game.gridGeneration { rebuildLot() }
        let size = view.bounds.size
        if size != lastViewSize, size.width > 10 {
            lastViewSize = size
            overlay.size = size
            fitDirty = true
        }
        refreshTool()
        refreshWorkers()
        runDemo(t, size)

        let touching = touchPoint != nil
        switch toolID {
        case .hand, .shovel, .pickaxe:
            if let p = touchPoint, t - lastDig >= game.toolInterval {
                lastDig = t
                brushDig(screen: p)
            }
        case .jackhammer:
            if let p = touchPoint {
                drillTick(screen: p, dt: dt)
            } else {
                drillPoint = nil
            }
            updateJackhammer(active: touching && drillPoint != nil)
        case .skidsteer:
            if let p = touchPoint, let hit = hitAt(screen: p) { skidTarget = hit.point }
            updateSkid(dt: dt, touching: touching)
        case .backhoe, .excavator:
            if pendingBite == nil, t - lastDig >= game.toolInterval, let p = touchPoint ?? queuedTap {
                queuedTap = nil
                if let hit = hitAt(screen: p) { startBite(hit) }
            }
            if let b = pendingBite, t >= b.time {
                pendingBite = nil
                if performDig(at: b.point, normal: b.normal, radius: game.toolRadius, depth: game.toolDepth,
                              clods: 6, haptic: false) != nil {
                    Haptics.hit(0.8)
                    shake(toolID == .excavator ? 0.3 : 0.2)
                }
            }
        case .bucketwheel:
            if let p = touchPoint, let hit = hitAt(screen: p) {
                if var w = wheelPoint {
                    var d = hit.point - w
                    d.y = 0
                    let len = simd_length(d)
                    let step = min(len, 7 * dt)
                    if len > 0.001 { w += d / len * step }
                    w.y = -game.depthAt(x: w.x, z: w.z)
                    wheelPoint = w
                } else {
                    wheelPoint = hit.point
                }
                if let w = wheelPoint {
                    machineLook = w
                    machineGoalS = bestPerimeterS(to: w)
                    cursorRing.simdPosition = w + SIMD3(0, 0.06, 0)
                    if t - lastDig >= game.toolInterval {
                        lastDig = t
                        let buzz = t - lastBuzz > 0.12
                        if buzz { lastBuzz = t }
                        performDig(at: w, normal: Self.up, radius: game.toolRadius, depth: game.toolDepth,
                                   clods: buzz ? 3 : 0, haptic: buzz, dust: buzz)
                        shake(0.05)
                    }
                }
            } else if !touching {
                wheelPoint = nil
            }
            updateBucketWheel(dt: dt, touching: touching && wheelPoint != nil)
        case .dynamite:
            break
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
        updateMachineArm()
        updateEffects()
        updateCamera(dt: dt)

        // Fin del combo
        if comboLevel > 0 && t - lastBreak > 1.0 {
            comboLevel = 0
            comboVolume = 0
            overlay.hideCombo()
        }
        // Ayuda inicial
        if !everTouched && game.progress < 0.02 && t - startTime > 1.5 && game.offlineEarnings == 0
            && (game.demoMode == nil || game.demoMode == "inicio") && !game.showObraComplete && !game.askDifficulty {
            // Abajo del lote, sobre el borde de adelante (sin tapar la tierra)
            let spot = screen(SIMD3(Float(W) * 0.5, 0, Float(D) * 0.6))
            overlay.showHint(at: CGPoint(x: size.width / 2, y: spot.y))
        }
    }

    /// Modo demo: toques simulados para las capturas.
    private func runDemo(_ t: CFTimeInterval, _ size: CGSize) {
        guard let demo = game.demoMode, size.width > 10 else { return }
        let k = t - startTime
        let span = hudBottom - hudTop
        if demoTouch, k > 1.2 {
            var px = size.width * CGFloat(0.5 + 0.18 * sin(k * 1.7))
            var py = hudTop + span * CGFloat(0.42 + 0.05 * cos(k * 2.3))
            if demo == "herramientas" {
                px = size.width * CGFloat(0.52 + 0.03 * sin(k * 0.8))
                py = hudTop + span * 0.46
            } else if demo == "rotopala" {
                px = size.width * CGFloat(0.5 + 0.22 * sin(k * 0.9))
                py = hudTop + span * CGFloat(0.42 + 0.06 * cos(k * 0.7))
            }
            touchPoint = CGPoint(x: px, y: py)
        }
        switch demo {
        case "retro":
            if k > 1.2, t >= demoNext {
                demoNext = t + 1.3
                demoStep += 1
                let u: [CGFloat] = [0.42, 0.62, 0.5, 0.33]
                let v: [CGFloat] = [0.45, 0.38, 0.56, 0.5]
                queuedTap = CGPoint(x: size.width * u[demoStep % 4], y: hudTop + span * v[demoStep % 4])
            }
        case "dinamita":
            if k > 1.5, demoStep == 0 {
                demoStep = 1
                demoPlaceCharges()
            } else if k > 7, demoStep == 1 {
                demoStep = 2
                // DEBUG temporal: estado de los cartuchos
                var lines: [String] = ["n=\(chargeNodes.count) det=\(detonating) tool=\(toolID)"]
                for c in chargeNodes.prefix(3) {
                    let q = c.presentation.simdWorldPosition
                    let (mn, mx) = c.boundingBox
                    lines.append(String(format: "par=%ld y=%.2f d=%.2f h=%ld o=%.2f ch=%ld bb=%.1f..%.1f",
                                        c.parent == nil ? 0 : 1, q.y, -game.depthAt(x: q.x, z: q.z),
                                        c.isHidden ? 1 : 0, c.opacity, c.childNodes.count, mn.y, mx.y))
                }
                for (i, l) in lines.enumerated() {
                    overlay.debugText(l, y: 260 + CGFloat(i) * 22)
                }
            }
        case "explosion":
            // Pone los cartuchos, detona y congela la escena en pleno estallido para la captura
            if demoStep == 0, k > 1.5 {
                demoStep = 1
                demoPlaceCharges()
                demoNext = t + 0.8
            } else if demoStep == 1, t >= demoNext {
                demoStep = 2
                detonate()
                demoNext = t + 0.2 + 0.17 * 4 + 0.18
            } else if demoStep == 2, t >= demoNext {
                demoStep = 3
                scene.isPaused = true
                demoFrozen = true
            }
        case "prueba":
            if k > 8, demoStep == 0 {
                demoStep = 1
                // DEBUG temporal: estado de la cámara
                let cp = cameraNode.simdPosition, cw = cameraNode.simdWorldFront
                let lines = [
                    String(format: "pos=%.1f,%.1f,%.1f front=%.2f,%.2f,%.2f", cp.x, cp.y, cp.z, cw.x, cw.y, cw.z),
                    String(format: "tgt=%.1f,%.1f,%.1f dist=%.2f goal=%.2f elev=%.2f yaw=%.2f", curTarget.x, curTarget.y, curTarget.z,
                           curDist, goalDist, curElev, curYaw),
                    String(format: "hud=%.0f..%.0f prog=%.3f pov=%ld par=%ld found=%ld", hudTop, hudBottom, game.progress,
                           view.pointOfView === cameraNode ? 1 : 0, cameraNode.parent == nil ? 0 : 1, game.foundTreasures.count),
                ]
                for (i, l) in lines.enumerated() { overlay.debugText(l, y: 300 + CGFloat(i) * 22) }
            }
        default:
            break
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
        if toolID == .bucketwheel {
            pts.append(SIMD3(Wf / 2, 7.5, -6))
        } else if machineRig != nil, toolID != .skidsteer {
            pts.append(SIMD3(Wf / 2, 4.5, -3.5))
        }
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

    /// Rayo desde la pantalla al terreno; acomoda el aro de alcance.
    private func hitAt(screen p: CGPoint) -> TerrainHit? {
        guard let terrain = terrain else { return nil }
        let (o, d) = ray(at: p)
        guard let hit = terrain.raycast(origin: o, direction: d) else {
            cursorRing.opacity = max(0, cursorRing.opacity - 0.2)
            return nil
        }
        lastHit = hit
        if let torus = cursorRing.geometry as? SCNTorus, abs(Float(torus.ringRadius) - game.toolRadius) > 0.01 {
            torus.ringRadius = CGFloat(game.toolRadius)
        }
        cursorRing.simdPosition = hit.point + hit.normal * 0.06
        let n = hit.normal
        if abs(simd_dot(n, Self.up)) > 0.99 {
            cursorRing.simdOrientation = simd_quatf(angle: 0, axis: Self.up)
        } else {
            cursorRing.simdOrientation = simd_quatf(from: Self.up, to: n)
        }
        cursorRing.opacity = 0.55
        return hit
    }

    /// Mano, pala y pico: un golpe donde está el dedo.
    private func brushDig(screen p: CGPoint) {
        guard let hit = hitAt(screen: p) else { return }
        toolRig.simdPosition = hit.point
        toolRig.simdEulerAngles = SIMD3(0, curYaw, 0)
        toolRig.opacity = 1
        animateHandTool()
        let clods = toolID == .hand ? 1 : 4
        let res = performDig(at: hit.point, normal: hit.normal, radius: game.toolRadius, depth: game.toolDepth,
                             clods: clods, haptic: toolID != .pickaxe)
        if toolID == .pickaxe, res != nil {
            shake(0.07)
            Haptics.hit(0.8)
        }
    }

    /// Martillo neumático: perfora donde se mantiene el dedo (si lo movés, lo sigue despacio).
    private func drillTick(screen p: CGPoint, dt: Float) {
        guard let hit = hitAt(screen: p) else { return }
        if var d = drillPoint {
            let k = min(1, dt * 2.5)
            d.x += (hit.point.x - d.x) * k
            d.z += (hit.point.z - d.z) * k
            d.y = -game.depthAt(x: d.x, z: d.z)
            drillPoint = d
        } else {
            drillPoint = hit.point
        }
        guard let d = drillPoint else { return }
        toolRig.simdPosition = d
        toolRig.simdEulerAngles = SIMD3(0, curYaw, 0)
        toolRig.opacity = 1
        cursorRing.simdPosition = d + SIMD3(0, 0.06, 0)
        cursorRing.simdOrientation = simd_quatf(angle: 0, axis: Self.up)
        if now - lastBuzz > 0.06 {
            lastBuzz = now
            Haptics.buzz(game.isFull ? 0.25 : 0.6)
            shake(0.035)
        }
        if now - lastDig >= game.toolInterval {
            lastDig = now
            let fx = Float.random(in: 0...1)
            performDig(at: d, normal: Self.up, radius: game.toolRadius, depth: game.toolDepth,
                       clods: fx < 0.2 ? 1 : 0, haptic: false, dust: fx < 0.35)
        }
    }

    /// Retro y excavadora: el brazo va al punto y el mordisco se saca cuando el balde llega abajo.
    private func startBite(_ hit: TerrainHit) {
        let dur = min(0.9, max(0.35, game.toolInterval * (toolID == .backhoe ? 1.0 : 1.15)))
        lastDig = now
        animateMachineDig(at: hit.point, duration: dur)
        pendingBite = (hit.point, hit.normal, now + dur * 0.45)
    }

    /// Saca tierra con la herramienta elegida y hace los efectos (polvo, terrones, combo, tesoros).
    @discardableResult
    private func performDig(at point: SIMD3<Float>, normal: SIMD3<Float>, radius: Float, depth: Float,
                            clods maxClods: Int, haptic: Bool, ring: Bool = false, dust: Bool = true) -> DigResult? {
        guard let terrain = terrain else { return nil }
        if ring {
            cursorRing.simdPosition = point + SIMD3(0, 0.06, 0)
            cursorRing.simdOrientation = simd_quatf(angle: 0, axis: Self.up)
            cursorRing.opacity = 0.55
        }
        if game.isFull {
            showFullHint()
            return nil
        }
        let tool = game.tool
        let power = DigPower(force: game.toolForce, tosca: tool.toscaMult, piedra: tool.piedraMult)
        let res = terrain.dig(at: point, radius: radius, amount: depth, power: power)
        let fxPoint = point + normal * 0.25
        if res.total > 0.004 {
            game.addVolume(res.total, value: res.value)
            if haptic { Haptics.tap() }
            let main = res.mainKind
            if dust { burst(dustSystems[main.rawValue], at: fxPoint) }
            // Terrones redondeados que saltan del pozo
            let rocks = min(maxClods, 1 + Int(res.total * 2.2))
            for _ in 0..<max(0, rocks) {
                let a = Float.random(in: 0...(2 * .pi))
                let rr = Float.random(in: 0...(radius * 0.5))
                let at = point + SIMD3(cos(a) * rr, 0.25, sin(a) * rr) + normal * 0.2
                let out = normal * 2.5 + SIMD3(Float.random(in: -2.2...2.2), Float.random(in: 4.5...7.5),
                                               Float.random(in: -2.2...2.2))
                let kind = Float.random(in: 0...1) < 0.7 ? main
                    : game.layer(x: at.x, z: at.z, depth: max(0, -at.y))
                spawnClod(at: at, kind: kind, velocity: out)
            }
            if res.stone, haptic {
                shake(0.1)
                burst(sparkSystem, at: fxPoint)
                Haptics.hit(0.6)
            }
            registerCombo(res.total, at: point)
            game.updateProgress()
            checkTreasures(near: point, radius: radius + 0.6)
        } else if res.hard {
            if haptic { Haptics.hit(res.stone ? 0.8 : 0.5) }
            if dust {
                if res.stone {
                    burst(sparkSystem, at: fxPoint)
                } else {
                    burst(dustSystems[CellKind.tosca.rawValue], at: fxPoint)
                }
            }
            if now - lastHardHint > 2.5 {
                lastHardHint = now
                overlay.floatText(hardHint(stone: res.stone), at: screen(point + SIMD3(0, 2, 0)),
                                  color: Palette.cream, size: 17, rise: 30)
            }
        }
        if game.isFull { showFullHint() }
        return res
    }

    private func hardHint(stone: Bool) -> String {
        if stone {
            if toolID != .jackhammer && game.unlocked > Catalog.index(of: .jackhammer) { return "¡Piedra! Probá el martillo" }
            return "¡Piedra! Mejorá la fuerza"
        }
        if toolID != .pickaxe && game.unlocked > Catalog.index(of: .pickaxe) { return "¡Tosca dura! Probá el pico" }
        return "¡Muy duro! Mejorá la fuerza"
    }

    private func registerCombo(_ volume: Double, at p: SIMD3<Float>) {
        if now - lastBreak > 1.0 { comboVolume = 0 }
        lastBreak = now
        comboVolume += volume
        let level = min(9, 1 + Int(comboVolume / 12))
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
        guard game.progress < 0.999, !workerNodes.isEmpty, let terrain = terrain else { return }
        var raw = 0.0
        var lastPos: SIMD3<Float>?
        let Hf = Float(H)
        for (idx, w) in workerNodes.enumerated() {
            animateWorkerDig(w)
            for _ in 0..<2 {
                // Cada obrero va comiendo el borde que tiene enfrente, y si ya está hondo, avanza
                var pick: SIMD3<Float>?
                for attempt in 0..<6 {
                    let reach = Float(attempt) * 1.6 + Float.random(in: 0...2.5)
                    let side = Float.random(in: -2.5...2.5)
                    let lat = SIMD2<Float>(-w.inward.y, w.inward.x)
                    let q = w.anchor + w.inward * reach + lat * side
                    let x = min(max(q.x, 0.3), Float(W) - 0.3), z = min(max(q.y, 0.3), Float(D) - 0.3)
                    let depth = game.depthAt(x: x, z: z)
                    if depth < Hf - 0.05 {
                        pick = SIMD3(x, -depth, z)
                        break
                    }
                }
                guard let c = pick else { continue }
                let res = terrain.dig(at: c, radius: 0.95, amount: 0.3, power: DigPower(force: 1.5 + 0.6 * Float(game.unlocked)))
                guard res.total > 0 else { continue }
                raw += res.value
                lastPos = c
                if idx < 5, clodPool.count > 20 {
                    var toward = w.root.simdPosition - c
                    toward.y = 0
                    let dir = simd_length(toward) > 0.1 ? simd_normalize(toward) : SIMD3(0, 0, 1)
                    spawnClod(at: c + SIMD3(0, 0.5, 0), kind: res.mainKind,
                              velocity: dir * Float.random(in: 1.5...3) + SIMD3(0, Float.random(in: 5...7.5), 0))
                }
                checkTreasures(near: c, radius: 1.6)
            }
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
        dumpFill = max(fill, 0.15)
        dumpDusted = false
        game.truckAway = true
        truckPhase = 4
        truckPhaseTime = now
        truckRig.runAction(.sequence([.moveBy(x: 0, y: 0.15, z: 0, duration: 0.06),
                                      .moveBy(x: 0, y: -0.15, z: 0, duration: 0.08)]))
        overlay.floatText("+" + Fmt.money(amount), at: truckScreen, color: Palette.gold, size: 34, rise: 60)
        overlay.flyCoins(from: truckScreen, to: coinTarget, count: min(12, 5 + game.capacity / 300)) { [weak self] in
            self?.game.coinPulse += 1
        }
    }
}

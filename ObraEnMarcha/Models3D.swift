import SceneKit
import UIKit

// MARK: - Materiales compartidos (pocos materiales = pocas llamadas de dibujo)

enum Mat {
    private static var cache: [String: SCNMaterial] = [:]

    static func color(_ hex: UInt32, rough: Bool = true) -> SCNMaterial {
        let key = "c\(hex)"
        if let m = cache[key] { return m }
        let m = SCNMaterial()
        m.lightingModel = .lambert
        m.diffuse.contents = UIColor(hex: hex)
        cache[key] = m
        return m
    }

    static func shiny(_ hex: UInt32) -> SCNMaterial {
        let key = "s\(hex)"
        if let m = cache[key] { return m }
        let m = SCNMaterial()
        m.lightingModel = .blinn
        m.diffuse.contents = UIColor(hex: hex)
        m.specular.contents = UIColor(white: 0.55, alpha: 1)
        m.shininess = 0.6
        cache[key] = m
        return m
    }

    static func unlit(_ color: UIColor, key: String) -> SCNMaterial {
        if let m = cache["u" + key] { return m }
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = color
        cache["u" + key] = m
        return m
    }

    static func image(_ name: String, repeat rep: Float? = nil) -> SCNMaterial {
        let key = "i\(name)\(rep ?? 0)"
        if let m = cache[key] { return m }
        let m = SCNMaterial()
        m.lightingModel = .lambert
        m.diffuse.contents = Art.image(name) ?? UIColor(hex: 0x8A5A33)
        m.diffuse.mipFilter = .linear
        if let r = rep {
            m.diffuse.wrapS = .repeat
            m.diffuse.wrapT = .repeat
            m.diffuse.contentsTransform = SCNMatrix4MakeScale(r, r, 1)
        }
        cache[key] = m
        return m
    }
}

// MARK: - Piezas simples

enum Prim {
    static func box(_ w: CGFloat, _ h: CGFloat, _ l: CGFloat, _ m: SCNMaterial, chamfer: CGFloat = 0.06,
                    at p: SCNVector3 = SCNVector3Zero) -> SCNNode {
        let g = SCNBox(width: w, height: h, length: l, chamferRadius: min(chamfer, min(w, h, l) * 0.45))
        g.chamferSegmentCount = 2
        g.materials = [m]
        let n = SCNNode(geometry: g)
        n.position = p
        return n
    }

    static func cyl(_ r: CGFloat, _ h: CGFloat, _ m: SCNMaterial, at p: SCNVector3 = SCNVector3Zero,
                    segments: Int = 14) -> SCNNode {
        let g = SCNCylinder(radius: r, height: h)
        g.radialSegmentCount = segments
        g.materials = [m]
        let n = SCNNode(geometry: g)
        n.position = p
        return n
    }

    static func capsule(_ r: CGFloat, _ h: CGFloat, _ m: SCNMaterial, at p: SCNVector3 = SCNVector3Zero) -> SCNNode {
        let g = SCNCapsule(capRadius: r, height: h)
        g.radialSegmentCount = 12
        g.capSegmentCount = 4
        g.materials = [m]
        let n = SCNNode(geometry: g)
        n.position = p
        return n
    }

    static func sphere(_ r: CGFloat, _ m: SCNMaterial, at p: SCNVector3 = SCNVector3Zero, segments: Int = 10) -> SCNNode {
        let g = SCNSphere(radius: r)
        g.segmentCount = segments
        g.materials = [m]
        let n = SCNNode(geometry: g)
        n.position = p
        return n
    }

    static func cone(_ r0: CGFloat, _ r1: CGFloat, _ h: CGFloat, _ m: SCNMaterial, at p: SCNVector3 = SCNVector3Zero,
                     segments: Int = 12) -> SCNNode {
        let g = SCNCone(topRadius: r1, bottomRadius: r0, height: h)
        g.radialSegmentCount = segments
        g.materials = [m]
        let n = SCNNode(geometry: g)
        n.position = p
        return n
    }

    static func pyramid(_ w: CGFloat, _ h: CGFloat, _ l: CGFloat, _ m: SCNMaterial, at p: SCNVector3) -> SCNNode {
        let g = SCNPyramid(width: w, height: h, length: l)
        g.materials = [m]
        let n = SCNNode(geometry: g)
        n.position = p
        return n
    }
}

// MARK: - Biblioteca de modelos (USDZ del bundle, con reemplazo procedural si falta)

/// Convenciones dentro del juego (después de normalizar):
/// - Todo apoya en y = 0 y está centrado en X/Z.
/// - Camión: mira hacia +X. Obreros, máquinas, casas: miran hacia +Z.
/// - Pala y pico: el mango va hacia +Y y la punta de la herramienta queda en el origen.
enum ModelLibrary {
    private static var protos: [String: SCNNode] = [:]
    /// Si el modelo vino del bundle (true) o es el reemplazo procedural (false).
    private(set) static var fromBundle: [String: Bool] = [:]

    /// Tamaño objetivo (en bloques) y eje que se mide.
    /// `scale`: factor directo (los USDZ vienen en metros; en el juego 1 m ≈ 1,1 bloques).
    enum Fit { case height(Float), length(Float), maxDim(Float), scale(Float) }
    static let meters: Float = 1.1

    /// Corrección de orientación de cada USDZ (radianes alrededor de Y) para cumplir las convenciones
    /// (ver art3d/MODELS.md: obreros y máquinas miran hacia +X; la retro cava hacia -X).
    static var yawFix: [String: Float] = [
        "worker": -.pi / 2, "worker_dig": -.pi / 2, "worker_idle": -.pi / 2, "worker_work": -.pi / 2,
        "machine_skidsteer": -.pi / 2, "machine_excavator": -.pi / 2, "machine_backhoe": .pi / 2,
        "machine_bucketwheel": -.pi / 2,
        "house_1": -.pi / 2, "house_2": -.pi / 2, "house_3": -.pi / 2,
    ]

    static func instance(_ name: String, fit: Fit) -> SCNNode {
        let proto: SCNNode
        if let p = protos[name] {
            proto = p
        } else {
            if let loaded = loadUSDZ(name) {
                proto = normalize(loaded, fit: fit, yaw: yawFix[name] ?? 0)
                fromBundle[name] = true
            } else {
                proto = normalize(fallback(name), fit: fit, yaw: 0)
                fromBundle[name] = false
            }
            proto.name = name
            protos[name] = proto
        }
        let c = proto.clone()
        return c
    }

    /// Carga una copia nueva del archivo (sin clonar): necesario para personajes con esqueleto,
    /// porque un clon comparte el `SCNSkinner` con el original.
    static func freshInstance(_ name: String, fit: Fit) -> SCNNode {
        if let loaded = loadUSDZ(name) {
            fromBundle[name] = true
            return normalize(loaded, fit: fit, yaw: yawFix[name] ?? 0)
        }
        return instance(name, fit: fit)
    }

    static func hasModel(_ name: String) -> Bool {
        Bundle.main.url(forResource: name, withExtension: "usdz") != nil
            || Bundle.main.url(forResource: name, withExtension: "usdz", subdirectory: "Models") != nil
    }

    private static func loadUSDZ(_ name: String) -> SCNNode? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "usdz")
                ?? Bundle.main.url(forResource: name, withExtension: "usdz", subdirectory: "Models"),
              let scene = try? SCNScene(url: url, options: [.checkConsistency: false]) else { return nil }
        let holder = SCNNode()
        for c in scene.rootNode.childNodes { holder.addChildNode(c) }
        for key in scene.rootNode.animationKeys {
            if let p = scene.rootNode.animationPlayer(forKey: key) { holder.addAnimationPlayer(p, forKey: key) }
        }
        var hasGeometry = false
        holder.enumerateHierarchy { n, _ in
            if n.geometry != nil { hasGeometry = true }
            n.castsShadow = true
        }
        return hasGeometry ? holder : nil
    }

    /// Caja que envuelve toda la jerarquía, en el espacio de `root`.
    static func bounds(of root: SCNNode, in space: SCNNode? = nil) -> (min: SIMD3<Float>, max: SIMD3<Float>)? {
        let target = space ?? root
        var lo = SIMD3<Float>(repeating: .greatestFiniteMagnitude)
        var hi = SIMD3<Float>(repeating: -.greatestFiniteMagnitude)
        var any = false
        root.enumerateHierarchy { n, _ in
            guard let g = n.geometry else { return }
            let (a, b) = g.boundingBox
            for i in 0..<8 {
                let p = SCNVector3(i & 1 == 0 ? a.x : b.x, i & 2 == 0 ? a.y : b.y, i & 4 == 0 ? a.z : b.z)
                let q = n.convertPosition(p, to: target)
                let v = SIMD3<Float>(Float(q.x), Float(q.y), Float(q.z))
                lo = simd_min(lo, v)
                hi = simd_max(hi, v)
                any = true
            }
        }
        return any ? (lo, hi) : nil
    }

    private static func normalize(_ model: SCNNode, fit: Fit, yaw: Float) -> SCNNode {
        let spin = SCNNode()
        spin.addChildNode(model)
        spin.eulerAngles.y = yaw
        let container = SCNNode()
        container.addChildNode(spin)
        guard let bb = bounds(of: container) else { return container }
        let lo = bb.min, hi = bb.max
        let size = hi - lo
        let s: Float
        switch fit {
        case .height(let h): s = h / max(size.y, 0.001)
        case .length(let l): s = l / max(max(size.x, size.z), 0.001)
        case .maxDim(let m): s = m / max(max(size.x, size.y, size.z), 0.001)
        case .scale(let k): s = k
        }
        spin.scale = SCNVector3(s, s, s)
        let center = (lo + hi) * 0.5
        spin.position = SCNVector3(-center.x * s, -lo.y * s, -center.z * s)
        return container
    }

    // MARK: Reemplazos hechos con primitivas

    static func fallback(_ name: String) -> SCNNode {
        rawFallback(name)
    }

    private static func rawFallback(_ name: String) -> SCNNode {
        switch name {
        case "truck": return makeTruck()
        case "worker": return makeWorker()
        case "tool_shovel": return makeShovel()
        case "tool_pickaxe": return makePickaxe()
        case "wheelbarrow": return makeWheelbarrow()
        case "machine_skidsteer": return makeSkidsteer()
        case "machine_backhoe": return makeBackhoe()
        case "machine_excavator": return makeExcavator()
        case "house_1": return makeHouse(wall: 0xF3E3C3, roof: 0xC8553D, trim: 0x8A5A33)
        case "house_2": return makeHouse(wall: 0xBFE0F2, roof: 0x5A6B7D, trim: 0xFFFFFF)
        case "house_3": return makeHouse(wall: 0xF6C6A0, roof: 0xA8412F, trim: 0x5A3820)
        case "tree_1": return makeTree(leaves: [0x5DBB46, 0x4CA53A], tall: false)
        case "tree_2": return makeTree(leaves: [0x7CC94E, 0x5DBB46], tall: true)
        case "tree_3": return makeTree(leaves: [0x3E9A3C, 0x55B248], tall: false)
        case "fence": return makeFence()
        case "water_tank": return makeWaterTank()
        case "cone": return makeCone()
        case "bricks": return makeBricks()
        case "gold_nugget": return makeNugget()
        case "relic_coin": return makeCoin()
        case "relic_glyptodon": return makeGlyptodon()
        case "site_office": return makeSiteOffice()
        case "toilet": return makeToilet()
        case "sand": return makeSand()
        case "pipes": return makePipes()
        case "bush": return makeBush()
        default: return Prim.box(1, 1, 1, Mat.color(0xFF00FF))
        }
    }

    private static func makeTruck() -> SCNNode {
        let root = SCNNode()
        let yellow = Mat.shiny(0xFFB81C), orange = Mat.shiny(0xF08A1A), dark = Mat.color(0x2E3138)
        let glass = Mat.shiny(0x7FC8F8), tire = Mat.color(0x1E1F24), hub = Mat.color(0xC9CDD4)
        let chrome = Mat.shiny(0xE6E8EC)
        root.addChildNode(Prim.box(6.6, 0.45, 2.2, dark, at: SCNVector3(0, 0.95, 0)))
        // Cabina (adelante = +X)
        let cab = SCNNode()
        cab.addChildNode(Prim.box(1.9, 1.9, 2.5, yellow, chamfer: 0.22, at: SCNVector3(2.35, 2.05, 0)))
        cab.addChildNode(Prim.box(0.12, 0.85, 2.1, glass, chamfer: 0.04, at: SCNVector3(3.28, 2.45, 0)))
        cab.addChildNode(Prim.box(1.1, 0.75, 2.56, glass, chamfer: 0.04, at: SCNVector3(2.4, 2.45, 0)))
        cab.addChildNode(Prim.box(0.25, 0.4, 2.6, chrome, chamfer: 0.08, at: SCNVector3(3.35, 1.2, 0)))
        cab.addChildNode(Prim.box(0.1, 0.22, 0.4, Mat.unlit(UIColor(hex: 0xFFF6C8), key: "light"),
                                  chamfer: 0.04, at: SCNVector3(3.33, 1.55, 0.85)))
        cab.addChildNode(Prim.box(0.1, 0.22, 0.4, Mat.unlit(UIColor(hex: 0xFFF6C8), key: "light"),
                                  chamfer: 0.04, at: SCNVector3(3.33, 1.55, -0.85)))
        root.addChildNode(cab)
        // Caja volcadora
        let bed = SCNNode()
        bed.name = "dump_bed"
        bed.addChildNode(Prim.box(4.3, 0.22, 2.6, orange, chamfer: 0.05, at: SCNVector3(-0.95, 1.35, 0)))
        bed.addChildNode(Prim.box(4.3, 1.15, 0.16, orange, chamfer: 0.05, at: SCNVector3(-0.95, 1.95, 1.22)))
        bed.addChildNode(Prim.box(4.3, 1.15, 0.16, orange, chamfer: 0.05, at: SCNVector3(-0.95, 1.95, -1.22)))
        bed.addChildNode(Prim.box(0.16, 1.15, 2.6, orange, chamfer: 0.05, at: SCNVector3(-3.02, 1.95, 0)))
        bed.addChildNode(Prim.box(0.2, 1.5, 2.6, orange, chamfer: 0.05, at: SCNVector3(1.15, 2.1, 0)))
        for k in 0..<4 {
            let x = -2.6 + CGFloat(k) * 1.15
            bed.addChildNode(Prim.box(0.1, 1.0, 0.06, yellow, chamfer: 0.02, at: SCNVector3(x, 1.95, 1.31)))
            bed.addChildNode(Prim.box(0.1, 1.0, 0.06, yellow, chamfer: 0.02, at: SCNVector3(x, 1.95, -1.31)))
        }
        root.addChildNode(bed)
        // Ruedas
        let axles: [CGFloat] = [2.3, -0.9, -2.1]
        var k = 0
        for x in axles {
            for z: CGFloat in [1.12, -1.12] {
                let w = SCNNode()
                w.name = "wheel_\(k)"
                k += 1
                w.position = SCNVector3(x, 0.58, z)
                let t = Prim.cyl(0.58, 0.42, tire, segments: 16)
                t.eulerAngles.x = .pi / 2
                w.addChildNode(t)
                let h = Prim.cyl(0.3, 0.44, hub, segments: 8)
                h.eulerAngles.x = .pi / 2
                w.addChildNode(h)
                let spoke = Prim.box(0.5, 0.1, 0.46, Mat.color(0x8E939B), chamfer: 0.02)
                w.addChildNode(spoke)
                root.addChildNode(w)
            }
        }
        return root
    }

    private static func makeWorker() -> SCNNode {
        let root = SCNNode()
        let jeans = Mat.color(0x3A5C9A), vest = Mat.color(0xFF7B1C), skin = Mat.color(0xE7B48A)
        let helmet = Mat.shiny(0xFFD21F), boots = Mat.color(0x4A3020), stripe = Mat.unlit(UIColor(hex: 0xE8F2F2), key: "stripe")
        root.addChildNode(Prim.capsule(0.16, 0.95, jeans, at: SCNVector3(-0.17, 0.5, 0)))
        root.addChildNode(Prim.capsule(0.16, 0.95, jeans, at: SCNVector3(0.17, 0.5, 0)))
        root.addChildNode(Prim.box(0.26, 0.16, 0.4, boots, chamfer: 0.06, at: SCNVector3(-0.17, 0.08, 0.06)))
        root.addChildNode(Prim.box(0.26, 0.16, 0.4, boots, chamfer: 0.06, at: SCNVector3(0.17, 0.08, 0.06)))
        root.addChildNode(Prim.capsule(0.34, 1.0, vest, at: SCNVector3(0, 1.32, 0)))
        root.addChildNode(Prim.box(0.7, 0.07, 0.7, stripe, chamfer: 0.03, at: SCNVector3(0, 1.2, 0)))
        let armL = Prim.capsule(0.12, 0.8, vest, at: SCNVector3(-0.42, 1.3, 0.1))
        armL.eulerAngles = SCNVector3(-0.6, 0, 0.15)
        armL.name = "arm_l"
        root.addChildNode(armL)
        let armR = Prim.capsule(0.12, 0.8, vest, at: SCNVector3(0.42, 1.3, 0.1))
        armR.eulerAngles = SCNVector3(-0.6, 0, -0.15)
        armR.name = "arm_r"
        root.addChildNode(armR)
        root.addChildNode(Prim.sphere(0.27, skin, at: SCNVector3(0, 2.0, 0)))
        let hat = Prim.sphere(0.3, helmet, at: SCNVector3(0, 2.1, 0))
        hat.scale = SCNVector3(1, 0.75, 1)
        root.addChildNode(hat)
        root.addChildNode(Prim.cyl(0.36, 0.05, helmet, at: SCNVector3(0, 2.06, 0.05)))
        return root
    }

    private static func makeShovel() -> SCNNode {
        let root = SCNNode()
        let wood = Mat.color(0xB07A45), steel = Mat.shiny(0xA9B0BA), grip = Mat.color(0x2E3138)
        root.addChildNode(Prim.box(0.42, 0.5, 0.06, steel, chamfer: 0.03, at: SCNVector3(0, 0.27, 0)))
        root.addChildNode(Prim.cyl(0.05, 1.7, wood, at: SCNVector3(0, 1.3, 0), segments: 8))
        root.addChildNode(Prim.box(0.32, 0.08, 0.08, grip, chamfer: 0.03, at: SCNVector3(0, 2.15, 0)))
        return root
    }

    private static func makePickaxe() -> SCNNode {
        let root = SCNNode()
        let wood = Mat.color(0xB07A45), steel = Mat.shiny(0x8E96A3)
        root.addChildNode(Prim.cyl(0.055, 1.8, wood, at: SCNVector3(0, 0.95, 0), segments: 8))
        let head = Prim.box(1.1, 0.14, 0.14, steel, chamfer: 0.05, at: SCNVector3(0, 1.8, 0))
        root.addChildNode(head)
        let tip = Prim.cone(0.08, 0.0, 0.4, steel, at: SCNVector3(0.7, 1.8, 0), segments: 6)
        tip.eulerAngles.z = -.pi / 2
        root.addChildNode(tip)
        return root
    }

    private static func makeWheelbarrow() -> SCNNode {
        let root = SCNNode()
        let tray = Mat.shiny(0x2F9BFF), metal = Mat.color(0x5A5F68), tire = Mat.color(0x1E1F24)
        let t = Prim.box(1.1, 0.5, 1.5, tray, chamfer: 0.18, at: SCNVector3(0, 0.75, 0))
        root.addChildNode(t)
        let w = Prim.cyl(0.3, 0.16, tire, at: SCNVector3(0, 0.3, 0.85))
        w.eulerAngles.z = .pi / 2
        root.addChildNode(w)
        root.addChildNode(Prim.box(0.06, 0.06, 1.9, metal, chamfer: 0.02, at: SCNVector3(0.42, 0.55, -0.3)))
        root.addChildNode(Prim.box(0.06, 0.06, 1.9, metal, chamfer: 0.02, at: SCNVector3(-0.42, 0.55, -0.3)))
        root.addChildNode(Prim.box(0.06, 0.5, 0.06, metal, chamfer: 0.02, at: SCNVector3(0.4, 0.25, -0.5)))
        root.addChildNode(Prim.box(0.06, 0.5, 0.06, metal, chamfer: 0.02, at: SCNVector3(-0.4, 0.25, -0.5)))
        return root
    }

    private static func machineBase(_ root: SCNNode, color: SCNMaterial, wheels: Bool) {
        let tire = Mat.color(0x1E1F24), dark = Mat.color(0x2E3138), glass = Mat.shiny(0x7FC8F8)
        if wheels {
            for (x, z) in [(1.0, 0.9), (-1.0, 0.9), (1.0, -0.9), (-1.0, -0.9)] as [(CGFloat, CGFloat)] {
                let w = Prim.cyl(0.55, 0.45, tire, at: SCNVector3(x * 1.05, 0.55, z), segments: 14)
                w.eulerAngles.z = .pi / 2
                root.addChildNode(w)
            }
        } else {
            root.addChildNode(Prim.box(0.8, 0.8, 4.0, dark, chamfer: 0.3, at: SCNVector3(1.15, 0.4, 0)))
            root.addChildNode(Prim.box(0.8, 0.8, 4.0, dark, chamfer: 0.3, at: SCNVector3(-1.15, 0.4, 0)))
        }
        root.addChildNode(Prim.box(2.1, 1.0, 2.6, color, chamfer: 0.18, at: SCNVector3(0, 1.3, -0.2)))
        root.addChildNode(Prim.box(1.5, 1.3, 1.4, glass, chamfer: 0.12, at: SCNVector3(0, 2.4, -0.3)))
        root.addChildNode(Prim.box(1.65, 0.14, 1.6, color, chamfer: 0.06, at: SCNVector3(0, 3.1, -0.3)))
    }

    /// Brazo articulado: nodo "arm" (gira en X para bajar) con un balde "bucket" en la punta (hacia +Z).
    private static func addArm(_ root: SCNNode, color: SCNMaterial, pivot: SCNVector3, length: CGFloat,
                               bucketSize: CGFloat) {
        let steel = Mat.color(0x3D4047)
        let arm = SCNNode()
        arm.name = "arm"
        arm.position = pivot
        let boom = Prim.box(0.42, 0.5, length, color, chamfer: 0.12, at: SCNVector3(0, 0, length / 2))
        arm.addChildNode(boom)
        let bucket = SCNNode()
        bucket.name = "bucket"
        bucket.position = SCNVector3(0, 0, length)
        bucket.addChildNode(Prim.box(bucketSize * 1.4, bucketSize * 0.8, bucketSize * 0.9, steel, chamfer: 0.1,
                                     at: SCNVector3(0, -bucketSize * 0.35, bucketSize * 0.3)))
        bucket.addChildNode(Prim.box(bucketSize * 1.45, 0.12, 0.2, Mat.shiny(0xB9BEC6), chamfer: 0.04,
                                     at: SCNVector3(0, -bucketSize * 0.75, bucketSize * 0.7)))
        arm.addChildNode(bucket)
        arm.eulerAngles.x = 0.35
        root.addChildNode(arm)
    }

    private static func makeSkidsteer() -> SCNNode {
        let root = SCNNode()
        let y = Mat.shiny(0xFFC61A)
        machineBase(root, color: y, wheels: true)
        addArm(root, color: y, pivot: SCNVector3(0, 2.3, -1.2), length: 2.9, bucketSize: 1.3)
        return root
    }

    private static func makeBackhoe() -> SCNNode {
        let root = SCNNode()
        let y = Mat.shiny(0xF5B10F)
        machineBase(root, color: y, wheels: true)
        root.addChildNode(Prim.box(2.0, 0.8, 1.6, y, chamfer: 0.14, at: SCNVector3(0, 1.3, -1.9)))
        addArm(root, color: y, pivot: SCNVector3(0, 2.1, 1.0), length: 4.0, bucketSize: 1.1)
        return root
    }

    private static func makeExcavator() -> SCNNode {
        let root = SCNNode()
        let y = Mat.shiny(0xF0A30A)
        machineBase(root, color: y, wheels: false)
        root.addChildNode(Prim.box(2.3, 1.0, 1.2, Mat.color(0x2E3138), chamfer: 0.15, at: SCNVector3(0, 1.4, -1.6)))
        addArm(root, color: y, pivot: SCNVector3(0.3, 2.0, 0.9), length: 5.5, bucketSize: 1.5)
        return root
    }

    private static func makeHouse(wall: UInt32, roof: UInt32, trim: UInt32) -> SCNNode {
        let root = SCNNode()
        let w = Mat.color(wall), r = Mat.color(roof), t = Mat.color(trim)
        let glass = Mat.shiny(0x8CC8EE)
        root.addChildNode(Prim.box(7, 4, 6, w, chamfer: 0.1, at: SCNVector3(0, 2, 0)))
        let roofNode = Prim.pyramid(7.8, 2.6, 6.8, r, at: SCNVector3(0, 4, 0))
        root.addChildNode(roofNode)
        root.addChildNode(Prim.box(1.2, 2.2, 0.15, t, chamfer: 0.04, at: SCNVector3(-1.6, 1.1, 3.02)))
        root.addChildNode(Prim.box(1.5, 1.2, 0.12, glass, chamfer: 0.04, at: SCNVector3(1.5, 2.2, 3.02)))
        root.addChildNode(Prim.box(1.7, 0.15, 0.2, t, chamfer: 0.03, at: SCNVector3(1.5, 1.55, 3.05)))
        root.addChildNode(Prim.box(0.9, 1.8, 0.9, Mat.color(0xB55A3C), chamfer: 0.05, at: SCNVector3(2.2, 5.4, -1.2)))
        return root
    }

    private static func makeTree(leaves: [UInt32], tall: Bool) -> SCNNode {
        let root = SCNNode()
        let trunk = Mat.color(0x7A5132)
        let h: CGFloat = tall ? 3.2 : 2.0
        root.addChildNode(Prim.cyl(0.25, h, trunk, at: SCNVector3(0, h / 2, 0), segments: 7))
        let a = Mat.color(leaves[0]), b = Mat.color(leaves[1])
        if tall {
            root.addChildNode(Prim.sphere(1.5, a, at: SCNVector3(0, h + 0.8, 0), segments: 7))
            root.addChildNode(Prim.sphere(1.1, b, at: SCNVector3(0.3, h + 2.2, 0.2), segments: 6))
        } else {
            root.addChildNode(Prim.sphere(1.6, a, at: SCNVector3(0, h + 1.0, 0), segments: 7))
            root.addChildNode(Prim.sphere(1.1, b, at: SCNVector3(-0.9, h + 0.6, 0.5), segments: 6))
            root.addChildNode(Prim.sphere(1.0, b, at: SCNVector3(0.9, h + 0.8, -0.4), segments: 6))
        }
        return root
    }

    /// Tramo de alambrado de 4 bloques (a lo largo de X).
    private static func makeFence() -> SCNNode {
        let root = SCNNode()
        let post = Mat.color(0xD8D2C4), wire = Mat.color(0x9BA2AA)
        for x: CGFloat in [-2, 2] {
            root.addChildNode(Prim.box(0.18, 1.6, 0.18, post, chamfer: 0.04, at: SCNVector3(x, 0.8, 0)))
        }
        for y: CGFloat in [0.45, 0.9, 1.35] {
            root.addChildNode(Prim.box(4, 0.04, 0.04, wire, chamfer: 0, at: SCNVector3(0, y, 0)))
        }
        return root
    }

    private static func makeWaterTank() -> SCNNode {
        let root = SCNNode()
        let leg = Mat.color(0x8E939B), tank = Mat.shiny(0x3B6FB6)
        for (x, z) in [(1.0, 1.0), (-1.0, 1.0), (1.0, -1.0), (-1.0, -1.0)] as [(CGFloat, CGFloat)] {
            root.addChildNode(Prim.box(0.2, 4, 0.2, leg, chamfer: 0.04, at: SCNVector3(x, 2, z)))
        }
        root.addChildNode(Prim.box(2.6, 0.2, 2.6, leg, chamfer: 0.05, at: SCNVector3(0, 4.1, 0)))
        root.addChildNode(Prim.cyl(1.2, 2.0, tank, at: SCNVector3(0, 5.2, 0), segments: 16))
        root.addChildNode(Prim.cone(1.25, 0.3, 0.6, tank, at: SCNVector3(0, 6.5, 0), segments: 16))
        return root
    }

    private static func makeCone() -> SCNNode {
        let root = SCNNode()
        let o = Mat.color(0xFF6A1A), w = Mat.unlit(UIColor(hex: 0xF4F4F4), key: "white")
        root.addChildNode(Prim.box(0.7, 0.08, 0.7, o, chamfer: 0.03, at: SCNVector3(0, 0.04, 0)))
        root.addChildNode(Prim.cone(0.28, 0.06, 0.9, o, at: SCNVector3(0, 0.5, 0)))
        root.addChildNode(Prim.cone(0.2, 0.15, 0.14, w, at: SCNVector3(0, 0.58, 0)))
        return root
    }

    private static func makeBricks() -> SCNNode {
        let root = SCNNode()
        let pallet = Mat.color(0xA8794A), brick = Mat.color(0xC4583A), brick2 = Mat.color(0xB24A2E)
        root.addChildNode(Prim.box(2.0, 0.25, 1.6, pallet, chamfer: 0.03, at: SCNVector3(0, 0.125, 0)))
        for row in 0..<3 {
            root.addChildNode(Prim.box(1.9, 0.38, 1.5, row % 2 == 0 ? brick : brick2, chamfer: 0.05,
                                       at: SCNVector3(0, 0.45 + CGFloat(row) * 0.4, 0)))
        }
        return root
    }

    private static func makeNugget() -> SCNNode {
        let root = SCNNode()
        let gold = Mat.shiny(0xFFC93C)
        root.addChildNode(Prim.sphere(0.4, gold, at: SCNVector3(0, 0.4, 0), segments: 5))
        root.addChildNode(Prim.sphere(0.25, gold, at: SCNVector3(0.3, 0.3, 0.1), segments: 5))
        return root
    }

    private static func makeCoin() -> SCNNode {
        let root = SCNNode()
        let c = Prim.cyl(0.5, 0.1, Mat.shiny(0xFFC93C), at: SCNVector3(0, 0.5, 0), segments: 18)
        c.eulerAngles.x = .pi / 2
        root.addChildNode(c)
        return root
    }

    /// Casilla de obra (contenedor-oficina).
    private static func makeSiteOffice() -> SCNNode {
        let root = SCNNode()
        let body = Mat.color(0xF2F2EC), trim = Mat.color(0x2F6FB8), glass = Mat.shiny(0x8CC8EE)
        root.addChildNode(Prim.box(6.0, 2.6, 2.5, body, chamfer: 0.08, at: SCNVector3(0, 1.5, 0)))
        root.addChildNode(Prim.box(6.1, 0.22, 2.6, trim, chamfer: 0.04, at: SCNVector3(0, 2.86, 0)))
        root.addChildNode(Prim.box(6.1, 0.3, 2.6, trim, chamfer: 0.04, at: SCNVector3(0, 0.2, 0)))
        root.addChildNode(Prim.box(0.95, 1.9, 0.1, trim, chamfer: 0.03, at: SCNVector3(-1.9, 1.3, 1.27)))
        for x: CGFloat in [0.2, 1.9] {
            root.addChildNode(Prim.box(1.2, 0.85, 0.1, glass, chamfer: 0.03, at: SCNVector3(x, 1.75, 1.27)))
        }
        root.addChildNode(Prim.box(1.2, 0.3, 0.5, Mat.color(0x9AA0A8), chamfer: 0.04, at: SCNVector3(-1.9, 0.15, 1.6)))
        return root
    }

    /// Baño químico.
    private static func makeToilet() -> SCNNode {
        let root = SCNNode()
        let blue = Mat.color(0x2F86D8), white = Mat.color(0xEDEDED)
        root.addChildNode(Prim.box(1.2, 2.2, 1.2, blue, chamfer: 0.08, at: SCNVector3(0, 1.1, 0)))
        root.addChildNode(Prim.box(1.3, 0.16, 1.3, white, chamfer: 0.06, at: SCNVector3(0, 2.25, 0)))
        root.addChildNode(Prim.box(0.8, 1.7, 0.06, Mat.color(0x1F5FA8), chamfer: 0.02, at: SCNVector3(0, 1.0, 0.61)))
        return root
    }

    private static func makeSand() -> SCNNode {
        let root = SCNNode()
        let sand = Mat.color(0xE2C27E)
        let c = Prim.cone(1.8, 0.25, 1.3, sand, at: SCNVector3(0, 0.65, 0), segments: 9)
        c.scale = SCNVector3(1.2, 1, 1)
        root.addChildNode(c)
        root.addChildNode(Prim.cone(1.0, 0.1, 0.8, Mat.color(0xD8B46C), at: SCNVector3(1.4, 0.4, 0.5), segments: 8))
        return root
    }

    private static func makePipes() -> SCNNode {
        let root = SCNNode()
        let o = Mat.color(0xF07A2A), inner = Mat.color(0x6B3A1A)
        let spots: [(CGFloat, CGFloat)] = [(-0.42, 0.4), (0.42, 0.4), (0, 1.12)]
        for (x, y) in spots {
            let p = Prim.cyl(0.4, 4, o, at: SCNVector3(x, y, 0), segments: 12)
            p.eulerAngles.x = .pi / 2
            root.addChildNode(p)
            let h = Prim.cyl(0.3, 4.02, inner, at: SCNVector3(x, y, 0), segments: 10)
            h.eulerAngles.x = .pi / 2
            root.addChildNode(h)
        }
        return root
    }

    private static func makeBush() -> SCNNode {
        let root = SCNNode()
        root.addChildNode(Prim.sphere(0.9, Mat.color(0x4FA83C), at: SCNVector3(0, 0.6, 0), segments: 6))
        root.addChildNode(Prim.sphere(0.65, Mat.color(0x63BD49), at: SCNVector3(0.7, 0.45, 0.2), segments: 6))
        root.addChildNode(Prim.sphere(0.6, Mat.color(0x3E9A3C), at: SCNVector3(-0.6, 0.4, -0.1), segments: 6))
        return root
    }

    private static func makeGlyptodon() -> SCNNode {
        let root = SCNNode()
        let shell = Mat.color(0x8E7A5A), bone = Mat.color(0xE8DCC0)
        let s = Prim.sphere(1.0, shell, at: SCNVector3(0, 0.8, 0), segments: 8)
        s.scale = SCNVector3(1.0, 0.75, 1.3)
        root.addChildNode(s)
        root.addChildNode(Prim.sphere(0.35, bone, at: SCNVector3(0, 0.6, 1.4), segments: 6))
        return root
    }
}

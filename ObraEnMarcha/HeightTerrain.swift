import SceneKit
import UIKit

// MARK: - Texturas procedurales del terreno

enum TerrainTextures {
    /// Grano de tierra en grises (se multiplica por el color de cada capa).
    static func dirtDetailImage() -> UIImage {
        let S: CGFloat = 256
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: S, height: S), format: format).image { rc in
            let ctx = rc.cgContext
            ctx.setFillColor(UIColor(white: 0.9, alpha: 1).cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: S, height: S))
            var rng = SeededRNG(seed: 314)
            // Manchas suaves que empalman en los bordes
            for k in 0..<40 {
                let x = CGFloat.random(in: 0..<S, using: &rng), y = CGFloat.random(in: 0..<S, using: &rng)
                let r = CGFloat.random(in: 18...60, using: &rng)
                let c = UIColor(white: k % 2 == 0 ? 1.0 : 0.62, alpha: 0.4)
                for dx in [-S, 0, S] {
                    for dy in [-S, 0, S] {
                        let center = CGPoint(x: x + dx, y: y + dy)
                        let cg = [c.cgColor, c.withAlphaComponent(0).cgColor] as CFArray
                        if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cg, locations: [0, 1]) {
                            ctx.drawRadialGradient(g, startCenter: center, startRadius: 0, endCenter: center,
                                                   endRadius: r, options: [])
                        }
                    }
                }
            }
            // Terrones: manchas irregulares con sombra abajo y luz arriba
            for _ in 0..<55 {
                let x = CGFloat.random(in: 8..<(S - 8), using: &rng), y = CGFloat.random(in: 8..<(S - 8), using: &rng)
                let r = CGFloat.random(in: 3...7, using: &rng)
                ctx.setFillColor(UIColor(white: 0.55, alpha: 0.7).cgColor)
                ctx.fillEllipse(in: CGRect(x: x - r, y: y - r * 0.5, width: r * 2.2, height: r * 1.5))
                ctx.setFillColor(UIColor(white: 1.0, alpha: 0.8).cgColor)
                ctx.fillEllipse(in: CGRect(x: x - r * 0.9, y: y - r * 0.8, width: r * 1.7, height: r * 1.1))
            }
            // Piedritas y granos
            for k in 0..<900 {
                let x = CGFloat.random(in: 0..<S, using: &rng), y = CGFloat.random(in: 0..<S, using: &rng)
                let r = CGFloat.random(in: 0.8...(k % 9 == 0 ? 4.5 : 2.2), using: &rng)
                let w: CGFloat = k % 3 == 0 ? 1.0 : (k % 3 == 1 ? 0.62 : 0.8)
                ctx.setFillColor(UIColor(white: w, alpha: 0.75).cgColor)
                ctx.fillEllipse(in: CGRect(x: x, y: y, width: r * 1.3, height: r))
            }
        }
    }

    /// Pasto del barrio: una baldosa de 512 px que cubre 8×8 bloques, con manchas claras y oscuras,
    /// matas y florcitas (se repite sin que se note la grilla).
    static func grassImage() -> UIImage {
        let S: CGFloat = 512
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: S, height: S), format: format).image { rc in
            let ctx = rc.cgContext
            ctx.setFillColor(UIColor(hex: 0x6DBE45).cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: S, height: S))
            var rng = SeededRNG(seed: 4242)
            // Manchas grandes (dibujadas también del otro lado para que la baldosa empalme)
            func blob(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: UIColor) {
                for dx in [-S, 0, S] {
                    for dy in [-S, 0, S] {
                        let center = CGPoint(x: x + dx, y: y + dy)
                        let cg = [c.cgColor, c.withAlphaComponent(0).cgColor] as CFArray
                        if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cg, locations: [0, 1]) {
                            ctx.drawRadialGradient(g, startCenter: center, startRadius: 0, endCenter: center,
                                                   endRadius: r, options: [])
                        }
                    }
                }
            }
            for k in 0..<26 {
                let c = k % 3 == 0 ? UIColor(hex: 0x8ED257, alpha: 0.45) : UIColor(hex: 0x58A637, alpha: 0.4)
                blob(CGFloat.random(in: 0..<S, using: &rng), CGFloat.random(in: 0..<S, using: &rng),
                     CGFloat.random(in: 40...120, using: &rng), c)
            }
            // Matas de pasto
            let light = UIColor(hex: 0x98DC62), dark = UIColor(hex: 0x4E9A30)
            for k in 0..<520 {
                let x = CGFloat.random(in: 0..<S, using: &rng), y = CGFloat.random(in: 0..<S, using: &rng)
                let w = CGFloat.random(in: 2...4, using: &rng), h = CGFloat.random(in: 6...12, using: &rng)
                ctx.setFillColor((k % 2 == 0 ? light : dark).withAlphaComponent(0.7).cgColor)
                ctx.addPath(UIBezierPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: w / 2).cgPath)
                ctx.fillPath()
            }
            // Florcitas
            let flowers = [UIColor(hex: 0xFFFFFF), UIColor(hex: 0xFFE14D), UIColor(hex: 0xFFB3D1)]
            for k in 0..<40 {
                let x = CGFloat.random(in: 6..<(S - 6), using: &rng), y = CGFloat.random(in: 6..<(S - 6), using: &rng)
                ctx.setFillColor(flowers[k % 3].cgColor)
                ctx.fillEllipse(in: CGRect(x: x, y: y, width: 5, height: 5))
            }
        }
    }

    /// Tierra apisonada del obrador (alrededor del pozo).
    static func packedDirtImage() -> UIImage {
        let S: CGFloat = 256
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: S, height: S), format: format).image { rc in
            let ctx = rc.cgContext
            ctx.setFillColor(UIColor(hex: 0xB48658).cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: S, height: S))
            var rng = SeededRNG(seed: 99)
            for k in 0..<260 {
                let x = CGFloat.random(in: 0..<S, using: &rng), y = CGFloat.random(in: 0..<S, using: &rng)
                let r = CGFloat.random(in: 1.5...5, using: &rng)
                let c = k % 3 == 0 ? UIColor(hex: 0x946A40) : (k % 3 == 1 ? UIColor(hex: 0xC9A273) : UIColor(hex: 0x8C7A68))
                ctx.setFillColor(c.withAlphaComponent(0.8).cgColor)
                ctx.fillEllipse(in: CGRect(x: x, y: y, width: r * 1.4, height: r))
            }
        }
    }
}

// MARK: - Terreno suave del lote (campo de alturas deformable, mallas por chunks)

struct TerrainHit {
    var point: SIMD3<Float>
    var normal: SIMD3<Float>
}

/// Resultado de una palada: volumen sacado por tipo de suelo.
struct DigResult {
    var volume: [Double] = [0, 0, 0, 0]
    var value: Double = 0
    var hard = false          // la herramienta no alcanza para esa capa (rebota)
    var stone = false
    var total: Double { volume.reduce(0, +) }
    var mainKind: CellKind {
        var best = 0
        for k in 1..<4 where volume[k] > volume[best] { best = k }
        return CellKind(rawValue: best) ?? .tierra
    }
}

/// Fuerza de un golpe: la tierra pide 1, la tosca 3 y la piedra 7 (por la dureza de la dificultad).
struct DigPower {
    var force: Float
    var tosca: Float = 1
    var piedra: Float = 1
}

final class HeightTerrain {
    static let chunkCells = 24
    static let maxStep: Float = 0.55     // desnivel máximo entre vértices vecinos (talud)

    let root = SCNNode()
    let material: SCNMaterial
    private unowned let game: GameState
    let nx: Int, nz: Int
    let cs: Float
    let H: Float
    private let ccx: Int, ccz: Int
    private var nodes: [SCNNode?]
    private var dirty = Set<Int>()
    private var physicsDirty = Set<Int>()
    private var physicsTime: [CFTimeInterval]

    init(game: GameState, material: SCNMaterial) {
        self.game = game
        self.material = material
        nx = game.lotNX
        nz = game.lotNZ
        cs = GameState.cellSize
        H = Float(game.lotH)
        ccx = (nx + Self.chunkCells - 1) / Self.chunkCells
        ccz = (nz + Self.chunkCells - 1) / Self.chunkCells
        nodes = Array(repeating: nil, count: ccx * ccz)
        physicsTime = Array(repeating: 0, count: ccx * ccz)
        root.name = "terrain"
        for i in 0..<nodes.count { dirty.insert(i) }
    }

    static func makeMaterial() -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .lambert
        m.diffuse.contents = TerrainTextures.dirtDetailImage()
        m.diffuse.wrapS = .repeat
        m.diffuse.wrapT = .repeat
        m.diffuse.mipFilter = .linear
        m.diffuse.maxAnisotropy = 8
        m.isDoubleSided = false
        return m
    }

    // MARK: Colores de las capas

    static func color(_ kind: CellKind) -> SIMD3<Float> {
        switch kind {
        case .tierra: return SIMD3(0.50, 0.29, 0.15)
        case .tosca: return SIMD3(0.84, 0.55, 0.27)
        case .piedra: return SIMD3(0.50, 0.47, 0.46)
        case .tesoro: return SIMD3(0.95, 0.78, 0.3)
        }
    }

    private func layerColor(x: Float, z: Float, depth d: Float) -> SIMD3<Float> {
        // Manchas grandes (tierra más húmeda o más seca) para que el lote no sea una superficie lisa
        let patch = 0.09 * sin(x * 0.55 + 1.3) * cos(z * 0.47 - 0.4) + 0.06 * sin(x * 1.3 - z * 0.9)
        if d < 0.04 { return SIMD3<Float>(0.56, 0.34, 0.19) * (1 + patch) }   // tierra de arriba (sin tocar)
        // Capas con borde neto (franjas) y una línea oscura en cada cambio de capa
        let kind = game.layer(x: x, z: z, depth: d)
        var c = Self.color(kind)
        let up = game.layer(x: x, z: z, depth: max(0, d - 0.09))
        let down = game.layer(x: x, z: z, depth: d + 0.09)
        if up != kind || down != kind { c *= 0.8 }
        let t = d / max(H, 0.01)
        c *= (1 - 0.3 * t)                                        // más oscuro abajo
        c *= (1 + patch * 0.6)
        if d > H - 0.05 { c = c * 0.8 + SIMD3(0.08, 0.06, 0.05) } // fondo del pozo
        let n = 0.05 * sin(x * 3.1 + z * 2.3) * cos(z * 2.7 - x * 1.3)
        return c * (1 + n)
    }

    // MARK: Chunks

    func markDirty(i0: Int, i1: Int, j0: Int, j1: Int) {
        let a0 = max(0, (i0 - 1) / Self.chunkCells), a1 = min(ccx - 1, (i1 + 1) / Self.chunkCells)
        let b0 = max(0, (j0 - 1) / Self.chunkCells), b1 = min(ccz - 1, (j1 + 1) / Self.chunkCells)
        guard a0 <= a1, b0 <= b1 else { return }
        for b in b0...b1 { for a in a0...a1 { dirty.insert(b * ccx + a) } }
    }

    func markAllDirty() { for i in 0..<nodes.count { dirty.insert(i) } }

    func flush(now: CFTimeInterval, withPhysics: Bool) {
        if !dirty.isEmpty {
            let list = dirty
            dirty.removeAll(keepingCapacity: true)
            for i in list { rebuild(i) }
            if withPhysics { physicsDirty.formUnion(list) }
        }
        if withPhysics, let i = physicsDirty.first(where: { now - physicsTime[$0] > 0.3 }) {
            physicsDirty.remove(i)
            physicsTime[i] = now
            if let n = nodes[i], let g = n.geometry {
                let shape = SCNPhysicsShape(geometry: g, options: [.type: SCNPhysicsShape.ShapeType.concavePolyhedron])
                let body = SCNPhysicsBody(type: .static, shape: shape)
                body.categoryBitMask = 1
                body.collisionBitMask = 2
                body.friction = 0.9
                body.restitution = 0.2
                n.physicsBody = body
            }
        }
    }

    private func rebuild(_ index: Int) {
        let a = index % ccx, b = index / ccx
        let geo = buildChunk(i0: a * Self.chunkCells, j0: b * Self.chunkCells)
        let n: SCNNode
        if let existing = nodes[index] {
            n = existing
        } else {
            n = SCNNode()
            n.castsShadow = true
            root.addChildNode(n)
            nodes[index] = n
        }
        n.geometry = geo
    }

    @inline(__always) private func vi(_ i: Int, _ j: Int) -> Int { j * (nx + 1) + i }

    private func buildChunk(i0: Int, j0: Int) -> SCNGeometry {
        let i1 = min(nx, i0 + Self.chunkCells), j1 = min(nz, j0 + Self.chunkCells)
        let dep = game.lotDepth
        let nx = self.nx, nz = self.nz, cs = self.cs
        @inline(__always) func d(_ i: Int, _ j: Int) -> Float {
            dep[min(max(j, 0), nz) * (nx + 1) + min(max(i, 0), nx)]
        }
        var pos: [Float] = [], nor: [Float] = [], uv: [Float] = [], col: [Float] = []
        var idx: [UInt32] = []
        let cols = i1 - i0 + 1
        for j in j0...j1 {
            for i in i0...i1 {
                let x = Float(i) * cs, z = Float(j) * cs
                let dd = d(i, j)
                pos += [x, -dd, z]
                // Normal suave por diferencias centrales (altura = -profundidad)
                let gx = (d(i + 1, j) - d(i - 1, j)) / (2 * cs)
                let gz = (d(i, j + 1) - d(i, j - 1)) / (2 * cs)
                let n = simd_normalize(SIMD3<Float>(gx, 1, gz))
                nor += [n.x, n.y, n.z]
                uv += [x * 0.32, z * 0.32 + dd * 0.32]
                let c = layerColor(x: x, z: z, depth: dd)
                // Sombreado de contacto en el fondo de los taludes
                let around = (d(i + 2, j) + d(i - 2, j) + d(i, j + 2) + d(i, j - 2)) * 0.25
                let cavity = max(0.62, 1 - max(0, dd - around) * 0.4)       // pie de talud más oscuro
                let ridge = 1 + min(0.12, max(0, around - dd) * 0.25)       // cantos más claros
                let steep = 1 - n.y
                let l = cavity * ridge * (1 - 0.25 * steep)
                col += [c.x * l, c.y * l, c.z * l, 1]
            }
        }
        for j in 0..<(j1 - j0) {
            for i in 0..<(i1 - i0) {
                let a = UInt32(j * cols + i), b = a + 1, c = a + UInt32(cols), e = c + 1
                // Diagonal según la forma del terreno (menos "dientes")
                let da = d(i0 + i, j0 + j), db = d(i0 + i + 1, j0 + j)
                let dc = d(i0 + i, j0 + j + 1), de = d(i0 + i + 1, j0 + j + 1)
                if abs(da - de) <= abs(db - dc) {
                    idx += [a, c, e, a, e, b]
                } else {
                    idx += [a, c, b, b, c, e]
                }
            }
        }
        // Paredes verticales en los bordes del lote (se ven las capas)
        func wall(_ list: [(Int, Int)], inward: SIMD3<Float>) {
            for k in 0..<(list.count - 1) {
                let (ia, ja) = list[k], (ib, jb) = list[k + 1]
                let pa = SIMD2<Float>(Float(ia) * cs, Float(ja) * cs), pb = SIMD2<Float>(Float(ib) * cs, Float(jb) * cs)
                let da = d(ia, ja), db = d(ib, jb)
                guard da > 0.02 || db > 0.02 else { continue }
                let steps = max(1, Int(ceil(max(da, db) / 0.4)))
                let base = UInt32(pos.count / 3)
                for s in 0...steps {
                    let f = Float(s) / Float(steps)
                    for (p, dv) in [(pa, da), (pb, db)] {
                        let yd = dv * f
                        pos += [p.x, -yd, p.y]
                        nor += [inward.x, inward.y, inward.z]
                        uv += [(p.x + p.y) * 0.32, yd * 0.32]
                        let c = layerColor(x: p.x, z: p.y, depth: yd) * (0.82 - 0.2 * f)
                        col += [c.x, c.y, c.z, 1]
                    }
                }
                for s in 0..<steps {
                    let t0 = base + UInt32(s * 2), t1 = t0 + 2
                    // Orden según hacia dónde mira la pared
                    if inward.x > 0 || inward.z < 0 {
                        idx += [t0, t0 + 1, t1, t1, t0 + 1, t1 + 1]
                    } else {
                        idx += [t0, t1, t0 + 1, t1, t1 + 1, t0 + 1]
                    }
                }
            }
        }
        if i0 == 0 { wall((j0...j1).map { (0, $0) }, inward: SIMD3(1, 0, 0)) }
        if i1 == nx { wall((j0...j1).map { (nx, $0) }, inward: SIMD3(-1, 0, 0)) }
        if j0 == 0 { wall((i0...i1).map { ($0, 0) }, inward: SIMD3(0, 0, 1)) }
        if j1 == nz { wall((i0...i1).map { ($0, nz) }, inward: SIMD3(0, 0, -1)) }

        let geo = SCNGeometry(sources: [MeshMerge.source(pos, .vertex, 3), MeshMerge.source(nor, .normal, 3),
                                        MeshMerge.source(uv, .texcoord, 2), MeshMerge.source(col, .color, 4)],
                              elements: [SCNGeometryElement(indices: idx, primitiveType: .triangles)])
        geo.materials = [material]
        return geo
    }

    // MARK: Consultas

    func surface(x: Float, z: Float) -> Float { -game.depthAt(x: x, z: z) }

    func normal(x: Float, z: Float) -> SIMD3<Float> {
        let e: Float = cs
        let gx = (game.depthAt(x: x + e, z: z) - game.depthAt(x: x - e, z: z)) / (2 * e)
        let gz = (game.depthAt(x: x, z: z + e) - game.depthAt(x: x, z: z - e)) / (2 * e)
        return simd_normalize(SIMD3(gx, 1, gz))
    }

    /// Rayo contra el terreno: avanza en pasos cortos y refina con bisección.
    func raycast(origin o: SIMD3<Float>, direction dir: SIMD3<Float>) -> TerrainHit? {
        let d = simd_normalize(dir)
        let lo = SIMD3<Float>(0, -H - 0.01, 0)
        let hi = SIMD3<Float>(Float(nx) * cs, 0.01, Float(nz) * cs)
        var tmin: Float = 0, tmax: Float = 1e6
        for a in 0..<3 {
            if abs(d[a]) < 1e-7 {
                if o[a] < lo[a] || o[a] > hi[a] { return nil }
            } else {
                var t1 = (lo[a] - o[a]) / d[a], t2 = (hi[a] - o[a]) / d[a]
                if t1 > t2 { swap(&t1, &t2) }
                tmin = max(tmin, t1)
                tmax = min(tmax, t2)
                if tmin > tmax { return nil }
            }
        }
        let step: Float = 0.06
        var prev = tmin
        var t = tmin
        while t <= tmax + step {
            let p = o + d * min(t, tmax)
            if p.y <= surface(x: p.x, z: p.z) {
                var a = prev, b = min(t, tmax)
                for _ in 0..<10 {
                    let m = (a + b) / 2
                    let q = o + d * m
                    if q.y <= surface(x: q.x, z: q.z) { b = m } else { a = m }
                }
                let hp = o + d * b
                // En las paredes del borde, la normal es la de la pared
                let W = Float(nx) * cs, D = Float(nz) * cs
                var n = normal(x: hp.x, z: hp.z)
                if hp.x < 0.02 { n = SIMD3(1, 0, 0) } else if hp.x > W - 0.02 { n = SIMD3(-1, 0, 0) }
                else if hp.z < 0.02 { n = SIMD3(0, 0, 1) } else if hp.z > D - 0.02 { n = SIMD3(0, 0, -1) }
                return TerrainHit(point: hp, normal: n)
            }
            prev = t
            t += step
        }
        return nil
    }

    // MARK: Cavar

    /// Pincel con caída suave. `amount` = profundidad en el centro por golpe (antes de la dureza).
    func dig(at p: SIMD3<Float>, radius R: Float, amount: Float, power: DigPower) -> DigResult {
        var res = DigResult()
        let cs = self.cs
        guard p.x.isFinite, p.y.isFinite, p.z.isFinite, R.isFinite, R > 0 else { return res }
        // Se recorta en Float antes de pasar a Int (un punto lejísimos no debe romper la conversión)
        func cl(_ v: Float, _ n: Int) -> Int { Int(min(Float(n), max(0, v))) }
        let i0 = cl(floor((p.x - R) / cs), nx), i1 = cl(ceil((p.x + R) / cs), nx)
        let j0 = cl(floor((p.z - R) / cs), nz), j1 = cl(ceil((p.z + R) / cs), nz)
        guard i0 <= i1, j0 <= j1 else { return res }
        let area = Double(cs * cs)
        let Hm = H
        let hm = max(0.3, game.hardnessMult)
        for j in j0...j1 {
            for i in i0...i1 {
                let x = Float(i) * cs, z = Float(j) * cs
                let r2 = ((x - p.x) * (x - p.x) + (z - p.z) * (z - p.z)) / (R * R)
                guard r2 < 1 else { continue }
                let f = (1 - r2) * (1 - r2)
                let k = vi(i, j)
                let cur = game.lotDepth[k]
                guard cur < Hm else { continue }
                // Solo se cava lo que está cerca de la superficie tocada (no atraviesa paredes)
                guard -cur <= p.y + R * 0.9 else { continue }
                let kind = game.layer(x: x, z: z, depth: cur)
                let eff: Float
                switch kind {
                case .tierra: eff = power.force
                case .tosca: eff = power.force * power.tosca / (3 * hm)
                case .piedra: eff = power.force * power.piedra / (7 * hm)
                case .tesoro: eff = power.force / 4
                }
                let speed = min(1.5, eff)
                if eff < 0.5 { res.hard = true }
                if kind == .piedra { res.stone = true }
                let nd = min(Hm, cur + amount * f * speed)
                let dv = Double(nd - cur) * area
                if dv > 0 {
                    game.lotDepth[k] = nd
                    res.volume[kind.rawValue] += dv
                    res.value += dv * kind.value(depth: Double(cur / Hm))
                }
            }
        }
        // Los taludes se desmoronan si quedan muy empinados (como arena): más carga
        relax(i0: i0 - 1, i1: i1 + 1, j0: j0 - 1, j1: j1 + 1, into: &res)
        game.removedVolume += res.total
        return res
    }

    private func relax(i0: Int, i1: Int, j0: Int, j1: Int, into res: inout DigResult) {
        let area = Double(cs * cs)
        var a0 = max(0, i0), a1 = min(nx, i1), b0 = max(0, j0), b1 = min(nz, j1)
        let ms = Self.maxStep
        for _ in 0..<12 {
            var changed = false
            var na0 = a1, na1 = a0, nb0 = b1, nb1 = b0
            for j in b0...b1 {
                for i in a0...a1 {
                    let k = vi(i, j)
                    let dc = game.lotDepth[k]
                    for (di, dj) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                        let ni = i + di, nj = j + dj
                        guard ni >= 0, nj >= 0, ni <= nx, nj <= nz else { continue }
                        let kk = vi(ni, nj)
                        let dn = game.lotDepth[kk]
                        if dc - dn > ms {
                            let target = dc - ms
                            let x = Float(ni) * cs, z = Float(nj) * cs
                            let kind = game.layer(x: x, z: z, depth: dn)
                            let dv = Double(target - dn) * area
                            game.lotDepth[kk] = target
                            res.volume[kind.rawValue] += dv
                            res.value += dv * kind.value(depth: Double(dn / H))
                            changed = true
                            na0 = min(na0, ni); na1 = max(na1, ni); nb0 = min(nb0, nj); nb1 = max(nb1, nj)
                        }
                    }
                }
            }
            guard changed else { break }
            a0 = max(0, min(a0, na0 - 1)); a1 = min(nx, max(a1, na1 + 1))
            b0 = max(0, min(b0, nb0 - 1)); b1 = min(nz, max(b1, nb1 + 1))
        }
        markDirty(i0: a0, i1: a1, j0: b0, j1: b1)
    }
}

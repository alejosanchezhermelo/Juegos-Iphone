import SceneKit
import UIKit

// MARK: - Atlas de texturas del terreno (una sola textura = un solo material para todos los chunks)

enum TerrainAtlas {
    static let cols = 8
    static let rows = 4
    static let tilePx: CGFloat = 128
    static let gutter: CGFloat = 10

    static let grassTop = 11
    static let grassSide = 12
    static let bedrock = 22

    static func base(_ kind: CellKind, variant v: Int) -> Int {
        switch kind {
        case .tierra: return v % 4
        case .tosca: return 4 + v % 3
        case .piedra: return 7 + v % 3
        case .tesoro: return 10
        }
    }

    /// Bloque golpeado (nivel 1…3 de grietas).
    static func cracked(_ kind: CellKind, level: Int) -> Int {
        let l = max(1, min(3, level)) - 1
        switch kind {
        case .tierra: return 0
        case .tosca: return 13 + l
        case .piedra: return 16 + l
        case .tesoro: return 19 + l
        }
    }

    /// Rectángulo UV (sin el margen) de una baldosa.
    static func uv(_ tile: Int) -> (u0: Float, v0: Float, u1: Float, v1: Float) {
        let c = CGFloat(tile % cols), r = CGFloat(tile / cols)
        let W = CGFloat(cols) * tilePx, H = CGFloat(rows) * tilePx
        let u0 = (c * tilePx + gutter) / W, u1 = ((c + 1) * tilePx - gutter) / W
        let v0 = (r * tilePx + gutter) / H, v1 = ((r + 1) * tilePx - gutter) / H
        return (Float(u0), Float(v0), Float(u1), Float(v1))
    }

    private static var cached: UIImage?

    static func image() -> UIImage {
        if let c = cached { return c }
        let size = CGSize(width: CGFloat(cols) * tilePx, height: CGFloat(rows) * tilePx)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let img = UIGraphicsImageRenderer(size: size, format: format).image { rc in
            let ctx = rc.cgContext
            ctx.setFillColor(UIColor(hex: 0x6B4426).cgColor)
            ctx.fill(CGRect(origin: .zero, size: size))
            func tile(_ index: Int, _ draw: (CGRect) -> Void) {
                let c = CGFloat(index % cols), r = CGFloat(index / cols)
                let full = CGRect(x: c * tilePx, y: r * tilePx, width: tilePx, height: tilePx)
                ctx.saveGState()
                ctx.clip(to: full)
                // Primero estirado a toda la baldosa (llena el margen), después en el centro.
                draw(full)
                draw(full.insetBy(dx: gutter, dy: gutter))
                ctx.restoreGState()
            }
            let names: [(CellKind, [String])] = [
                (.tierra, ["block_tierra_1", "block_tierra_2", "block_tierra_3", "block_tierra_4"]),
                (.tosca, ["block_tosca_1", "block_tosca_2", "block_tosca_3"]),
                (.piedra, ["block_piedra_1", "block_piedra_2", "block_piedra_3"]),
                (.tesoro, ["block_tesoro_1"]),
            ]
            for (kind, list) in names {
                for (v, n) in list.enumerated() {
                    tile(base(kind, variant: v)) { rect in drawBlock(n, kind: kind, in: rect, ctx: ctx) }
                }
                if kind != .tierra {
                    for l in 1...3 {
                        tile(cracked(kind, level: l)) { rect in
                            drawBlock(list[0], kind: kind, in: rect, ctx: ctx)
                            drawCrack(l, in: rect, ctx: ctx)
                        }
                    }
                }
            }
            tile(grassTop) { rect in drawGrassTop(in: rect, ctx: ctx) }
            tile(grassSide) { rect in
                drawBlock("block_tierra_1", kind: .tierra, in: rect, ctx: ctx)
                drawGrassFringe(in: rect, ctx: ctx)
            }
            tile(bedrock) { rect in
                if let img = Art.image("hole_bg") {
                    img.draw(in: rect)
                } else {
                    ctx.setFillColor(UIColor(hex: 0x3B2A1E).cgColor)
                    ctx.fill(rect)
                }
                ctx.setFillColor(UIColor(white: 0, alpha: 0.15).cgColor)
                ctx.fill(rect)
            }
        }
        cached = img
        return img
    }

    private static func drawBlock(_ name: String, kind: CellKind, in rect: CGRect, ctx: CGContext) {
        if let img = Art.image(name) {
            ctx.interpolationQuality = .high
            img.draw(in: rect)
            return
        }
        let (r, g, b) = kind.rgb
        ctx.setFillColor(UIColor(red: r, green: g, blue: b, alpha: 1).cgColor)
        ctx.fill(rect)
        let bevel = rect.width * 0.08
        ctx.setFillColor(UIColor(white: 1, alpha: 0.16).cgColor)
        ctx.fill(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: bevel))
        ctx.setFillColor(UIColor(white: 0, alpha: 0.18).cgColor)
        ctx.fill(CGRect(x: rect.minX, y: rect.maxY - bevel, width: rect.width, height: bevel))
        if kind == .tesoro {
            ctx.setFillColor(Palette.gold.cgColor)
            ctx.fillEllipse(in: rect.insetBy(dx: rect.width * 0.28, dy: rect.height * 0.28))
        }
    }

    private static func drawCrack(_ level: Int, in rect: CGRect, ctx: CGContext) {
        if let img = Art.image("crack_\(level)") {
            img.draw(in: rect)
            return
        }
        ctx.setStrokeColor(UIColor(white: 0, alpha: 0.7).cgColor)
        ctx.setLineWidth(rect.width * 0.04)
        ctx.move(to: CGPoint(x: rect.minX + rect.width * 0.2, y: rect.minY + rect.height * 0.3))
        ctx.addLine(to: CGPoint(x: rect.midX, y: rect.midY))
        ctx.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.25, y: rect.minY + rect.height * 0.35))
        if level >= 2 {
            ctx.move(to: CGPoint(x: rect.midX, y: rect.midY))
            ctx.addLine(to: CGPoint(x: rect.midX - rect.width * 0.1, y: rect.maxY - rect.height * 0.2))
        }
        if level >= 3 {
            ctx.move(to: CGPoint(x: rect.midX, y: rect.midY))
            ctx.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.15, y: rect.maxY - rect.height * 0.25))
        }
        ctx.strokePath()
    }

    static let grassColor = UIColor(hex: 0x74C043)

    static func drawGrassTop(in rect: CGRect, ctx: CGContext) {
        ctx.setFillColor(grassColor.cgColor)
        ctx.fill(rect)
        var rng = SeededRNG(seed: 77)
        let light = UIColor(hex: 0x93D85C), dark = UIColor(hex: 0x5EA834)
        let s = rect.width / 128
        for k in 0..<70 {
            let x = rect.minX + CGFloat.random(in: 0..<1, using: &rng) * rect.width
            let y = rect.minY + CGFloat.random(in: 0..<1, using: &rng) * rect.height
            let w = (2 + CGFloat.random(in: 0..<3, using: &rng)) * s
            let h = (5 + CGFloat.random(in: 0..<7, using: &rng)) * s
            ctx.setFillColor((k % 2 == 0 ? light : dark).withAlphaComponent(0.75).cgColor)
            let p = UIBezierPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: w / 2)
            ctx.addPath(p.cgPath)
            ctx.fillPath()
        }
    }

    private static func drawGrassFringe(in rect: CGRect, ctx: CGContext) {
        let p = UIBezierPath()
        let band = rect.height * 0.3
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        let steps = 7
        for k in 0...steps {
            let x = rect.maxX - CGFloat(k) / CGFloat(steps) * rect.width
            let y = rect.minY + band * (k % 2 == 0 ? 1.0 : 0.62)
            p.addLine(to: CGPoint(x: x, y: y))
        }
        p.close()
        ctx.setFillColor(grassColor.cgColor)
        ctx.addPath(p.cgPath)
        ctx.fillPath()
        ctx.setFillColor(UIColor(hex: 0x9BDD64).cgColor)
        ctx.fill(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height * 0.07))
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
            ctx.setFillColor(UIColor(hex: 0xC39A68).cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: S, height: S))
            var rng = SeededRNG(seed: 99)
            for k in 0..<260 {
                let x = CGFloat.random(in: 0..<S, using: &rng), y = CGFloat.random(in: 0..<S, using: &rng)
                let r = CGFloat.random(in: 1.5...5, using: &rng)
                let c = k % 3 == 0 ? UIColor(hex: 0xA57D4F) : (k % 3 == 1 ? UIColor(hex: 0xD8B484) : UIColor(hex: 0x9C8A78))
                ctx.setFillColor(c.withAlphaComponent(0.8).cgColor)
                ctx.fillEllipse(in: CGRect(x: x, y: y, width: r * 1.4, height: r))
            }
        }
    }
}

// MARK: - Generación de mallas por chunks (solo caras expuestas)

struct VoxelHit {
    var x: Int, y: Int, z: Int          // bloque tocado (y = -1 si se tocó el fondo)
    var point: SIMD3<Float>             // punto de impacto en el mundo
    var normal: SIMD3<Float>
}

final class VoxelTerrain {
    static let chunk = 8

    let W: Int, H: Int, D: Int
    let root = SCNNode()
    let material: SCNMaterial
    private unowned let game: GameState
    private var nodes: [SCNNode?]
    private(set) var dirty = Set<Int>()
    private var physicsDirty = Set<Int>()
    private var physicsTime: [CFTimeInterval]
    let cx: Int, cy: Int, cz: Int

    init(game: GameState, material: SCNMaterial) {
        self.game = game
        self.material = material
        W = game.gridW
        H = game.gridH
        D = game.gridD
        cx = (W + Self.chunk - 1) / Self.chunk
        cy = (H + Self.chunk - 1) / Self.chunk
        cz = (D + Self.chunk - 1) / Self.chunk
        nodes = Array(repeating: nil, count: cx * cy * cz)
        physicsTime = Array(repeating: 0, count: cx * cy * cz)
        root.name = "terrain"
        for i in 0..<nodes.count { dirty.insert(i) }
    }

    static func makeMaterial() -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .lambert
        m.diffuse.contents = TerrainAtlas.image()
        m.diffuse.mipFilter = .linear
        m.diffuse.minificationFilter = .linear
        m.diffuse.magnificationFilter = .linear
        m.diffuse.wrapS = .clamp
        m.diffuse.wrapT = .clamp
        m.diffuse.maxAnisotropy = 8
        m.isDoubleSided = false
        return m
    }

    @inline(__always) private func chunkIndex(_ a: Int, _ b: Int, _ c: Int) -> Int { (b * cz + c) * cx + a }

    /// Marca para regenerar los chunks que tocan este bloque (incluye vecinos por las sombras de contacto).
    func markDirty(x: Int, y: Int, z: Int) {
        for dy in -1...1 {
            for dz in -1...1 {
                for dx in -1...1 {
                    let nx = x + dx, ny = y + dy, nz = z + dz
                    guard nx >= 0, ny >= 0, nz >= 0, nx < W, ny < H, nz < D else { continue }
                    dirty.insert(chunkIndex(nx / Self.chunk, ny / Self.chunk, nz / Self.chunk))
                }
            }
        }
    }

    func markAllDirty() {
        for i in 0..<nodes.count { dirty.insert(i) }
    }

    /// Regenera los chunks marcados (se llama una vez por cuadro).
    func flush(now: CFTimeInterval, withPhysics: Bool) {
        if !dirty.isEmpty {
            let list = dirty
            dirty.removeAll(keepingCapacity: true)
            for i in list { rebuild(i) }
            if withPhysics { physicsDirty.formUnion(list) }
        }
        // Física: como mucho un chunk por cuadro y no más de 4 veces por segundo cada uno.
        if withPhysics, let i = physicsDirty.first(where: { now - physicsTime[$0] > 0.25 }) {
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
            } else {
                nodes[i]?.physicsBody = nil
            }
        }
    }

    private func rebuild(_ index: Int) {
        let a = index % cx
        let c = (index / cx) % cz
        let b = index / (cx * cz)
        let geo = buildGeometry(x0: a * Self.chunk, y0: b * Self.chunk, z0: c * Self.chunk)
        if let geo = geo {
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
        } else if let n = nodes[index] {
            n.removeFromParentNode()
            nodes[index] = nil
        }
    }

    // Caras: normal, derecha y "abajo" vistos desde afuera (dn × r = n, en sentido antihorario).
    private struct Face {
        let n: (Int, Int, Int)
        let r: (Int, Int, Int)
        let dn: (Int, Int, Int)
        let shade: Float
    }

    private static let faces: [Face] = [
        Face(n: (0, 1, 0), r: (1, 0, 0), dn: (0, 0, 1), shade: 1.0),      // arriba
        Face(n: (0, -1, 0), r: (1, 0, 0), dn: (0, 0, -1), shade: 0.6),    // abajo
        Face(n: (1, 0, 0), r: (0, 0, -1), dn: (0, -1, 0), shade: 0.92),   // +x
        Face(n: (-1, 0, 0), r: (0, 0, 1), dn: (0, -1, 0), shade: 0.92),   // -x
        Face(n: (0, 0, 1), r: (1, 0, 0), dn: (0, -1, 0), shade: 0.96),    // +z
        Face(n: (0, 0, -1), r: (-1, 0, 0), dn: (0, -1, 0), shade: 0.88),  // -z
    ]

    private static let aoLevels: [Float] = [0.48, 0.66, 0.83, 1.0]

    private func buildGeometry(x0: Int, y0: Int, z0: Int) -> SCNGeometry? {
        let W = self.W, H = self.H, D = self.D
        let hp = game.voxHP
        let kinds = game.voxKind
        let plane = W * D

        @inline(__always) func solid(_ x: Int, _ y: Int, _ z: Int) -> Bool {
            if y < 0 { return false }
            if y >= H { return true }
            if x < 0 || z < 0 || x >= W || z >= D { return true }
            return hp[y * plane + z * W + x] > 0
        }

        var pos: [Float] = []
        var nor: [Float] = []
        var uvs: [Float] = []
        var col: [Float] = []
        var idx: [UInt32] = []
        pos.reserveCapacity(4096)

        func emit(_ x: Int, _ y: Int, _ z: Int, _ f: Face, tile: Int, tint: Float) {
            // Celda de aire delante de la cara (en coordenadas de índice: y crece hacia abajo).
            let ax = x + f.n.0, ay = y - f.n.1, az = z + f.n.2
            func ao(_ sr: Int, _ sd: Int) -> Int {
                let s1 = solid(ax + sr * f.r.0, ay - sr * f.r.1, az + sr * f.r.2)
                let s2 = solid(ax + sd * f.dn.0, ay - sd * f.dn.1, az + sd * f.dn.2)
                if s1 && s2 { return 0 }
                let c = solid(ax + sr * f.r.0 + sd * f.dn.0, ay - sr * f.r.1 - sd * f.dn.1, az + sr * f.r.2 + sd * f.dn.2)
                return 3 - (s1 ? 1 : 0) - (s2 ? 1 : 0) - (c ? 1 : 0)
            }
            let aTL = ao(-1, -1), aTR = ao(1, -1), aBL = ao(-1, 1), aBR = ao(1, 1)
            let cx = Float(x) + 0.5, cy = -Float(y) - 0.5, cz = Float(z) + 0.5
            let nx = Float(f.n.0), ny = Float(f.n.1), nz = Float(f.n.2)
            let rx = Float(f.r.0), ry = Float(f.r.1), rz = Float(f.r.2)
            let dx = Float(f.dn.0), dy = Float(f.dn.1), dz = Float(f.dn.2)
            let base = UInt32(pos.count / 3)
            let (u0, v0, u1, v1) = TerrainAtlas.uv(tile)
            let corners: [(Float, Float, Int, Float, Float)] = [
                (-1, -1, aTL, u0, v0), (1, -1, aTR, u1, v0), (-1, 1, aBL, u0, v1), (1, 1, aBR, u1, v1),
            ]
            for (sr, sd, a, u, v) in corners {
                pos.append(cx + 0.5 * (nx + sr * rx + sd * dx))
                pos.append(cy + 0.5 * (ny + sr * ry + sd * dy))
                pos.append(cz + 0.5 * (nz + sr * rz + sd * dz))
                nor.append(nx); nor.append(ny); nor.append(nz)
                uvs.append(u); uvs.append(v)
                let l = Self.aoLevels[a] * tint * f.shade
                col.append(l); col.append(l); col.append(l * 0.98); col.append(1)
            }
            // 0 = TL, 1 = TR, 2 = BL, 3 = BR
            if aTL + aBR >= aTR + aBL {
                idx.append(contentsOf: [base, base + 2, base + 3, base, base + 3, base + 1])
            } else {
                idx.append(contentsOf: [base, base + 2, base + 1, base + 2, base + 3, base + 1])
            }
        }

        @inline(__always) func hash(_ x: Int, _ y: Int, _ z: Int) -> Int {
            var h = UInt32(truncatingIfNeeded: x &* 73_856_093 ^ y &* 19_349_663 ^ z &* 83_492_791)
            h ^= h >> 13
            h = h &* 0x5bd1_e995
            h ^= h >> 15
            return Int(h & 0xFFFF)
        }

        func depthTint(_ y: Int, _ h: Int) -> Float {
            let d = Float(y) / Float(max(H, 1))
            return (1 - 0.32 * d) * (0.96 + Float(h % 9) * 0.01)
        }

        func wallTile(_ x: Int, _ y: Int, _ z: Int, side: Bool) -> Int {
            if y == 0 && side { return TerrainAtlas.grassSide }
            let k = game.wallKind(x: x, y: y, z: z)
            return TerrainAtlas.base(k, variant: hash(x, y, z) >> 3)
        }

        let x1 = min(W, x0 + Self.chunk), y1 = min(H, y0 + Self.chunk), z1 = min(D, z0 + Self.chunk)
        for y in y0..<y1 {
            for z in z0..<z1 {
                for x in x0..<x1 {
                    let i = y * plane + z * W + x
                    let h = hash(x, y, z)
                    if hp[i] > 0 {
                        let kind = CellKind(rawValue: Int(kinds[i])) ?? .tierra
                        let damaged = Int(hp[i]) < kind.maxHP
                        let tint = depthTint(y, h)
                        for (fi, f) in Self.faces.enumerated() {
                            if solid(x + f.n.0, y - f.n.1, z + f.n.2) { continue }
                            var tile: Int
                            if damaged {
                                let lost = kind.maxHP - Int(hp[i])
                                let level = Int((Double(lost) / Double(kind.maxHP) * 3).rounded(.up))
                                tile = TerrainAtlas.cracked(kind, level: level)
                            } else {
                                tile = TerrainAtlas.base(kind, variant: h >> 3)
                            }
                            emit(x, y, z, f, tile: tile, tint: fi == 0 && y == 0 ? min(1.05, tint + 0.08) : tint)
                        }
                    } else {
                        // Paredes del lote (tierra de afuera) y fondo, vistos desde adentro del pozo
                        if x == 0 {
                            emit(-1, y, z, Self.faces[2], tile: wallTile(-1, y, z, side: true), tint: depthTint(y, h) * 0.9)
                        }
                        if x == W - 1 {
                            emit(W, y, z, Self.faces[3], tile: wallTile(W, y, z, side: true), tint: depthTint(y, h) * 0.9)
                        }
                        if z == 0 {
                            emit(x, y, -1, Self.faces[4], tile: wallTile(x, y, -1, side: true), tint: depthTint(y, h) * 0.9)
                        }
                        if z == D - 1 {
                            emit(x, y, D, Self.faces[5], tile: wallTile(x, y, D, side: true), tint: depthTint(y, h) * 0.9)
                        }
                        if y == H - 1 {
                            emit(x, H, z, Self.faces[0], tile: TerrainAtlas.bedrock, tint: 0.72)
                        }
                    }
                }
            }
        }
        guard !idx.isEmpty else { return nil }

        func source(_ a: [Float], _ semantic: SCNGeometrySource.Semantic, _ comps: Int) -> SCNGeometrySource {
            let data = a.withUnsafeBufferPointer { Data(buffer: $0) }
            return SCNGeometrySource(data: data, semantic: semantic, vectorCount: a.count / comps,
                                     usesFloatComponents: true, componentsPerVector: comps,
                                     bytesPerComponent: MemoryLayout<Float>.size, dataOffset: 0,
                                     dataStride: MemoryLayout<Float>.size * comps)
        }
        let element = SCNGeometryElement(indices: idx, primitiveType: .triangles)
        let geo = SCNGeometry(sources: [source(pos, .vertex, 3), source(nor, .normal, 3),
                                        source(uvs, .texcoord, 2), source(col, .color, 4)],
                              elements: [element])
        geo.materials = [material]
        return geo
    }

    // MARK: Rayo (recorrido de grilla 3D, exacto y sin depender de la malla)

    func raycast(origin: SIMD3<Float>, direction: SIMD3<Float>) -> VoxelHit? {
        // Espacio de grilla: gy = -y del mundo (crece hacia abajo)
        let o = SIMD3<Float>(origin.x, -origin.y, origin.z)
        var d = SIMD3<Float>(direction.x, -direction.y, direction.z)
        let len = simd_length(d)
        guard len > 1e-6 else { return nil }
        d /= len
        let lo = SIMD3<Float>(0, 0, 0), hi = SIMD3<Float>(Float(W), Float(H), Float(D))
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
        let hp = game.voxHP
        let plane = W * D
        let p = o + d * (tmin + 1e-4)
        var ix = min(W - 1, max(0, Int(floor(p.x))))
        var iy = min(H - 1, max(0, Int(floor(p.y))))
        var iz = min(D - 1, max(0, Int(floor(p.z))))
        let stepX = d.x > 0 ? 1 : -1, stepY = d.y > 0 ? 1 : -1, stepZ = d.z > 0 ? 1 : -1
        func next(_ i: Int, _ s: Int, _ pv: Float, _ dv: Float) -> Float {
            if abs(dv) < 1e-7 { return .infinity }
            let b = Float(s > 0 ? i + 1 : i)
            return tmin + (b - pv) / dv
        }
        var tMaxX = next(ix, stepX, p.x, d.x), tMaxY = next(iy, stepY, p.y, d.y), tMaxZ = next(iz, stepZ, p.z, d.z)
        let tDX = abs(d.x) < 1e-7 ? Float.infinity : abs(1 / d.x)
        let tDY = abs(d.y) < 1e-7 ? Float.infinity : abs(1 / d.y)
        let tDZ = abs(d.z) < 1e-7 ? Float.infinity : abs(1 / d.z)
        // Normal de entrada (en espacio de grilla)
        var n = SIMD3<Float>(0, 0, 0)
        var t = tmin
        if t == 0 { n = -d } else {
            // ¿Por qué cara del lote entró?
            let e = o + d * tmin
            if abs(e.y) < 1e-3 { n = SIMD3(0, -1, 0) }
            else if abs(e.x) < 1e-3 { n = SIMD3(-1, 0, 0) }
            else if abs(e.x - hi.x) < 1e-3 { n = SIMD3(1, 0, 0) }
            else if abs(e.z) < 1e-3 { n = SIMD3(0, 0, -1) }
            else { n = SIMD3(0, 0, 1) }
        }
        for _ in 0..<(W + H + D) * 3 {
            if hp[iy * plane + iz * W + ix] > 0 {
                let hitG = o + d * t
                return VoxelHit(x: ix, y: iy, z: iz,
                                point: SIMD3(hitG.x, -hitG.y, hitG.z),
                                normal: SIMD3(n.x, -n.y, n.z))
            }
            if tMaxX < tMaxY && tMaxX < tMaxZ {
                t = tMaxX; tMaxX += tDX; ix += stepX; n = SIMD3(Float(-stepX), 0, 0)
                if ix < 0 || ix >= W { break }
            } else if tMaxY < tMaxZ {
                t = tMaxY; tMaxY += tDY; iy += stepY; n = SIMD3(0, Float(-stepY), 0)
                if iy >= H {
                    let hitG = o + d * t
                    return VoxelHit(x: ix, y: -1, z: iz, point: SIMD3(hitG.x, -hitG.y, hitG.z), normal: SIMD3(0, 1, 0))
                }
                if iy < 0 { break }
            } else {
                t = tMaxZ; tMaxZ += tDZ; iz += stepZ; n = SIMD3(0, 0, Float(-stepZ))
                if iz < 0 || iz >= D { break }
            }
        }
        return nil
    }
}

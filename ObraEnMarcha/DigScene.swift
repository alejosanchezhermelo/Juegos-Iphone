import SpriteKit
import UIKit

// MARK: - Texturas del lote (se generan una vez por tamaño de celda, compartidas por todos los bloques)

final class TileSet {
    let cell: CGFloat
    let edgeExt: CGFloat = 0.34
    private(set) var blocks: [[SKTexture]] = []   // por CellKind.rawValue
    private(set) var cracks: [SKTexture] = []
    private(set) var edges: [SKTexture?] = Array(repeating: nil, count: 16)

    private static let blockNames: [[String]] = [
        ["block_tierra_1", "block_tierra_2", "block_tierra_3", "block_tierra_4"],
        ["block_tosca_1", "block_tosca_2", "block_tosca_3"],
        ["block_piedra_1", "block_piedra_2", "block_piedra_3"],
        ["block_tesoro_1"],
    ]

    init(cell: CGFloat) {
        self.cell = cell
        let size = CGSize(width: cell, height: cell)
        for (k, names) in Self.blockNames.enumerated() {
            var list: [SKTexture] = []
            for n in names {
                if let img = Art.image(n) {
                    list.append(SKTexture(image: Art.resized(img, to: size)))
                }
            }
            if list.isEmpty {
                list.append(SKTexture(image: Self.fallbackBlock(kind: CellKind(rawValue: k) ?? .tierra, size: size)))
            }
            blocks.append(list)
        }
        for n in 1...3 {
            if let img = Art.image("crack_\(n)") {
                cracks.append(SKTexture(image: Art.resized(img, to: size)))
            } else {
                cracks.append(SKTexture(image: Self.fallbackCrack(level: n, size: size)))
            }
        }
    }

    func block(_ kind: CellKind, index: Int) -> SKTexture {
        let list = blocks[kind.rawValue]
        var h = UInt64(index + 17) &* 0x9E37_79B9_7F4A_7C15
        h ^= h >> 31
        return list[Int(h % UInt64(list.count))]
    }

    /// Sombra / borde oscuro para los lados que dan al pozo. Bits: arriba 1, derecha 2, abajo 4, izquierda 8.
    func edge(_ mask: Int) -> SKTexture? {
        guard mask > 0, mask < 16 else { return nil }
        if let t = edges[mask] { return t }
        let t = SKTexture(image: Self.edgeImage(mask: mask, cell: cell, ext: edgeExt))
        edges[mask] = t
        return t
    }

    private static func edgeImage(mask: Int, cell s: CGFloat, ext: CGFloat) -> UIImage {
        let e = s * ext
        let total = s + 2 * e
        return Art.render(CGSize(width: total, height: total)) { ctx in
            let r = CGRect(x: e, y: e, width: s, height: s)
            let rim = max(1, s * 0.12)
            let black = UIColor.black
            if mask & 4 != 0 { // abajo: sombra proyectada sobre el pozo
                Art.gradient(ctx, in: CGRect(x: r.minX, y: r.maxY, width: s, height: e),
                             colors: [black.withAlphaComponent(0.55), black.withAlphaComponent(0)], locations: [0, 1])
                ctx.setFillColor(black.withAlphaComponent(0.42).cgColor)
                ctx.fill(CGRect(x: r.minX, y: r.maxY - rim, width: s, height: rim))
            }
            if mask & 2 != 0 { // derecha
                Art.gradient(ctx, in: CGRect(x: r.maxX, y: r.minY, width: e, height: s),
                             colors: [black.withAlphaComponent(0.4), black.withAlphaComponent(0)], locations: [0, 1], vertical: false)
                ctx.setFillColor(black.withAlphaComponent(0.32).cgColor)
                ctx.fill(CGRect(x: r.maxX - rim, y: r.minY, width: rim, height: s))
            }
            if mask & 8 != 0 { // izquierda
                Art.gradient(ctx, in: CGRect(x: r.minX - e * 0.6, y: r.minY, width: e * 0.6, height: s),
                             colors: [black.withAlphaComponent(0), black.withAlphaComponent(0.22)], locations: [0, 1], vertical: false)
                ctx.setFillColor(black.withAlphaComponent(0.2).cgColor)
                ctx.fill(CGRect(x: r.minX, y: r.minY, width: rim * 0.8, height: s))
            }
            if mask & 1 != 0 { // arriba: canto iluminado
                ctx.setFillColor(UIColor.white.withAlphaComponent(0.3).cgColor)
                ctx.fill(CGRect(x: r.minX, y: r.minY, width: s, height: rim * 0.8))
                ctx.setFillColor(black.withAlphaComponent(0.35).cgColor)
                ctx.fill(CGRect(x: r.minX, y: r.minY - max(0.7, rim * 0.45), width: s, height: max(0.7, rim * 0.45)))
            }
        }
    }

    private static func fallbackBlock(kind: CellKind, size: CGSize) -> UIImage {
        let (r, g, b) = kind.rgb
        let base = UIColor(red: r, green: g, blue: b, alpha: 1)
        return Art.render(size) { ctx in
            let rect = CGRect(origin: .zero, size: size)
            ctx.setFillColor(base.cgColor)
            ctx.fill(rect)
            let bevel = max(1, size.width * 0.12)
            ctx.setFillColor(UIColor.white.withAlphaComponent(0.18).cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: size.width, height: bevel))
            ctx.setFillColor(UIColor.black.withAlphaComponent(0.22).cgColor)
            ctx.fill(CGRect(x: 0, y: size.height - bevel, width: size.width, height: bevel))
        }
    }

    private static func fallbackCrack(level: Int, size: CGSize) -> UIImage {
        Art.render(size) { ctx in
            ctx.setStrokeColor(UIColor.black.withAlphaComponent(0.55).cgColor)
            ctx.setLineWidth(max(1, size.width * 0.08))
            let w = size.width, h = size.height
            ctx.move(to: CGPoint(x: w * 0.2, y: h * 0.1))
            ctx.addLine(to: CGPoint(x: w * 0.45, y: h * 0.45))
            ctx.addLine(to: CGPoint(x: w * 0.35, y: h * 0.8))
            if level >= 2 {
                ctx.move(to: CGPoint(x: w * 0.45, y: h * 0.45))
                ctx.addLine(to: CGPoint(x: w * 0.85, y: h * 0.55))
            }
            if level >= 3 {
                ctx.move(to: CGPoint(x: w * 0.6, y: h * 0.1))
                ctx.addLine(to: CGPoint(x: w * 0.7, y: h * 0.9))
            }
            ctx.strokePath()
        }
    }
}

// MARK: - Escena

/// La obra: un corte del terreno que se excava arrastrando el dedo.
final class DigScene: SKScene {
    weak var game: GameState?

    // Capas (con ignoresSiblingOrder el orden lo da zPosition)
    private let skyLayer = SKNode()
    private let groundLayer = SKNode()
    private let gridLayer = SKNode()
    private let actorLayer = SKNode()
    private let fxLayer = SKNode()
    private let uiLayer = SKNode()
    private let cam = SKCameraNode()
    /// Capa fija a la pantalla (hija de la cámara): no se mueve si la cámara se desplaza o tiembla.
    private let screenLayer = SKNode()

    // Lote
    private var tiles: TileSet?
    private var cellNodes: [SKSpriteNode?] = []
    private var edgeNodes: [SKSpriteNode?] = []
    private var crackNodes: [SKSpriteNode?] = []
    private var grassTexture: SKTexture?
    private var grassStripWidth: CGFloat = 1
    private let grassHeight: CGFloat = 18
    private var cellSize: CGFloat = 12
    private var gridLeft: CGFloat = 0
    private var gridTop: CGFloat = 0
    private var surfaceY: CGFloat = 0
    private let margin: CGFloat = 30

    // Dónde están los paneles de SwiftUI (coordenadas de pantalla, y hacia abajo)
    private var hudTopEdge: CGFloat?
    private var hudBottomEdge: CGFloat?
    private var coinTargetScreen: CGPoint?
    private var builtTop: CGFloat = -1
    private var builtBottom: CGFloat = -1

    // Fondo
    private var clouds: [(node: SKSpriteNode, speed: CGFloat)] = []

    // Camión
    private let truck = SKNode()
    private var truckLoad = SKSpriteNode()
    private var truckWheels: [SKSpriteNode] = []
    private var truckDust: SKEmitterNode?
    private var fullBadge: SKNode?
    private var badgeShown = false
    private let truckScale: CGFloat = 0.74
    private var truckPark = CGPoint.zero
    private var truckAway = false
    private var tripFill: CGFloat?
    private var shownFill: CGFloat = 0
    private var bedHeights = (base: CGFloat(0), top: CGFloat(0))

    // Cursor
    private let cursor = SKNode()
    private let cursorRing = SKShapeNode()
    private let cursorTool = SKSpriteNode()
    private var shownToolIndex = -1

    // Obreros
    private var workerNodes: [SKSpriteNode] = []
    private var workerExtraLabel: SKLabelNode?
    private var shownWorkers = -1
    private var workerFastMode = false

    // Efectos
    private var hintNode: SKNode?
    private var comboLabel: SKLabelNode?
    private var comboBlocks = 0
    private var comboLevel = 0
    private var lastBreakTime: TimeInterval = 0
    private var liveEmitters = 0
    private var liveSprites = 0
    private var textures: [String: SKTexture] = [:]

    // Estado del loop
    private var touchPoint: CGPoint?
    private var lastDigTime: TimeInterval = 0
    private var lastWorkerTime: TimeInterval = 0
    private var lastHintTime: TimeInterval = 0
    private var lastUpdate: TimeInterval = 0
    private var startTime: TimeInterval = 0
    private var now: TimeInterval = 0
    private var remaining = 0
    private var total = 0
    private var builtObra = -1
    private var builtSize = CGSize.zero
    private var demoTouch = false

    override init(size: CGSize) {
        super.init(size: size)
        backgroundColor = Palette.skyMid
        anchorPoint = .zero
        skyLayer.zPosition = -100
        groundLayer.zPosition = -50
        gridLayer.zPosition = 0
        actorLayer.zPosition = 20
        fxLayer.zPosition = 50
        uiLayer.zPosition = 80
        for l in [skyLayer, groundLayer, gridLayer, actorLayer, fxLayer, uiLayer] { addChild(l) }
        addChild(cam)
        camera = cam
        screenLayer.zPosition = 90
        cam.addChild(screenLayer)

        cursorRing.strokeColor = UIColor(white: 1, alpha: 0.85)
        cursorRing.lineWidth = 2
        cursorRing.fillColor = UIColor(white: 1, alpha: 0.10)
        cursorRing.glowWidth = 0
        cursor.addChild(cursorRing)
        cursorTool.zPosition = 2
        cursor.addChild(cursorTool)
        cursor.alpha = 0
        uiLayer.addChild(cursor)
        cursorRing.run(.repeatForever(.rotate(byAngle: -.pi * 2, duration: 8)))

        actorLayer.addChild(truck)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) no se usa")
    }

    override func didMove(to view: SKView) {
        view.isMultipleTouchEnabled = false
        rebuild()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        if size != builtSize { rebuild() }
    }

    /// SwiftUI avisa dónde quedaron los paneles para acomodar el lote entre ellos.
    func setHUD(topEdge: CGFloat, bottomEdge: CGFloat, coin: CGPoint) {
        hudTopEdge = topEdge
        hudBottomEdge = bottomEdge
        coinTargetScreen = coin
    }

    // MARK: - Texturas sueltas

    private func tex(_ key: String, _ make: () -> UIImage) -> SKTexture {
        if let t = textures[key] { return t }
        let t = SKTexture(image: make())
        textures[key] = t
        return t
    }

    private func assetTex(_ name: String, size: CGSize, fallback: () -> UIImage) -> SKTexture {
        let key = "asset:" + name
        if let t = textures[key] { return t }
        let t = SKTexture(image: Art.image(name) ?? fallback())
        textures[key] = t
        return t
    }

    private func coinTexture() -> SKTexture {
        assetTex("icon_coin", size: CGSize(width: 64, height: 64)) {
            Art.render(CGSize(width: 32, height: 32)) { ctx in
                ctx.setFillColor(Palette.yellowDark.cgColor)
                ctx.fillEllipse(in: CGRect(x: 1, y: 1, width: 30, height: 30))
                ctx.setFillColor(Palette.gold.cgColor)
                ctx.fillEllipse(in: CGRect(x: 4, y: 3, width: 24, height: 24))
            }
        }
    }

    // MARK: - Armado

    func rebuild() {
        guard let game = game, size.width > 50, size.height > 50 else { return }
        if game.cellHP.count != game.gridCols * game.gridRows || game.cellHP.isEmpty {
            game.generateGrid()
        }
        builtSize = size
        builtObra = game.obraIndex
        builtTop = hudTopEdge ?? -1
        builtBottom = hudBottomEdge ?? -1
        startTime = now

        for l in [skyLayer, groundLayer, gridLayer, fxLayer, screenLayer] { l.removeAllChildren() }
        hintNode?.removeFromParent()
        hintNode = nil
        comboLabel?.removeFromParent()
        comboLabel = nil
        clouds = []
        cellNodes = []
        edgeNodes = []
        crackNodes = []
        liveEmitters = 0
        liveSprites = 0
        shownWorkers = -1
        cam.removeAllActions()
        cam.position = CGPoint(x: size.width / 2, y: size.height / 2)

        // --- Medidas
        let cols = game.gridCols
        let rows = game.gridRows
        let scale = max(view?.contentScaleFactor ?? 3, 1)
        let topEdge = hudTopEdge ?? 170
        let bottomEdge = hudBottomEdge ?? (size.height - 190)
        let skyBand: CGFloat = max(78, min(96, size.height * 0.1))
        surfaceY = (size.height - topEdge - skyBand).rounded()
        let bottomLimit = size.height - bottomEdge + 10
        let availW = size.width - 20
        let availH = max(100, surfaceY - bottomLimit)
        var cell = min(availW / CGFloat(cols), availH / CGFloat(rows))
        cell = max(4, floor(cell * scale) / scale)
        cellSize = cell
        let gridW = cell * CGFloat(cols)
        let gridH = cell * CGFloat(rows)
        gridLeft = floor((size.width - gridW) / 2 * scale) / scale
        gridTop = surfaceY

        if tiles?.cell != cell { tiles = TileSet(cell: cell) }
        guard let tiles = tiles else { return }

        buildSky()
        buildGround(gridW: gridW, gridH: gridH)

        // --- Bloques
        total = cols * rows
        remaining = 0
        cellNodes = Array(repeating: nil, count: total)
        edgeNodes = Array(repeating: nil, count: total)
        crackNodes = Array(repeating: nil, count: total)
        for i in 0..<total where game.cellHP[i] > 0 {
            remaining += 1
            let k = kind(i, game)
            let node = SKSpriteNode(texture: tiles.block(k, index: i), size: CGSize(width: cell, height: cell))
            node.position = center(of: i, cols: cols)
            let depth = CGFloat(i / cols) / CGFloat(max(rows - 1, 1))
            node.color = .black
            node.colorBlendFactor = k == .tesoro ? depth * 0.12 : depth * 0.34
            gridLayer.addChild(node)
            cellNodes[i] = node
            if i < cols { addGrass(to: node, column: i) }
            if k == .tesoro { addGlint(to: node) }
        }
        for i in 0..<total where cellNodes[i] != nil {
            refreshEdge(i, game: game)
            refreshCrack(i, game: game)
        }

        buildTruck()
        refreshCursor()
        updateWorkers()
        updateProgress()

        if game.totalEarned == 0 && game.load == 0 && game.demoMode != "partida" {
            showHint()
        }
        demoTouch = game.demoMode == "partida"
    }

    private func center(of i: Int, cols: Int) -> CGPoint {
        let r = i / cols
        let c = i % cols
        return CGPoint(x: gridLeft + (CGFloat(c) + 0.5) * cellSize,
                       y: gridTop - (CGFloat(r) + 0.5) * cellSize)
    }

    private func kind(_ i: Int, _ game: GameState) -> CellKind {
        CellKind(rawValue: game.cellKind[i]) ?? .tierra
    }

    // MARK: Cielo y fondo

    private func buildSky() {
        let w = size.width + 2 * margin
        let skyBottom = surfaceY - 30
        let skyH = size.height + margin - skyBottom
        let gradTex = tex("sky") {
            Art.render(CGSize(width: 4, height: 256)) { ctx in
                Art.gradient(ctx, in: CGRect(x: 0, y: 0, width: 4, height: 256),
                             colors: [Palette.skyTop, Palette.skyMid, Palette.skyHorizon],
                             locations: [0, 0.55, 1])
            }
        }
        let sky = SKSpriteNode(texture: gradTex, size: CGSize(width: w, height: skyH))
        sky.anchorPoint = .zero
        sky.position = CGPoint(x: -margin, y: skyBottom)
        skyLayer.addChild(sky)

        // Resplandor del sol
        let glow = SKSpriteNode(texture: tex("glow") { Art.softCircle(128) })
        glow.size = CGSize(width: 260, height: 260)
        glow.alpha = 0.55
        glow.position = CGPoint(x: size.width * 0.82, y: surfaceY + 120)
        glow.zPosition = 1
        skyLayer.addChild(glow)

        // Nubes que se desplazan
        var rng = SeededRNG(seed: 42)
        for k in 0..<5 {
            let name = "cloud_\(k % 3 + 1)"
            let t = assetTex(name, size: CGSize(width: 120, height: 60)) {
                Art.render(CGSize(width: 120, height: 60)) { ctx in
                    ctx.setFillColor(UIColor.white.cgColor)
                    ctx.fillEllipse(in: CGRect(x: 10, y: 25, width: 100, height: 30))
                    ctx.fillEllipse(in: CGRect(x: 30, y: 8, width: 50, height: 40))
                    ctx.fillEllipse(in: CGRect(x: 60, y: 16, width: 40, height: 32))
                }
            }
            let sc = CGFloat.random(in: 0.55...1.0, using: &rng)
            let c = SKSpriteNode(texture: t, size: CGSize(width: 120 * sc, height: 60 * sc))
            let minY = surfaceY + 30
            let maxY = max(minY + 10, size.height - 30)
            c.position = CGPoint(x: CGFloat.random(in: 0...size.width, using: &rng),
                                 y: CGFloat.random(in: minY...maxY, using: &rng))
            c.alpha = 0.95
            c.zPosition = 2 + CGFloat(k) * 0.1
            skyLayer.addChild(c)
            clouds.append((c, 5 + 9 * sc))
        }

        // Siluetas de Funes (lejos y cerca)
        addSkyline("skyline_far", tile: CGSize(width: 600, height: 120), height: 92, y: surfaceY - 6,
                   z: 5, tint: Palette.skyMid, blend: 0.25)
        addSkyline("skyline_near", tile: CGSize(width: 600, height: 90), height: 64, y: surfaceY - 6,
                   z: 6, tint: .clear, blend: 0)
    }

    private func addSkyline(_ name: String, tile: CGSize, height: CGFloat, y: CGFloat,
                            z: CGFloat, tint: UIColor, blend: CGFloat) {
        guard let img = Art.image(name) else { return }
        let w = size.width + 2 * margin
        let tileW = tile.width * height / tile.height
        let offset = name == "skyline_near" ? -tileW * 0.37 : 0
        let strip = Art.render(CGSize(width: w, height: height)) { ctx in
            Art.tile(img, in: CGRect(x: offset, y: 0, width: w - offset, height: height),
                     tile: CGSize(width: tileW, height: height), ctx: ctx)
        }
        let s = SKSpriteNode(texture: SKTexture(image: strip), size: CGSize(width: w, height: height))
        s.anchorPoint = .zero
        s.position = CGPoint(x: -margin, y: y)
        s.zPosition = z
        if blend > 0 {
            s.color = tint
            s.colorBlendFactor = blend
        }
        skyLayer.addChild(s)
    }

    private func buildGround(gridW: CGFloat, gridH: CGFloat) {
        let w = size.width + 2 * margin
        let h = surfaceY + margin
        let grid = CGRect(x: gridLeft + margin, y: 0, width: gridW, height: gridH)
        let soil = Art.image("soil_side")
        let hole = Art.image("hole_bg")
        let img = Art.render(CGSize(width: w, height: h), opaque: true) { ctx in
            let all = CGRect(x: 0, y: 0, width: w, height: h)
            if let soil = soil {
                Art.tile(soil, in: all, tile: CGSize(width: 128, height: 128), ctx: ctx)
            } else {
                ctx.setFillColor(UIColor(hex: 0x6E4526).cgColor)
                ctx.fill(all)
            }
            Art.gradient(ctx, in: all, colors: [UIColor.black.withAlphaComponent(0.05), UIColor.black.withAlphaComponent(0.45)],
                         locations: [0, 1])
            // El pozo
            if let hole = hole {
                Art.tile(hole, in: grid, tile: CGSize(width: 128, height: 128), ctx: ctx)
            } else {
                ctx.setFillColor(UIColor(hex: 0x2A1A10).cgColor)
                ctx.fill(grid)
            }
            Art.gradient(ctx, in: grid, colors: [UIColor.black.withAlphaComponent(0.12), UIColor.black.withAlphaComponent(0.6)],
                         locations: [0, 1])
            let band = min(16, gridW * 0.06)
            let dark = UIColor.black.withAlphaComponent(0.5)
            let none = UIColor.black.withAlphaComponent(0)
            Art.gradient(ctx, in: CGRect(x: grid.minX, y: grid.minY, width: band, height: grid.height),
                         colors: [dark, none], locations: [0, 1], vertical: false)
            Art.gradient(ctx, in: CGRect(x: grid.maxX - band, y: grid.minY, width: band, height: grid.height),
                         colors: [none, dark], locations: [0, 1], vertical: false)
            Art.gradient(ctx, in: CGRect(x: grid.minX, y: grid.maxY - band, width: grid.width, height: band),
                         colors: [none, dark], locations: [0, 1])
            // Borde del corte
            ctx.setStrokeColor(UIColor(hex: 0x1C0E06, alpha: 0.85).cgColor)
            ctx.setLineWidth(2.5)
            ctx.move(to: CGPoint(x: grid.minX - 1, y: 0))
            ctx.addLine(to: CGPoint(x: grid.minX - 1, y: grid.maxY + 1))
            ctx.addLine(to: CGPoint(x: grid.maxX + 1, y: grid.maxY + 1))
            ctx.addLine(to: CGPoint(x: grid.maxX + 1, y: 0))
            ctx.strokePath()
            ctx.setStrokeColor(UIColor(hex: 0xC8935A, alpha: 0.35).cgColor)
            ctx.setLineWidth(1.5)
            ctx.move(to: CGPoint(x: grid.minX - 3, y: 0))
            ctx.addLine(to: CGPoint(x: grid.minX - 3, y: grid.maxY + 3))
            ctx.addLine(to: CGPoint(x: grid.maxX + 3, y: grid.maxY + 3))
            ctx.addLine(to: CGPoint(x: grid.maxX + 3, y: 0))
            ctx.strokePath()
        }
        let ground = SKSpriteNode(texture: SKTexture(image: img), size: CGSize(width: w, height: h))
        ground.anchorPoint = CGPoint(x: 0, y: 1)
        ground.position = CGPoint(x: -margin, y: surfaceY)
        groundLayer.addChild(ground)

        // Pasto: una tira continua; a los costados del lote va fija y sobre el lote cada columna
        // es parte de su bloque de arriba (desaparece al cavarlo).
        grassStripWidth = w
        if let g = Art.image("grass_top") {
            let tileW = 128 * grassHeight / 20
            let strip = Art.render(CGSize(width: w, height: grassHeight)) { ctx in
                Art.tile(g, in: CGRect(x: 0, y: 0, width: w, height: grassHeight),
                         tile: CGSize(width: tileW, height: grassHeight), ctx: ctx)
            }
            grassTexture = SKTexture(image: strip)
        } else {
            grassTexture = SKTexture(image: Art.render(CGSize(width: 8, height: grassHeight)) { ctx in
                ctx.setFillColor(UIColor(hex: 0x5DB233).cgColor)
                ctx.fill(CGRect(x: 0, y: grassHeight * 0.4, width: 8, height: grassHeight * 0.6))
            })
        }
        guard let gt = grassTexture else { return }
        let leftW = gridLeft + margin
        let rightX = gridLeft + gridW
        let rightW = size.width + margin - rightX
        let grassY = surfaceY - grassHeight * 0.4
        if leftW > 0 {
            let s = SKSpriteNode(texture: SKTexture(rect: CGRect(x: 0, y: 0, width: leftW / w, height: 1), in: gt),
                                 size: CGSize(width: leftW, height: grassHeight))
            s.anchorPoint = .zero
            s.position = CGPoint(x: -margin, y: grassY)
            s.zPosition = 5
            groundLayer.addChild(s)
        }
        if rightW > 0 {
            let s = SKSpriteNode(texture: SKTexture(rect: CGRect(x: (rightX + margin) / w, y: 0, width: rightW / w, height: 1), in: gt),
                                 size: CGSize(width: rightW, height: grassHeight))
            s.anchorPoint = .zero
            s.position = CGPoint(x: rightX, y: grassY)
            s.zPosition = 5
            groundLayer.addChild(s)
        }
    }

    private func addGrass(to node: SKSpriteNode, column c: Int) {
        guard let gt = grassTexture else { return }
        let x0 = gridLeft + CGFloat(c) * cellSize + margin
        let rect = CGRect(x: x0 / grassStripWidth, y: 0, width: cellSize / grassStripWidth, height: 1)
        let g = SKSpriteNode(texture: SKTexture(rect: rect, in: gt), size: CGSize(width: cellSize, height: grassHeight))
        let bottom = surfaceY - grassHeight * 0.4
        g.position = CGPoint(x: 0, y: bottom + grassHeight / 2 - node.position.y)
        g.zPosition = 3
        node.addChild(g)
    }

    private func addGlint(to node: SKSpriteNode) {
        let s = SKSpriteNode(texture: tex("star") { Art.star(32) })
        s.size = CGSize(width: cellSize * 1.1, height: cellSize * 1.1)
        s.position = CGPoint(x: cellSize * 0.2, y: cellSize * 0.2)
        s.zPosition = 4
        s.setScale(0)
        s.blendMode = .add
        node.addChild(s)
        s.run(.repeatForever(.sequence([
            .wait(forDuration: 1.2, withRange: 2),
            .group([
                .sequence([.scale(to: 1, duration: 0.25), .scale(to: 0, duration: 0.35)]),
                .rotate(byAngle: .pi / 2, duration: 0.6),
            ]),
        ])))
    }

    // MARK: Bordes y grietas

    private func edgeMask(_ i: Int, _ game: GameState) -> Int {
        let cols = game.gridCols
        let r = i / cols, c = i % cols
        var m = 0
        if r > 0 && game.cellHP[i - cols] == 0 { m |= 1 }
        if c < cols - 1 && game.cellHP[i + 1] == 0 { m |= 2 }
        if r < game.gridRows - 1 && game.cellHP[i + cols] == 0 { m |= 4 }
        if c > 0 && game.cellHP[i - 1] == 0 { m |= 8 }
        return m
    }

    private func refreshEdge(_ i: Int, game: GameState) {
        guard let node = cellNodes[i], let tiles = tiles else { return }
        let m = edgeMask(i, game)
        if let t = tiles.edge(m) {
            let e: SKSpriteNode
            if let existing = edgeNodes[i] {
                e = existing
                e.texture = t
            } else {
                let side = cellSize * (1 + 2 * tiles.edgeExt)
                e = SKSpriteNode(texture: t, size: CGSize(width: side, height: side))
                e.zPosition = 1
                node.addChild(e)
                edgeNodes[i] = e
            }
        } else if let e = edgeNodes[i] {
            e.removeFromParent()
            edgeNodes[i] = nil
        }
    }

    private func refreshNeighbors(_ i: Int, game: GameState) {
        let cols = game.gridCols
        let r = i / cols, c = i % cols
        if r > 0 { refreshEdge(i - cols, game: game) }
        if r < game.gridRows - 1 { refreshEdge(i + cols, game: game) }
        if c > 0 { refreshEdge(i - 1, game: game) }
        if c < cols - 1 { refreshEdge(i + 1, game: game) }
    }

    private func refreshCrack(_ i: Int, game: GameState) {
        guard let node = cellNodes[i], let tiles = tiles else { return }
        let maxHP = kind(i, game).maxHP
        let hp = game.cellHP[i]
        let damage = 1 - CGFloat(hp) / CGFloat(maxHP)
        guard damage > 0.01 else { return }
        let level = damage > 0.66 ? 2 : (damage > 0.33 ? 1 : 0)
        let t = tiles.cracks[level]
        if let c = crackNodes[i] {
            c.texture = t
        } else {
            let c = SKSpriteNode(texture: t, size: CGSize(width: cellSize, height: cellSize))
            c.zPosition = 2
            node.addChild(c)
            crackNodes[i] = c
        }
    }

    // MARK: Camión

    private func buildTruck() {
        truck.removeAllChildren()
        truck.removeAllActions()
        truckWheels = []
        truckAway = false
        tripFill = nil
        game?.truckAway = false

        let bodyTex = assetTex("truck_body", size: CGSize(width: 150, height: 80)) {
            Art.render(CGSize(width: 150, height: 80)) { ctx in
                ctx.setFillColor(Palette.yellow.cgColor)
                ctx.fill(CGRect(x: 4, y: 22, width: 100, height: 38))
                ctx.fill(CGRect(x: 108, y: 10, width: 38, height: 50))
                ctx.setFillColor(UIColor(hex: 0xBFE6FF).cgColor)
                ctx.fill(CGRect(x: 118, y: 16, width: 22, height: 16))
            }
        }
        let body = SKSpriteNode(texture: bodyTex, size: CGSize(width: 150, height: 80))
        body.anchorPoint = .zero
        body.position = CGPoint(x: -75, y: 0)
        body.zPosition = 1
        truck.addChild(body)

        // Carga (montaña de tierra que crece desde abajo)
        let loadTex = assetTex("truck_load", size: CGSize(width: 120, height: 36)) {
            Art.render(CGSize(width: 120, height: 36)) { ctx in
                ctx.setFillColor(UIColor(hex: 0x7A4E2A).cgColor)
                ctx.fillEllipse(in: CGRect(x: 0, y: 4, width: 120, height: 64))
            }
        }
        // La caja va de x≈2 a x≈123 pt y su borde superior está a ≈65 pt del piso del sprite
        truckLoad = SKSpriteNode(texture: loadTex, size: CGSize(width: 114, height: 38))
        truckLoad.anchorPoint = CGPoint(x: 0.5, y: 0)
        bedHeights = (base: 60, top: 0)
        truckLoad.position = CGPoint(x: -75 + 63, y: bedHeights.base)
        truckLoad.zPosition = 0
        truckLoad.yScale = 0.001
        shownFill = 0
        truck.addChild(truckLoad)

        let wheelTex = assetTex("truck_wheel", size: CGSize(width: 26, height: 26)) {
            Art.render(CGSize(width: 26, height: 26)) { ctx in
                ctx.setFillColor(UIColor(white: 0.12, alpha: 1).cgColor)
                ctx.fillEllipse(in: CGRect(x: 0, y: 0, width: 26, height: 26))
                ctx.setFillColor(UIColor(white: 0.6, alpha: 1).cgColor)
                ctx.fillEllipse(in: CGRect(x: 8, y: 8, width: 10, height: 10))
                ctx.fill(CGRect(x: 12, y: 2, width: 2, height: 6))
            }
        }
        for x in [30.0, 62.0, 122.0] {
            let w = SKSpriteNode(texture: wheelTex, size: CGSize(width: 26, height: 26))
            w.position = CGPoint(x: -75 + CGFloat(x), y: 12)
            w.zPosition = 2
            truck.addChild(w)
            truckWheels.append(w)
        }

        let shadow = SKSpriteNode(texture: tex("glow") { Art.softCircle(128) })
        shadow.color = .black
        shadow.colorBlendFactor = 1
        shadow.alpha = 0.45
        shadow.size = CGSize(width: 170, height: 18)
        shadow.position = CGPoint(x: 0, y: 0)
        shadow.zPosition = -1
        truck.addChild(shadow)

        // Polvo del escape/ruedas al arrancar
        let dust = makeEmitter(.puff)
        dust.particleBirthRate = 0
        dust.numParticlesToEmit = 0
        dust.position = CGPoint(x: -80, y: 6)
        dust.emissionAngle = .pi * 0.85
        dust.emissionAngleRange = 0.6
        dust.particleSpeed = 60
        dust.yAcceleration = 30
        dust.particleColor = UIColor(hex: 0xD9B98C)
        dust.particleScale = 0.5
        dust.particleScaleSpeed = 1.2
        dust.particleAlpha = 0.7
        dust.particleAlphaSpeed = -0.9
        dust.particleLifetime = 0.9
        dust.zPosition = 3
        dust.targetNode = fxLayer
        truck.addChild(dust)
        truckDust = dust

        // Cartelito "¡LLENO!" arriba del camión
        let badge = SKNode()
        let label = SKLabelNode()
        label.attributedText = GameFont.outlined("¡LLENO! TOCÁ", size: 15, color: .white)
        label.verticalAlignmentMode = .center
        let bg = SKShapeNode(rectOf: CGSize(width: label.frame.width + 18, height: 26), cornerRadius: 13)
        bg.fillColor = Palette.red
        bg.strokeColor = Palette.redDark
        bg.lineWidth = 2.5
        badge.addChild(bg)
        badge.addChild(label)
        badge.setScale(1 / truckScale)
        badge.position = CGPoint(x: 0, y: 108)
        badge.zPosition = 5
        badge.alpha = 0
        badge.run(.repeatForever(.sequence([
            .moveBy(x: 0, y: 6, duration: 0.35),
            .moveBy(x: 0, y: -6, duration: 0.35),
        ])))
        truck.addChild(badge)
        fullBadge = badge
        badgeShown = false

        truck.setScale(truckScale)
        truckPark = CGPoint(x: size.width - 10 - 75 * truckScale, y: surfaceY - 3)
        truck.position = truckPark
        truck.zPosition = 0
    }

    private func setWheelsSpinning(_ dir: CGFloat) {
        for w in truckWheels {
            w.removeAction(forKey: "spin")
            if dir != 0 {
                w.run(.repeatForever(.rotate(byAngle: -dir * .pi * 2, duration: 0.35)), withKey: "spin")
            }
        }
    }

    // MARK: Cursor

    private func refreshCursor() {
        guard let game = game else { return }
        shownToolIndex = game.toolIndex
        let r = game.tool.radius + cellSize * 0.35
        let circle = CGPath(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2), transform: nil)
        cursorRing.path = circle.copy(dashingWithPhase: 0, lengths: [6, 4])
        let t = assetTex(game.tool.image, size: CGSize(width: 96, height: 96)) {
            Art.symbol("hammer.fill", size: 40, color: Palette.yellow) ?? Art.softCircle(32)
        }
        cursorTool.texture = t
        let side: CGFloat = 58
        cursorTool.size = CGSize(width: side, height: side)
        cursorTool.anchorPoint = CGPoint(x: 0.3, y: 0.3)
        cursorTool.position = CGPoint(x: r * 0.55 + 8, y: r * 0.55 + 8)
    }

    private func swingTool() {
        guard cursorTool.action(forKey: "swing") == nil else { return }
        let down = SKAction.rotate(toAngle: -0.55, duration: 0.06)
        down.timingMode = .easeIn
        let up = SKAction.rotate(toAngle: 0.12, duration: 0.09)
        up.timingMode = .easeOut
        cursorTool.run(.sequence([down, up, .rotate(toAngle: 0, duration: 0.05)]), withKey: "swing")
    }

    // MARK: Obreros

    private func updateWorkers() {
        guard let game = game else { return }
        let fast = game.coffeeActive
        if fast != workerFastMode {
            workerFastMode = fast
            for w in workerNodes { w.speed = fast ? 2.4 : 1 }
        }
        guard game.workers != shownWorkers else { return }
        shownWorkers = game.workers
        workerNodes.forEach { $0.removeFromParent() }
        workerNodes = []
        workerExtraLabel?.removeFromParent()
        workerExtraLabel = nil
        let visible = min(game.workers, 5)
        guard visible > 0 else { return }
        let idle = assetTex("worker_idle", size: CGSize(width: 40, height: 56)) {
            Art.render(CGSize(width: 40, height: 56)) { ctx in
                ctx.setFillColor(Palette.orange.cgColor)
                ctx.fill(CGRect(x: 12, y: 18, width: 16, height: 22))
                ctx.setFillColor(Palette.yellow.cgColor)
                ctx.fillEllipse(in: CGRect(x: 12, y: 2, width: 16, height: 14))
                ctx.setFillColor(UIColor(hex: 0x2E4A7A).cgColor)
                ctx.fill(CGRect(x: 13, y: 40, width: 14, height: 16))
            }
        }
        var dig1 = idle
        var dig2 = idle
        if Art.image("worker_dig1") != nil {
            dig1 = assetTex("worker_dig1", size: .zero, fallback: { UIImage() })
        }
        if Art.image("worker_dig2") != nil {
            dig2 = assetTex("worker_dig2", size: .zero, fallback: { UIImage() })
        }
        let shadowTex = tex("glow") { Art.softCircle(128) }
        let wSize = CGSize(width: 34, height: 47.6)
        for i in 0..<visible {
            let w = SKSpriteNode(texture: idle, size: wSize)
            w.anchorPoint = CGPoint(x: 0.5, y: 0)
            w.position = CGPoint(x: 22 + CGFloat(i) * 27, y: surfaceY - 3)
            w.zPosition = CGFloat(i) * 0.01
            w.speed = workerFastMode ? 2.4 : 1
            let sh = SKSpriteNode(texture: shadowTex, size: CGSize(width: 30, height: 7))
            sh.color = .black
            sh.colorBlendFactor = 1
            sh.alpha = 0.4
            sh.zPosition = -0.5
            sh.position = CGPoint(x: 0, y: 1)
            w.addChild(sh)
            actorLayer.addChild(w)
            workerNodes.append(w)
            let anim = SKAction.animate(with: [dig1, dig2, dig1, dig2, idle], timePerFrame: 0.14, resize: false, restore: false)
            w.run(.sequence([
                .wait(forDuration: Double(i) * 0.23),
                .repeatForever(.sequence([anim, .wait(forDuration: 0.35, withRange: 0.4)])),
            ]))
        }
        if game.workers > visible {
            let l = SKLabelNode()
            l.attributedText = GameFont.outlined("x\(game.workers)", size: 16, color: Palette.yellow)
            l.verticalAlignmentMode = .bottom
            l.horizontalAlignmentMode = .left
            l.position = CGPoint(x: 22 + CGFloat(visible) * 27 - 8, y: surfaceY + 30)
            l.zPosition = 1
            actorLayer.addChild(l)
            workerExtraLabel = l
        }
    }

    // MARK: - Loop

    override func update(_ currentTime: TimeInterval) {
        let dt = lastUpdate == 0 ? 0 : min(0.1, currentTime - lastUpdate)
        lastUpdate = currentTime
        now = currentTime
        guard let game = game else { return }

        let topChanged = abs((hudTopEdge ?? -1) - builtTop) > 1.5
        let bottomChanged = abs((hudBottomEdge ?? -1) - builtBottom) > 1.5
        if builtObra != game.obraIndex || game.cellHP.count != cellNodes.count || topChanged || bottomChanged {
            rebuild()
            return
        }
        if startTime == 0 { startTime = currentTime }
        if shownToolIndex != game.toolIndex { refreshCursor() }
        updateWorkers()

        // Nubes
        for c in clouds {
            c.node.position.x += c.speed * CGFloat(dt)
            if c.node.position.x - c.node.size.width / 2 > size.width + 20 {
                c.node.position.x = -c.node.size.width / 2 - 20
            }
        }

        // Toque simulado para las capturas del modo demo
        if demoTouch {
            let t = currentTime - startTime
            if t > 2.2 {
                let cols = CGFloat(game.gridCols)
                let x = gridLeft + cols * cellSize * (0.5 + 0.2 * CGFloat(sin(t * 2.2)))
                let y = gridTop - CGFloat(game.gridRows) * cellSize * 0.5
                let p = CGPoint(x: x, y: y)
                if touchPoint == nil {
                    cursor.removeAllActions()
                    cursor.alpha = 1
                    lastDigTime = 0
                }
                touchPoint = p
                cursor.position = p
            }
        }

        if let p = touchPoint, currentTime - lastDigTime >= game.digInterval {
            lastDigTime = currentTime
            dig(at: p)
        }
        if game.workers > 0, currentTime - lastWorkerTime >= game.workerInterval {
            lastWorkerTime = currentTime
            workersDig()
        }

        // Carga del camión
        let target = tripFill ?? CGFloat(min(1, Double(game.load) / Double(max(game.capacity, 1))))
        if abs(shownFill - target) > 0.002 {
            shownFill += (target - shownFill) * min(1, CGFloat(dt) * 10)
            truckLoad.yScale = max(0.001, shownFill)
        }
        let showBadge = game.isFull && !truckAway
        if let b = fullBadge, badgeShown != showBadge {
            badgeShown = showBadge
            b.removeAction(forKey: "fade")
            b.run(showBadge ? .fadeIn(withDuration: 0.15) : .fadeOut(withDuration: 0.15), withKey: "fade")
        }

        // Fin del combo
        if comboLevel > 0 && currentTime - lastBreakTime > 1.0 {
            comboLevel = 0
            comboBlocks = 0
            if let l = comboLabel {
                l.run(.sequence([.group([.fadeOut(withDuration: 0.25), .scale(to: 0.6, duration: 0.25)]), .removeFromParent()]))
                comboLabel = nil
            }
        }
    }

    // MARK: - Toques

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touches.first else { return }
        demoTouch = false
        let p = t.location(in: self)
        if truck.calculateAccumulatedFrame().insetBy(dx: -14, dy: -14).contains(p) {
            sellLoad()
            return
        }
        touchPoint = p
        lastDigTime = 0
        cursor.position = p
        cursor.removeAllActions()
        cursor.setScale(0.7)
        cursor.run(.group([.fadeIn(withDuration: 0.08), .scale(to: 1, duration: 0.12)]))
        hideHint()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard touchPoint != nil, let t = touches.first else { return }
        let p = t.location(in: self)
        touchPoint = p
        cursor.position = p
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { endTouch() }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { endTouch() }

    private func endTouch() {
        touchPoint = nil
        cursor.removeAllActions()
        cursor.run(.fadeOut(withDuration: 0.15))
    }

    // MARK: - Excavar

    private func isExposed(_ i: Int, _ game: GameState) -> Bool {
        let cols = game.gridCols
        let r = i / cols
        let c = i % cols
        if r == 0 { return true }
        if game.cellHP[i - cols] == 0 { return true }
        if c > 0 && game.cellHP[i - 1] == 0 { return true }
        if c < cols - 1 && game.cellHP[i + 1] == 0 { return true }
        if r < game.gridRows - 1 && game.cellHP[i + cols] == 0 { return true }
        return false
    }

    private func dig(at p: CGPoint) {
        guard let game = game else { return }
        if game.isFull { showFullHint(); return }
        swingTool()

        let radius = game.tool.radius
        let reach = radius + cellSize * 0.35
        let cols = game.gridCols
        let rows = game.gridRows
        let cMin = max(0, Int(floor((p.x - reach - gridLeft) / cellSize)))
        let cMax = min(cols - 1, Int(floor((p.x + reach - gridLeft) / cellSize)))
        let rMin = max(0, Int(floor((gridTop - (p.y + reach)) / cellSize)))
        let rMax = min(rows - 1, Int(floor((gridTop - (p.y - reach)) / cellSize)))
        guard cMin <= cMax, rMin <= rMax else { return }

        var broken: [Int: Int] = [:]   // tipo -> cantidad
        var brokenAt: [Int: CGPoint] = [:]
        var hitStone = false
        var hitHard = false
        var broke = 0
        var treasure: CGPoint?
        outer: for r in rMin...rMax {
            for c in cMin...cMax {
                let i = r * cols + c
                guard game.cellHP[i] > 0, let node = cellNodes[i] else { continue }
                let dx = node.position.x - p.x
                let dy = node.position.y - p.y
                if dx * dx + dy * dy > reach * reach { continue }
                if !isExposed(i, game) { continue }
                if game.isFull { break outer }

                let k = kind(i, game)
                game.cellHP[i] -= game.tool.power
                if game.cellHP[i] <= 0 {
                    game.cellHP[i] = 0
                    breakCell(i, node: node, game: game)
                    game.addLoad(value: k.value)
                    broke += 1
                    broken[k.rawValue, default: 0] += 1
                    brokenAt[k.rawValue] = node.position
                    if k == .tesoro { treasure = node.position }
                } else {
                    hitHard = true
                    if k == .piedra { hitStone = true }
                    refreshCrack(i, game: game)
                    node.run(Self.wiggle)
                }
            }
        }

        if broke > 0 {
            Haptics.tap()
            for (raw, n) in broken {
                let k = CellKind(rawValue: raw) ?? .tierra
                burstDirt(at: brokenAt[raw] ?? p, kind: k, count: min(26, 5 + n * 3), spread: reach * 0.6)
            }
            if broken[CellKind.piedra.rawValue] != nil { shakeCamera(2.2) }
            registerCombo(broke, at: p)
            updateProgress()
        } else if hitHard {
            Haptics.hit(hitStone ? 0.8 : 0.5)
            if hitStone {
                burstSparks(at: p)
                shakeCamera(1.6)
            } else {
                burstDirt(at: p, kind: .tosca, count: 4, spread: reach * 0.4)
            }
        }
        if let t = treasure {
            Haptics.success()
            burstGold(at: t)
            shakeCamera(4)
            floatText("¡TESORO!", at: CGPoint(x: t.x, y: t.y + 20), color: Palette.gold, size: 26)
        }
        if game.isFull { showFullHint() }
    }

    private static let wiggle = SKAction.sequence([
        .moveBy(x: 1.2, y: 0, duration: 0.03),
        .moveBy(x: -2.4, y: 0, duration: 0.03),
        .moveBy(x: 1.2, y: 0, duration: 0.03),
    ])

    private func breakCell(_ i: Int, node: SKSpriteNode, game: GameState) {
        cellNodes[i] = nil
        edgeNodes[i] = nil
        crackNodes[i] = nil
        remaining -= 1
        node.removeAllActions()
        node.zPosition = 5
        node.run(.sequence([
            .group([.scale(to: 0.15, duration: 0.14), .fadeOut(withDuration: 0.14),
                    .rotate(byAngle: CGFloat.random(in: -1...1), duration: 0.14)]),
            .removeFromParent(),
        ]))
        refreshNeighbors(i, game: game)
    }

    private func registerCombo(_ broke: Int, at p: CGPoint) {
        if now - lastBreakTime > 1.0 { comboBlocks = 0 }
        lastBreakTime = now
        comboBlocks += broke
        let level = min(9, 1 + comboBlocks / 18)
        guard level > comboLevel else { return }
        comboLevel = level
        guard level >= 2 else { return }
        let colors: [UIColor] = [Palette.yellow, Palette.orange, Palette.red, Palette.purple]
        let color = colors[min(level - 2, colors.count - 1)]
        let l: SKLabelNode
        if let existing = comboLabel {
            l = existing
        } else {
            l = SKLabelNode()
            l.verticalAlignmentMode = .center
            l.position = toScreenLayer(CGPoint(x: size.width * 0.5, y: surfaceY + 38))
            l.zPosition = 10
            screenLayer.addChild(l)
            comboLabel = l
        }
        l.attributedText = GameFont.outlined("COMBO x\(level)", size: 30, color: color, width: -8)
        l.removeAllActions()
        l.alpha = 1
        l.setScale(0.4)
        l.zRotation = -0.15
        l.run(.group([
            .sequence([.scale(to: 1.3, duration: 0.1), .scale(to: 1.0, duration: 0.12)]),
            .sequence([.rotate(toAngle: 0.08, duration: 0.1), .rotate(toAngle: 0, duration: 0.12)]),
        ]))
        Haptics.hit(0.4)
    }

    private func workersDig() {
        guard let game = game, remaining > 0 else { return }
        // Cada obrero da dos golpes (las celdas son la mitad de grandes que antes)
        let n = min(game.workers * 2, 30)
        var raw = 0.0
        var lastPos: CGPoint?
        var tossed = 0
        for _ in 0..<n {
            for _ in 0..<30 {
                let i = Int.random(in: 0..<game.cellHP.count)
                guard game.cellHP[i] > 0, let node = cellNodes[i], isExposed(i, game) else { continue }
                let k = kind(i, game)
                game.cellHP[i] -= 1
                if game.cellHP[i] <= 0 {
                    game.cellHP[i] = 0
                    let pos = node.position
                    breakCell(i, node: node, game: game)
                    raw += k.value
                    if tossed < 3 {
                        tossed += 1
                        tossClod(from: pos, kind: k)
                    }
                } else {
                    refreshCrack(i, game: game)
                    node.run(Self.wiggle)
                }
                lastPos = node.position
                break
            }
        }
        if raw > 0 {
            let scale = Double(game.workers * 2) / Double(n)
            let amount = game.earnFromWorkers(raw: raw * scale)
            if let p = lastPos {
                floatText("+" + Fmt.money(amount), at: p, color: Palette.cream, size: 15)
            }
            updateProgress()
        }
    }

    private func updateProgress() {
        guard let game = game, total > 0 else { return }
        let p = 1 - Double(remaining) / Double(total)
        if abs(game.progress - p) > 0.0005 { game.progress = p }
        if p >= GameState.goal && !game.completedCurrent { game.completeObra() }
    }

    // MARK: - Vender

    func sellLoad() {
        guard let game = game else { return }
        if truckAway {
            floatText("¡El camión está en viaje!", at: CGPoint(x: size.width / 2, y: surfaceY + 40),
                      color: Palette.cream, size: 18)
            Haptics.error()
            return
        }
        guard game.load > 0 else {
            floatText("Carretilla vacía", at: CGPoint(x: truckPark.x - 20, y: truckPark.y + 74),
                      color: Palette.cream, size: 17)
            Haptics.error()
            truck.run(.sequence([.moveBy(x: -4, y: 0, duration: 0.05), .moveBy(x: 8, y: 0, duration: 0.07),
                                 .moveBy(x: -4, y: 0, duration: 0.05)]))
            return
        }
        let fill = CGFloat(min(1, Double(game.load) / Double(max(game.capacity, 1))))
        let amount = game.sell()
        Haptics.success()
        tripFill = max(fill, 0.15)
        truckAway = true
        game.truckAway = true

        floatText("+" + Fmt.money(amount), at: CGPoint(x: truckPark.x - 10, y: truckPark.y + 78),
                  color: Palette.gold, size: 32)
        flyCoins(count: min(10, 4 + game.capacity / 60))

        let outX = size.width + 150 * truckScale
        let go = SKAction.moveTo(x: outX, duration: 1.0)
        go.timingMode = .easeIn
        let back = SKAction.moveTo(x: truckPark.x, duration: 1.1)
        back.timingMode = .easeOut
        truck.removeAction(forKey: "trip")
        truck.position = truckPark
        truck.run(.sequence([
            .run { [weak self] in
                self?.setWheelsSpinning(1)
                self?.truckDust?.particleBirthRate = 40
            },
            .moveBy(x: 0, y: 3, duration: 0.06), .moveBy(x: 0, y: -3, duration: 0.08),
            go,
            .run { [weak self] in
                self?.truckDust?.particleBirthRate = 0
                self?.setWheelsSpinning(0)
                self?.tripFill = 0
                self?.shownFill = 0
                self?.truckLoad.yScale = 0.001
            },
            .wait(forDuration: 0.6),
            .run { [weak self] in self?.setWheelsSpinning(-1) },
            back,
            .run { [weak self] in
                guard let self = self else { return }
                self.setWheelsSpinning(0)
                self.truckAway = false
                self.tripFill = nil
                self.game?.truckAway = false
            },
            .moveBy(x: 0, y: 4, duration: 0.07), .moveBy(x: 0, y: -4, duration: 0.09),
        ]), withKey: "trip")
    }

    private func flyCoins(count: Int) {
        let screen = coinTargetScreen ?? CGPoint(x: 50, y: 90)
        let target = CGPoint(x: screen.x - size.width / 2, y: size.height / 2 - screen.y)
        let start = toScreenLayer(CGPoint(x: truckPark.x, y: truckPark.y + 40))
        let t = coinTexture()
        var pulsed = false
        for k in 0..<count {
            let coin = SKSpriteNode(texture: t, size: CGSize(width: 28, height: 28))
            coin.position = CGPoint(x: start.x + CGFloat.random(in: -30...20), y: start.y)
            coin.zPosition = 20
            coin.setScale(0.2)
            screenLayer.addChild(coin)
            let jumpX = CGFloat.random(in: -40...40)
            let jumpH = CGFloat.random(in: 40...80)
            let up = SKAction.moveBy(x: jumpX * 0.7, y: jumpH, duration: 0.24)
            up.timingMode = .easeOut
            let down = SKAction.moveBy(x: jumpX * 0.3, y: -jumpH * 0.45, duration: 0.16)
            down.timingMode = .easeIn
            let bounce = SKAction.moveBy(x: 0, y: 10, duration: 0.08)
            bounce.timingMode = .easeOut
            let fly = SKAction.move(to: target, duration: 0.5)
            fly.timingMode = .easeIn
            coin.run(.sequence([
                .wait(forDuration: Double(k) * 0.05),
                .group([up, .scale(to: 1.15, duration: 0.24), .rotate(byAngle: .pi * 2, duration: 0.4)]),
                down, bounce,
                .group([fly, .scale(to: 0.75, duration: 0.5)]),
                .run { [weak self] in
                    if !pulsed {
                        pulsed = true
                        self?.game?.coinPulse += 1
                    }
                    Haptics.tap()
                },
                .removeFromParent(),
            ]))
        }
    }

    // MARK: - Efectos

    /// Convierte un punto del mundo a la capa fija de pantalla (centrada en la cámara).
    private func toScreenLayer(_ p: CGPoint) -> CGPoint {
        convert(p, to: screenLayer)
    }

    private func showFullHint() {
        guard now - lastHintTime > 1.6 else { return }
        lastHintTime = now
        Haptics.hit(0.3)
        floatText("¡Carretilla llena! Vendé la carga", at: CGPoint(x: size.width / 2, y: gridTop - 46),
                  color: Palette.cream, size: 19)
        truck.run(.sequence([.scale(to: truckScale * 1.1, duration: 0.12), .scale(to: truckScale, duration: 0.12)]))
    }

    private enum EmitterKind { case clod, puff, spark, star }

    private func makeEmitter(_ kind: EmitterKind) -> SKEmitterNode {
        let e = SKEmitterNode()
        switch kind {
        case .clod: e.particleTexture = tex("clod") { Art.clod(16) }
        case .puff: e.particleTexture = tex("glow") { Art.softCircle(128) }
        case .spark: e.particleTexture = tex("spark") { Art.softCircle(24) }
        case .star: e.particleTexture = tex("star") { Art.star(32) }
        }
        e.particleColorBlendFactor = 1
        e.particleColorSequence = nil
        e.particleBirthRate = 4000
        e.particleLifetime = 0.6
        e.particleLifetimeRange = 0.3
        e.emissionAngle = .pi / 2
        e.emissionAngleRange = .pi * 0.8
        e.particleAlpha = 1
        return e
    }

    private func spawnBurst(_ e: SKEmitterNode, at p: CGPoint, count: Int, life: TimeInterval) {
        guard liveEmitters < 28 else { return }
        liveEmitters += 1
        e.numParticlesToEmit = count
        e.position = p
        e.zPosition = 10
        fxLayer.addChild(e)
        e.run(.sequence([
            .wait(forDuration: life + 0.2),
            .run { [weak self] in self?.liveEmitters -= 1 },
            .removeFromParent(),
        ]))
    }

    private func dirtColor(_ k: CellKind) -> UIColor {
        switch k {
        case .tierra: return UIColor(hex: 0x8A5A32)
        case .tosca: return UIColor(hex: 0xC9AE7E)
        case .piedra: return UIColor(hex: 0x8E939B)
        case .tesoro: return Palette.gold
        }
    }

    private func burstDirt(at p: CGPoint, kind: CellKind, count: Int, spread: CGFloat) {
        let e = makeEmitter(.clod)
        e.particleColor = dirtColor(kind)
        e.particlePositionRange = CGVector(dx: spread, dy: spread * 0.6)
        e.particleSpeed = 150
        e.particleSpeedRange = 90
        e.yAcceleration = -900
        e.particleScale = cellSize / 16 * 0.55
        e.particleScaleRange = cellSize / 16 * 0.35
        e.particleRotationRange = .pi * 2
        e.particleRotationSpeed = 6
        e.particleAlphaSpeed = -1.3
        e.particleLifetime = 0.7
        spawnBurst(e, at: p, count: count, life: 1.0)

        let d = makeEmitter(.puff)
        d.particleColor = dirtColor(kind).withAlphaComponent(1)
        d.particlePositionRange = CGVector(dx: spread * 0.8, dy: spread * 0.4)
        d.particleSpeed = 30
        d.particleSpeedRange = 20
        d.yAcceleration = 25
        d.particleScale = 0.12
        d.particleScaleRange = 0.06
        d.particleScaleSpeed = 0.35
        d.particleAlpha = 0.45
        d.particleAlphaSpeed = -0.6
        d.particleLifetime = 0.75
        spawnBurst(d, at: p, count: max(3, count / 3), life: 1.0)
    }

    private func burstSparks(at p: CGPoint) {
        let e = makeEmitter(.spark)
        e.particleColor = UIColor(hex: 0xFFD66B)
        e.particleBlendMode = .add
        e.particleSpeed = 260
        e.particleSpeedRange = 120
        e.emissionAngleRange = .pi * 2
        e.yAcceleration = -500
        e.particleScale = 0.35
        e.particleScaleRange = 0.2
        e.particleScaleSpeed = -0.6
        e.particleLifetime = 0.35
        e.particleLifetimeRange = 0.15
        spawnBurst(e, at: p, count: 14, life: 0.5)
    }

    private func burstGold(at p: CGPoint) {
        let e = makeEmitter(.star)
        e.particleColor = Palette.gold
        e.particleBlendMode = .add
        e.particleSpeed = 180
        e.particleSpeedRange = 100
        e.emissionAngleRange = .pi * 2
        e.yAcceleration = -120
        e.particleScale = 0.6
        e.particleScaleRange = 0.35
        e.particleScaleSpeed = -0.5
        e.particleRotationSpeed = 3
        e.particleLifetime = 1.0
        e.particleAlphaSpeed = -0.8
        spawnBurst(e, at: p, count: 30, life: 1.3)

        let ring = SKSpriteNode(texture: tex("glow") { Art.softCircle(128) })
        ring.color = Palette.gold
        ring.colorBlendFactor = 1
        ring.blendMode = .add
        ring.size = CGSize(width: 40, height: 40)
        ring.position = p
        ring.zPosition = 11
        fxLayer.addChild(ring)
        ring.run(.sequence([.group([.scale(to: 4, duration: 0.4), .fadeOut(withDuration: 0.4)]), .removeFromParent()]))
    }

    private func tossClod(from p: CGPoint, kind: CellKind) {
        guard liveSprites < 40, !workerNodes.isEmpty else { return }
        liveSprites += 1
        let s = SKSpriteNode(texture: tex("clod") { Art.clod(16) })
        s.size = CGSize(width: cellSize * 0.8, height: cellSize * 0.8)
        s.color = dirtColor(kind)
        s.colorBlendFactor = 1
        s.position = p
        s.zPosition = 12
        fxLayer.addChild(s)
        let dest = workerNodes[Int.random(in: 0..<workerNodes.count)].position
        let target = CGPoint(x: dest.x + CGFloat.random(in: -12...12), y: surfaceY + 4)
        let peak = max(p.y, target.y) + CGFloat.random(in: 40...80)
        let path = UIBezierPath()
        path.move(to: p)
        path.addQuadCurve(to: target, controlPoint: CGPoint(x: (p.x + target.x) / 2, y: peak + 40))
        s.run(.sequence([
            .group([
                .follow(path.cgPath, asOffset: false, orientToPath: false, duration: 0.6),
                .rotate(byAngle: .pi * 3, duration: 0.6),
            ]),
            .group([.fadeOut(withDuration: 0.15), .scale(to: 0.3, duration: 0.15)]),
            .run { [weak self] in self?.liveSprites -= 1 },
            .removeFromParent(),
        ]))
    }

    private func shakeCamera(_ amount: CGFloat) {
        guard cam.action(forKey: "shake") == nil else { return }
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        var acts: [SKAction] = []
        for k in 0..<5 {
            let a = amount * (1 - CGFloat(k) / 5)
            acts.append(.move(to: CGPoint(x: c.x + CGFloat.random(in: -a...a), y: c.y + CGFloat.random(in: -a...a)),
                              duration: 0.03))
        }
        acts.append(.move(to: c, duration: 0.03))
        cam.run(.sequence(acts), withKey: "shake")
    }

    private func floatText(_ text: String, at p: CGPoint, color: UIColor, size: CGFloat = 18) {
        let l = SKLabelNode()
        l.attributedText = GameFont.outlined(text, size: size, color: color)
        l.verticalAlignmentMode = .center
        var pos = p
        let half = l.frame.width / 2 + 6
        pos.x = min(max(pos.x, half), self.size.width - half)
        l.position = pos
        l.zPosition = 30
        l.setScale(0.5)
        uiLayer.addChild(l)
        let rise = SKAction.moveBy(x: 0, y: 46, duration: 0.9)
        rise.timingMode = .easeOut
        l.run(.sequence([
            .group([
                rise,
                .sequence([.scale(to: 1.15, duration: 0.12), .scale(to: 1.0, duration: 0.1)]),
                .sequence([.wait(forDuration: 0.6), .fadeOut(withDuration: 0.3)]),
            ]),
            .removeFromParent(),
        ]))
    }

    // MARK: - Ayuda inicial (mano animada)

    private func showHint() {
        let node = SKNode()
        node.zPosition = 40
        let y = gridTop - cellSize * 2.5
        let x0 = gridLeft + cellSize * CGFloat(game?.gridCols ?? 20) * 0.25
        let x1 = gridLeft + cellSize * CGFloat(game?.gridCols ?? 20) * 0.75

        // Flecha punteada
        let path = CGMutablePath()
        path.move(to: CGPoint(x: x0, y: y - 6))
        path.addQuadCurve(to: CGPoint(x: x1, y: y - 6), control: CGPoint(x: (x0 + x1) / 2, y: y - 46))
        let arrow = SKShapeNode(path: path.copy(dashingWithPhase: 0, lengths: [8, 7]))
        arrow.strokeColor = UIColor(white: 1, alpha: 0.9)
        arrow.lineWidth = 4
        arrow.lineCap = .round
        node.addChild(arrow)
        let head = CGMutablePath()
        head.move(to: CGPoint(x: x1 - 14, y: y + 2))
        head.addLine(to: CGPoint(x: x1 + 2, y: y - 6))
        head.addLine(to: CGPoint(x: x1 - 10, y: y - 20))
        let headNode = SKShapeNode(path: head)
        headNode.strokeColor = UIColor(white: 1, alpha: 0.9)
        headNode.lineWidth = 4
        headNode.lineCap = .round
        headNode.lineJoin = .round
        node.addChild(headNode)

        // Mano
        let handImg = Art.render(CGSize(width: 60, height: 60)) { ctx in
            if let shadow = Art.symbol("hand.point.up.left.fill", size: 44, color: Palette.ink) {
                shadow.draw(in: CGRect(x: 7, y: 9, width: 48, height: 48))
            }
            if let hand = Art.symbol("hand.point.up.left.fill", size: 44, color: .white) {
                hand.draw(in: CGRect(x: 4, y: 4, width: 48, height: 48))
            }
        }
        let hand = SKSpriteNode(texture: SKTexture(image: handImg), size: CGSize(width: 56, height: 56))
        hand.anchorPoint = CGPoint(x: 0.22, y: 0.85)
        hand.position = CGPoint(x: x0, y: y)
        hand.zPosition = 3
        node.addChild(hand)
        let swipe = SKAction.customAction(withDuration: 1.3) { n, t in
            let u = t / 1.3
            let e = u < 0.5 ? 2 * u * u : 1 - pow(-2 * u + 2, 2) / 2
            let px = x0 + (x1 - x0) * e
            let py = y - 40 * 4 * e * (1 - e)
            n.position = CGPoint(x: px, y: py)
        }
        hand.run(.repeatForever(.sequence([
            .group([.fadeIn(withDuration: 0.15), .scale(to: 0.9, duration: 0.15)]),
            swipe,
            .group([.fadeOut(withDuration: 0.25), .scale(to: 1.0, duration: 0.25)]),
            .move(to: CGPoint(x: x0, y: y), duration: 0),
            .wait(forDuration: 0.25),
        ])))

        // Cartel
        let label = SKLabelNode()
        label.attributedText = GameFont.outlined("¡ARRASTRÁ PARA CAVAR!", size: 21, color: .white, width: -6)
        label.verticalAlignmentMode = .center
        let bw = label.frame.width + 30
        let bubble = SKShapeNode(rectOf: CGSize(width: bw, height: 40), cornerRadius: 20)
        bubble.fillColor = Palette.brownDark.withAlphaComponent(0.88)
        bubble.strokeColor = Palette.yellow
        bubble.lineWidth = 3
        let sign = SKNode()
        sign.addChild(bubble)
        sign.addChild(label)
        sign.position = CGPoint(x: size.width / 2, y: y - 110)
        sign.zPosition = 2
        sign.run(.repeatForever(.sequence([
            .scale(to: 1.06, duration: 0.5),
            .scale(to: 1.0, duration: 0.5),
        ])))
        node.addChild(sign)
        uiLayer.addChild(node)
        hintNode = node
    }

    private func hideHint() {
        guard let h = hintNode else { return }
        hintNode = nil
        h.run(.sequence([.fadeOut(withDuration: 0.25), .removeFromParent()]))
    }
}

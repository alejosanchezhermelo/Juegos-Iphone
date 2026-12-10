import SpriteKit
import UIKit

/// La obra: un corte del terreno que se excava arrastrando el dedo.
final class DigScene: SKScene {
    weak var game: GameState?

    private let groundLayer = SKNode()
    private let gridLayer = SKNode()
    private let fxLayer = SKNode()
    private var cellNodes: [SKSpriteNode?] = []
    private var cellSize: CGFloat = 10
    private var gridLeft: CGFloat = 0
    private var gridTop: CGFloat = 0

    private let truck = SKNode()
    private var bedFill = SKSpriteNode()
    private let cursor = SKNode()
    private let cursorRing = SKShapeNode(circleOfRadius: 10)
    private let cursorIcon = SKLabelNode(text: "🪏")
    private var hintLabel: SKLabelNode?
    private var workerNodes: [SKLabelNode] = []
    private var workerExtraLabel: SKLabelNode?

    private var touchPoint: CGPoint?
    private var lastDigTime: TimeInterval = 0
    private var lastWorkerTime: TimeInterval = 0
    private var lastHintTime: TimeInterval = 0
    private var now: TimeInterval = 0
    private var remaining = 0
    private var total = 0
    private var particleCount = 0
    private var shownToolIndex = -1
    private var shownWorkers = -1
    private var builtObra = -1
    private var builtSize = CGSize.zero

    // Espacio que ocupan los paneles de SwiftUI arriba y abajo
    private let topReserved: CGFloat = 175
    private let bottomReserved: CGFloat = 185
    private let skyBand: CGFloat = 78

    private static let shake = SKAction.sequence([
        .moveBy(x: 1.5, y: 0, duration: 0.03),
        .moveBy(x: -3, y: 0, duration: 0.03),
        .moveBy(x: 1.5, y: 0, duration: 0.03),
    ])

    override init(size: CGSize) {
        super.init(size: size)
        backgroundColor = UIColor(red: 0.52, green: 0.77, blue: 0.95, alpha: 1)
        groundLayer.zPosition = -5
        gridLayer.zPosition = 0
        fxLayer.zPosition = 50
        addChild(groundLayer)
        addChild(gridLayer)
        addChild(fxLayer)

        cursorRing.strokeColor = UIColor(white: 1, alpha: 0.8)
        cursorRing.lineWidth = 2
        cursorRing.fillColor = UIColor(white: 1, alpha: 0.12)
        cursorIcon.fontSize = 34
        cursorIcon.verticalAlignmentMode = .center
        cursor.addChild(cursorRing)
        cursor.addChild(cursorIcon)
        cursor.zPosition = 40
        cursor.alpha = 0
        addChild(cursor)

        truck.zPosition = 10
        addChild(truck)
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

    // MARK: - Armado del lote

    func rebuild() {
        guard let game = game, size.width > 1, size.height > 1 else { return }
        if game.cellHP.count != game.gridCols * game.gridRows || game.cellHP.isEmpty {
            game.generateGrid()
        }
        builtSize = size
        builtObra = game.obraIndex
        groundLayer.removeAllChildren()
        gridLayer.removeAllChildren()
        fxLayer.removeAllChildren()
        particleCount = 0
        cellNodes = []
        workerNodes = []
        workerExtraLabel = nil
        hintLabel = nil
        shownWorkers = -1

        let cols = game.gridCols
        let rows = game.gridRows
        let availH = size.height - topReserved - bottomReserved - skyBand
        let availW = size.width - 16
        cellSize = max(4, floor(min(availW / CGFloat(cols), availH / CGFloat(rows))))
        let gridW = cellSize * CGFloat(cols)
        let gridH = cellSize * CGFloat(rows)
        gridLeft = ((size.width - gridW) / 2).rounded()
        gridTop = size.height - topReserved - skyBand

        // Tierra de fondo (alrededor del lote)
        let soil = SKSpriteNode(color: UIColor(red: 0.40, green: 0.28, blue: 0.17, alpha: 1),
                                size: CGSize(width: size.width, height: gridTop))
        soil.anchorPoint = .zero
        soil.position = .zero
        groundLayer.addChild(soil)

        // Pasto en la superficie
        let grass = SKSpriteNode(color: UIColor(red: 0.36, green: 0.66, blue: 0.27, alpha: 1),
                                 size: CGSize(width: size.width, height: 8))
        grass.anchorPoint = CGPoint(x: 0, y: 0)
        grass.position = CGPoint(x: 0, y: gridTop - 2)
        grass.zPosition = 2
        groundLayer.addChild(grass)

        // El pozo (lo que se ve cuando sacás tierra)
        let hole = SKSpriteNode(color: UIColor(red: 0.16, green: 0.11, blue: 0.08, alpha: 1),
                                size: CGSize(width: gridW, height: gridH))
        hole.anchorPoint = CGPoint(x: 0, y: 1)
        hole.position = CGPoint(x: gridLeft, y: gridTop)
        hole.zPosition = 1
        groundLayer.addChild(hole)

        // Bloques
        total = cols * rows
        remaining = 0
        cellNodes.reserveCapacity(total)
        for i in 0..<total {
            guard game.cellHP[i] > 0 else { cellNodes.append(nil); continue }
            remaining += 1
            let node = SKSpriteNode(color: baseColor(i, game: game),
                                    size: CGSize(width: cellSize, height: cellSize))
            node.position = center(of: i, cols: cols)
            applyDamageLook(node, index: i, game: game)
            gridLayer.addChild(node)
            cellNodes.append(node)
        }

        buildTruck()
        refreshCursor()
        updateWorkers()
        updateProgress()

        if game.totalEarned == 0 && game.load == 0 {
            let l = SKLabelNode(fontNamed: "AvenirNext-Heavy")
            l.text = "👆 Arrastrá el dedo sobre la tierra"
            l.fontSize = 18
            l.fontColor = .white
            l.position = CGPoint(x: size.width / 2, y: gridTop - gridH / 2)
            l.zPosition = 45
            l.run(.repeatForever(.sequence([.scale(to: 1.08, duration: 0.5), .scale(to: 1.0, duration: 0.5)])))
            fxLayer.addChild(l)
            hintLabel = l
        }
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

    private func baseColor(_ i: Int, game: GameState) -> UIColor {
        let k = kind(i, game)
        let r = i / game.gridCols
        let depth = CGFloat(r) / CGFloat(max(game.gridRows - 1, 1))
        var h = UInt64(i + 1) &* 0x9E37_79B9_7F4A_7C15
        h ^= h >> 29
        let jitter = CGFloat(h % 1000) / 1000.0 * 0.14 - 0.07
        let shade = (k == .tesoro ? 1.0 : 1.0 - depth * 0.35) + jitter
        let (cr, cg, cb) = k.rgb
        return UIColor(red: min(cr * shade, 1), green: min(cg * shade, 1), blue: min(cb * shade, 1), alpha: 1)
    }

    private func applyDamageLook(_ node: SKSpriteNode, index i: Int, game: GameState) {
        let maxHP = kind(i, game).maxHP
        let hp = game.cellHP[i]
        node.alpha = hp >= maxHP ? 1 : 0.45 + 0.55 * CGFloat(hp) / CGFloat(maxHP)
    }

    private func buildTruck() {
        truck.removeAllChildren()
        truck.removeAllActions()
        let yellow = UIColor(red: 0.98, green: 0.70, blue: 0.10, alpha: 1)

        let bed = SKShapeNode(rectOf: CGSize(width: 70, height: 30), cornerRadius: 3)
        bed.fillColor = yellow
        bed.strokeColor = .black
        bed.lineWidth = 1.5
        bed.position = CGPoint(x: -15, y: 32)
        truck.addChild(bed)

        bedFill = SKSpriteNode(color: UIColor(red: 0.45, green: 0.31, blue: 0.18, alpha: 1),
                               size: CGSize(width: 62, height: 24))
        bedFill.anchorPoint = CGPoint(x: 0.5, y: 0)
        bedFill.position = CGPoint(x: -15, y: 20)
        bedFill.yScale = 0
        bedFill.zPosition = 1
        truck.addChild(bedFill)

        let cab = SKShapeNode(rectOf: CGSize(width: 30, height: 34), cornerRadius: 5)
        cab.fillColor = yellow
        cab.strokeColor = .black
        cab.lineWidth = 1.5
        cab.position = CGPoint(x: 37, y: 30)
        truck.addChild(cab)

        let window = SKShapeNode(rectOf: CGSize(width: 18, height: 12), cornerRadius: 2)
        window.fillColor = UIColor(red: 0.75, green: 0.9, blue: 1, alpha: 1)
        window.strokeColor = .clear
        window.position = CGPoint(x: 40, y: 37)
        truck.addChild(window)

        for x in [-35.0, -5.0, 37.0] {
            let wheel = SKShapeNode(circleOfRadius: 9)
            wheel.fillColor = UIColor(white: 0.15, alpha: 1)
            wheel.strokeColor = UIColor(white: 0.5, alpha: 1)
            wheel.lineWidth = 3
            wheel.position = CGPoint(x: x, y: 10)
            truck.addChild(wheel)
        }

        let label = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        label.text = "VENDER"
        label.fontSize = 12
        label.fontColor = .white
        label.position = CGPoint(x: 0, y: 54)
        truck.addChild(label)

        truck.position = CGPoint(x: size.width - 72, y: gridTop + 4)
    }

    private func refreshCursor() {
        guard let game = game else { return }
        shownToolIndex = game.toolIndex
        let r = game.tool.radius
        cursorRing.path = CGPath(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2), transform: nil)
        cursorIcon.text = game.tool.emoji
        cursorIcon.position = CGPoint(x: 0, y: r + 24)
    }

    private func updateWorkers() {
        guard let game = game, game.workers != shownWorkers else { return }
        shownWorkers = game.workers
        workerNodes.forEach { $0.removeFromParent() }
        workerNodes = []
        workerExtraLabel?.removeFromParent()
        workerExtraLabel = nil
        let visible = min(game.workers, 7)
        for i in 0..<visible {
            let w = SKLabelNode(text: "👷")
            w.fontSize = 24
            w.verticalAlignmentMode = .bottom
            w.position = CGPoint(x: 22 + CGFloat(i) * 26, y: gridTop + 4)
            w.zPosition = 9
            addChild(w)
            workerNodes.append(w)
        }
        if game.workers > visible {
            let l = SKLabelNode(fontNamed: "AvenirNext-Heavy")
            l.text = "x\(game.workers)"
            l.fontSize = 14
            l.fontColor = .white
            l.verticalAlignmentMode = .bottom
            l.position = CGPoint(x: 22 + CGFloat(visible) * 26 + 6, y: gridTop + 8)
            l.zPosition = 9
            addChild(l)
            workerExtraLabel = l
        }
    }

    // MARK: - Loop

    override func update(_ currentTime: TimeInterval) {
        now = currentTime
        guard let game = game else { return }
        if builtObra != game.obraIndex || game.cellHP.count != cellNodes.count {
            rebuild()
            return
        }
        if shownToolIndex != game.toolIndex { refreshCursor() }
        updateWorkers()

        if let p = touchPoint, currentTime - lastDigTime >= game.digInterval {
            lastDigTime = currentTime
            dig(at: p)
        }
        if game.workers > 0, currentTime - lastWorkerTime >= game.workerInterval {
            lastWorkerTime = currentTime
            workersDig()
        }
        let fill = CGFloat(min(1, Double(game.load) / Double(max(game.capacity, 1))))
        if abs(bedFill.yScale - fill) > 0.001 { bedFill.yScale = fill }
    }

    // MARK: - Toques

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touches.first else { return }
        let p = t.location(in: self)
        if truck.calculateAccumulatedFrame().insetBy(dx: -12, dy: -12).contains(p) {
            sellLoad()
            return
        }
        touchPoint = p
        lastDigTime = 0
        cursor.position = p
        cursor.removeAllActions()
        cursor.run(.fadeIn(withDuration: 0.08))
        if let h = hintLabel {
            h.run(.sequence([.fadeOut(withDuration: 0.3), .removeFromParent()]))
            hintLabel = nil
        }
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

        let radius = game.tool.radius
        let reach = radius + cellSize * 0.35
        let cols = game.gridCols
        let rows = game.gridRows
        let cMin = max(0, Int(floor((p.x - reach - gridLeft) / cellSize)))
        let cMax = min(cols - 1, Int(floor((p.x + reach - gridLeft) / cellSize)))
        let rMin = max(0, Int(floor((gridTop - (p.y + reach)) / cellSize)))
        let rMax = min(rows - 1, Int(floor((gridTop - (p.y - reach)) / cellSize)))
        guard cMin <= cMax, rMin <= rMax else { return }

        var broke = 0
        var hitHard = false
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
                    breakCell(i, node: node, kind: k)
                    game.addLoad(value: k.value)
                    broke += 1
                } else {
                    hitHard = true
                    applyDamageLook(node, index: i, game: game)
                    node.run(Self.shake)
                }
            }
        }

        if broke > 0 {
            Haptics.tap()
            updateProgress()
        } else if hitHard {
            Haptics.hit(0.5)
            spark(at: p)
        }
        if game.isFull { showFullHint() }
    }

    private func breakCell(_ i: Int, node: SKSpriteNode, kind: CellKind) {
        cellNodes[i] = nil
        remaining -= 1
        spawnDebris(at: node.position, color: node.color, count: kind == .tierra ? 2 : 4)
        node.run(.sequence([
            .group([.scale(to: 0.2, duration: 0.12), .fadeOut(withDuration: 0.12)]),
            .removeFromParent(),
        ]))
        if kind == .tesoro {
            Haptics.success()
            floatText("💰 ¡Tesoro!", at: node.position, color: .yellow, size: 20)
        }
    }

    private func workersDig() {
        guard let game = game, remaining > 0 else { return }
        let n = min(game.workers, 15)
        var raw = 0.0
        var lastPos: CGPoint?
        for _ in 0..<n {
            for _ in 0..<30 {
                let i = Int.random(in: 0..<game.cellHP.count)
                guard game.cellHP[i] > 0, let node = cellNodes[i], isExposed(i, game) else { continue }
                let k = kind(i, game)
                game.cellHP[i] -= 1
                if game.cellHP[i] <= 0 {
                    game.cellHP[i] = 0
                    breakCell(i, node: node, kind: k)
                    raw += k.value
                } else {
                    applyDamageLook(node, index: i, game: game)
                    node.run(Self.shake)
                }
                lastPos = node.position
                break
            }
        }
        for w in workerNodes {
            w.run(.sequence([.moveBy(x: 0, y: 5, duration: 0.08), .moveBy(x: 0, y: -5, duration: 0.08)]))
        }
        if raw > 0 {
            let scale = Double(game.workers) / Double(n)
            let amount = game.earnFromWorkers(raw: raw * scale)
            if let p = lastPos {
                floatText("+" + Fmt.money(amount), at: p, color: UIColor(white: 1, alpha: 0.9), size: 13)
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
        guard game.load > 0 else {
            floatText("Camión vacío", at: CGPoint(x: truck.position.x, y: truck.position.y + 70),
                      color: .white, size: 15)
            Haptics.error()
            return
        }
        let amount = game.sell()
        Haptics.success()
        truck.removeAllActions()
        truck.position = CGPoint(x: size.width - 72, y: gridTop + 4)
        truck.run(.sequence([
            .moveBy(x: 0, y: 6, duration: 0.08),
            .moveBy(x: 0, y: -6, duration: 0.12),
        ]))
        floatText("+" + Fmt.money(amount), at: CGPoint(x: truck.position.x - 20, y: truck.position.y + 80),
                  color: .yellow, size: 28)

        let target = CGPoint(x: 70, y: size.height - 80)
        let coins = min(8, 3 + game.capacity / 20)
        for k in 0..<coins {
            let coin = SKLabelNode(text: "🪙")
            coin.fontSize = 22
            coin.verticalAlignmentMode = .center
            coin.position = CGPoint(x: truck.position.x + CGFloat.random(in: -25...25),
                                    y: truck.position.y + 30 + CGFloat.random(in: -10...10))
            coin.zPosition = 70
            coin.alpha = 0
            fxLayer.addChild(coin)
            let fly = SKAction.move(to: target, duration: 0.5)
            fly.timingMode = .easeIn
            coin.run(.sequence([
                .wait(forDuration: Double(k) * 0.05),
                .fadeIn(withDuration: 0.05),
                .group([fly, .scale(to: 0.6, duration: 0.5)]),
                .removeFromParent(),
            ]))
        }
    }

    // MARK: - Efectos

    private func showFullHint() {
        guard now - lastHintTime > 1.4 else { return }
        lastHintTime = now
        Haptics.hit(0.3)
        floatText("¡Carretilla llena! Tocá el camión 🚚",
                  at: CGPoint(x: size.width / 2, y: gridTop - 40), color: .white, size: 17)
        truck.run(.sequence([.scale(to: 1.12, duration: 0.12), .scale(to: 1.0, duration: 0.12)]))
    }

    private func spawnDebris(at p: CGPoint, color: UIColor, count: Int) {
        for _ in 0..<count {
            guard particleCount < 150 else { return }
            particleCount += 1
            let s = SKSpriteNode(color: color, size: CGSize(width: cellSize * 0.35, height: cellSize * 0.35))
            s.position = p
            s.zPosition = 20
            fxLayer.addChild(s)
            let dx = CGFloat.random(in: -40...40)
            let dy = CGFloat.random(in: 20...70)
            let up = SKAction.moveBy(x: dx * 0.6, y: dy, duration: 0.18)
            up.timingMode = .easeOut
            let down = SKAction.moveBy(x: dx * 0.4, y: -dy - 40, duration: 0.3)
            down.timingMode = .easeIn
            s.run(.sequence([
                up,
                .group([down, .fadeOut(withDuration: 0.3), .rotate(byAngle: .pi, duration: 0.3)]),
                .run { [weak self] in self?.particleCount -= 1 },
                .removeFromParent(),
            ]))
        }
    }

    private func spark(at p: CGPoint) {
        guard particleCount < 150 else { return }
        particleCount += 1
        let s = SKLabelNode(text: "✦")
        s.fontSize = 18
        s.fontColor = .white
        s.position = p
        s.zPosition = 30
        s.verticalAlignmentMode = .center
        fxLayer.addChild(s)
        s.run(.sequence([
            .group([.scale(to: 1.6, duration: 0.15), .fadeOut(withDuration: 0.15)]),
            .run { [weak self] in self?.particleCount -= 1 },
            .removeFromParent(),
        ]))
    }

    private func floatText(_ text: String, at p: CGPoint, color: UIColor, size: CGFloat = 18) {
        let l = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        l.text = text
        l.fontSize = size
        l.fontColor = color
        l.position = p
        l.zPosition = 60
        l.verticalAlignmentMode = .center
        l.setScale(0.6)
        fxLayer.addChild(l)
        l.run(.sequence([
            .group([
                .moveBy(x: 0, y: 50, duration: 0.9),
                .sequence([.scale(to: 1.1, duration: 0.12), .scale(to: 1.0, duration: 0.1)]),
                .sequence([.wait(forDuration: 0.55), .fadeOut(withDuration: 0.35)]),
            ]),
            .removeFromParent(),
        ]))
    }
}

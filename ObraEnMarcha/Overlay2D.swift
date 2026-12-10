import SpriteKit
import UIKit

/// Capa 2D encima de la escena 3D (textos flotantes, monedas que vuelan al HUD, combo, ayudas).
/// Recibe puntos de pantalla (origen arriba a la izquierda, como UIKit).
final class OverlayScene: SKScene {
    private var textures: [String: SKTexture] = [:]
    private var comboLabel: SKLabelNode?
    private var hintNode: SKNode?
    private var liveTexts = 0

    override init(size: CGSize) {
        super.init(size: size)
        anchorPoint = .zero
        backgroundColor = .clear
        scaleMode = .resizeFill
        isUserInteractionEnabled = false
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) no se usa") }

    private func sk(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x, y: size.height - p.y) }

    private func tex(_ key: String, _ make: () -> UIImage) -> SKTexture {
        if let t = textures[key] { return t }
        let t = SKTexture(image: make())
        textures[key] = t
        return t
    }

    private var coinTexture: SKTexture {
        tex("coin") {
            Art.image("icon_coin") ?? Art.render(CGSize(width: 32, height: 32)) { ctx in
                ctx.setFillColor(Palette.yellowDark.cgColor)
                ctx.fillEllipse(in: CGRect(x: 1, y: 1, width: 30, height: 30))
                ctx.setFillColor(Palette.gold.cgColor)
                ctx.fillEllipse(in: CGRect(x: 4, y: 3, width: 24, height: 24))
            }
        }
    }

    // MARK: Texto flotante

    func debugText(_ text: String, y: CGFloat) {
        let l = SKLabelNode(text: text)
        l.fontName = "Menlo-Bold"
        l.fontSize = 12
        l.fontColor = .magenta
        l.horizontalAlignmentMode = .left
        l.position = sk(CGPoint(x: 8, y: y))
        l.zPosition = 999
        addChild(l)
    }

    func floatText(_ text: String, at screen: CGPoint, color: UIColor, size fontSize: CGFloat = 20, rise: CGFloat = 46) {
        guard liveTexts < 14 else { return }
        liveTexts += 1
        let l = SKLabelNode()
        l.attributedText = GameFont.outlined(text, size: fontSize, color: color, width: -6)
        l.verticalAlignmentMode = .center
        var p = sk(screen)
        p.x = min(max(p.x, 60), size.width - 60)
        l.position = p
        l.setScale(0.4)
        l.zPosition = 10
        addChild(l)
        let up = SKAction.moveBy(x: CGFloat.random(in: -10...10), y: rise, duration: 0.9)
        up.timingMode = .easeOut
        l.run(.sequence([
            .group([
                .sequence([.scale(to: 1.15, duration: 0.1), .scale(to: 1.0, duration: 0.1)]),
                up,
                .sequence([.wait(forDuration: 0.55), .fadeOut(withDuration: 0.35)]),
            ]),
            .run { [weak self] in self?.liveTexts -= 1 },
            .removeFromParent(),
        ]))
    }

    // MARK: Monedas que vuelan al contador

    func flyCoins(from start: CGPoint, to target: CGPoint, count: Int, onArrive: @escaping () -> Void) {
        let s = sk(start), t = sk(target)
        var arrived = false
        for k in 0..<count {
            let coin = SKSpriteNode(texture: coinTexture, size: CGSize(width: 30, height: 30))
            coin.position = CGPoint(x: s.x + CGFloat.random(in: -24...24), y: s.y + CGFloat.random(in: -8...8))
            coin.zPosition = 20
            coin.setScale(0.2)
            addChild(coin)
            let jumpX = CGFloat.random(in: -50...50)
            let jumpH = CGFloat.random(in: 50...95)
            let up = SKAction.moveBy(x: jumpX * 0.7, y: jumpH, duration: 0.26)
            up.timingMode = .easeOut
            let down = SKAction.moveBy(x: jumpX * 0.3, y: -jumpH * 0.4, duration: 0.16)
            down.timingMode = .easeIn
            let fly = SKAction.move(to: t, duration: 0.5)
            fly.timingMode = .easeIn
            coin.run(.sequence([
                .wait(forDuration: Double(k) * 0.045),
                .group([up, .scale(to: 1.15, duration: 0.26), .rotate(byAngle: .pi * 2, duration: 0.42)]),
                down,
                .group([fly, .scale(to: 0.7, duration: 0.5)]),
                .run {
                    if !arrived {
                        arrived = true
                        onArrive()
                    }
                    Haptics.tap()
                },
                .removeFromParent(),
            ]))
        }
    }

    // MARK: Destello (explosiones)

    func flash() {
        let n = SKSpriteNode(color: UIColor(hex: 0xFFF3D6), size: size)
        n.anchorPoint = .zero
        n.position = .zero
        n.zPosition = 5
        n.alpha = 0.55
        n.blendMode = .add
        addChild(n)
        n.run(.sequence([.fadeOut(withDuration: 0.28), .removeFromParent()]))
    }

    // MARK: Combo

    func showCombo(level: Int, at screen: CGPoint) {
        let colors: [UIColor] = [Palette.yellow, Palette.orange, Palette.red, Palette.purple]
        let color = colors[min(max(level - 2, 0), colors.count - 1)]
        let l: SKLabelNode
        if let existing = comboLabel {
            l = existing
        } else {
            l = SKLabelNode()
            l.verticalAlignmentMode = .center
            l.zPosition = 15
            addChild(l)
            comboLabel = l
        }
        l.position = sk(screen)
        l.attributedText = GameFont.outlined("COMBO x\(level)", size: 30, color: color, width: -8)
        l.removeAllActions()
        l.alpha = 1
        l.setScale(0.4)
        l.zRotation = -0.15
        l.run(.group([
            .sequence([.scale(to: 1.3, duration: 0.1), .scale(to: 1.0, duration: 0.12)]),
            .sequence([.rotate(toAngle: 0.08, duration: 0.1), .rotate(toAngle: 0, duration: 0.12)]),
        ]))
    }

    func hideCombo() {
        guard let l = comboLabel else { return }
        comboLabel = nil
        l.run(.sequence([.group([.fadeOut(withDuration: 0.25), .scale(to: 0.6, duration: 0.25)]), .removeFromParent()]))
    }

    // MARK: Ayuda inicial (mano que arrastra)

    func showHint(at screen: CGPoint) {
        guard hintNode == nil else { return }
        let n = SKNode()
        n.position = sk(screen)
        n.zPosition = 30
        let hand = SKSpriteNode(texture: tex("hand") {
            Art.symbol("hand.point.up.left.fill", size: 44, color: .white) ?? Art.softCircle(40)
        })
        hand.size = CGSize(width: 34, height: 37)
        hand.anchorPoint = CGPoint(x: 0.3, y: 0.9)
        let shadow = SKSpriteNode(texture: hand.texture)
        shadow.size = hand.size
        shadow.anchorPoint = hand.anchorPoint
        shadow.color = .black
        shadow.colorBlendFactor = 1
        shadow.alpha = 0.35
        shadow.position = CGPoint(x: 3, y: -4)
        let handGroup = SKNode()
        handGroup.addChild(shadow)
        handGroup.addChild(hand)
        n.addChild(handGroup)
        let label = SKLabelNode()
        label.attributedText = GameFont.outlined("Arrastrá el dedo sobre la tierra para cavar", size: 16,
                                                 color: .white, width: -6)
        label.position = CGPoint(x: 0, y: -34)
        n.addChild(label)
        let swipe = SKAction.sequence([
            .moveBy(x: -45, y: 0, duration: 0),
            .moveBy(x: 90, y: -12, duration: 0.9),
            .moveBy(x: -90, y: 12, duration: 0.9),
            .moveBy(x: 45, y: 0, duration: 0),
        ])
        handGroup.run(.repeatForever(swipe))
        label.run(.repeatForever(.sequence([.scale(to: 1.06, duration: 0.45), .scale(to: 1.0, duration: 0.45)])))
        n.alpha = 0
        n.run(.fadeIn(withDuration: 0.3))
        addChild(n)
        hintNode = n
    }

    func hideHint() {
        guard let n = hintNode else { return }
        hintNode = nil
        n.run(.sequence([.fadeOut(withDuration: 0.2), .removeFromParent()]))
    }
}

import CoreText
import SpriteKit
import SwiftUI
import UIKit

// MARK: - Paleta (amarillos de obra, naranjas, marrones y cielo)

enum Palette {
    static let yellow = UIColor(hex: 0xFFC61A)
    static let yellowDark = UIColor(hex: 0xD9890B)
    static let orange = UIColor(hex: 0xFF7B1C)
    static let orangeDark = UIColor(hex: 0xC24E0A)
    static let green = UIColor(hex: 0x5CC93A)
    static let greenDark = UIColor(hex: 0x2F8A1F)
    static let blue = UIColor(hex: 0x2F9BFF)
    static let blueDark = UIColor(hex: 0x1A64B8)
    static let red = UIColor(hex: 0xF24A3A)
    static let redDark = UIColor(hex: 0xA8241A)
    static let purple = UIColor(hex: 0x9B5CFF)
    static let purpleDark = UIColor(hex: 0x5F2FB8)
    static let brown = UIColor(hex: 0x5A3820)
    static let brownDark = UIColor(hex: 0x2E1A0D)
    static let brownLight = UIColor(hex: 0x8A5A33)
    static let cream = UIColor(hex: 0xFFF4DC)
    static let creamDark = UIColor(hex: 0xE9D2A6)
    static let ink = UIColor(hex: 0x2A1608)
    static let gold = UIColor(hex: 0xFFD84A)
    static let skyTop = UIColor(hex: 0x3E9CF0)
    static let skyMid = UIColor(hex: 0x7FC8F8)
    static let skyHorizon = UIColor(hex: 0xD6F1FF)
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: alpha)
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }

    static let gYellow = Color(Palette.yellow)
    static let gYellowDark = Color(Palette.yellowDark)
    static let gOrange = Color(Palette.orange)
    static let gOrangeDark = Color(Palette.orangeDark)
    static let gGreen = Color(Palette.green)
    static let gGreenDark = Color(Palette.greenDark)
    static let gBlue = Color(Palette.blue)
    static let gBlueDark = Color(Palette.blueDark)
    static let gRed = Color(Palette.red)
    static let gRedDark = Color(Palette.redDark)
    static let gPurple = Color(Palette.purple)
    static let gPurpleDark = Color(Palette.purpleDark)
    static let gBrown = Color(Palette.brown)
    static let gBrownDark = Color(Palette.brownDark)
    static let gBrownLight = Color(Palette.brownLight)
    static let gCream = Color(Palette.cream)
    static let gCreamDark = Color(Palette.creamDark)
    static let gInk = Color(Palette.ink)
    static let gGold = Color(Palette.gold)
}

// MARK: - Tipografía

enum GameFont {
    static let name = "LilitaOne"
    private static var registered = false

    /// Registra la fuente que viene dentro de la app (no hace falta tocar el Info.plist).
    static func register() {
        guard !registered else { return }
        registered = true
        for file in ["LilitaOne-Regular"] {
            guard let url = Bundle.main.url(forResource: file, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    static func ui(_ size: CGFloat) -> UIFont {
        UIFont(name: name, size: size) ?? UIFont.systemFont(ofSize: size, weight: .heavy)
    }

    /// Texto con contorno oscuro (para las etiquetas que flotan sobre la escena).
    static func outlined(_ text: String, size: CGFloat, color: UIColor,
                         stroke: UIColor = Palette.ink, width: CGFloat = -7) -> NSAttributedString {
        NSAttributedString(string: text, attributes: [
            .font: ui(size),
            .foregroundColor: color,
            .strokeColor: stroke,
            .strokeWidth: width,
        ])
    }
}

extension Font {
    /// Fuente de juego (Lilita One) con caída a la redondeada del sistema.
    static func game(_ size: CGFloat) -> Font {
        if UIFont(name: GameFont.name, size: size) != nil {
            return .custom(GameFont.name, size: size)
        }
        return .system(size: size, weight: .heavy, design: .rounded)
    }

    static func gameBody(_ size: CGFloat) -> Font {
        .system(size: size, weight: .bold, design: .rounded)
    }
}

// MARK: - Imágenes y dibujo

enum Art {
    private static var cache: [String: UIImage] = [:]
    private static var missing: Set<String> = []

    /// Imagen del catálogo de assets (nil si falta, nunca crashea).
    static func image(_ name: String) -> UIImage? {
        if let i = cache[name] { return i }
        if missing.contains(name) { return nil }
        if let i = UIImage(named: name) {
            cache[name] = i
            return i
        }
        missing.insert(name)
        return nil
    }

    static func render(_ size: CGSize, opaque: Bool = false, _ draw: (CGContext) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat.default()
        format.opaque = opaque
        let s = CGSize(width: max(1, size.width), height: max(1, size.height))
        return UIGraphicsImageRenderer(size: s, format: format).image { draw($0.cgContext) }
    }

    /// Redibuja una imagen al tamaño exacto (en puntos) en que se va a mostrar.
    static func resized(_ img: UIImage, to size: CGSize) -> UIImage {
        render(size) { ctx in
            ctx.interpolationQuality = .high
            img.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    static func gradient(_ ctx: CGContext, in rect: CGRect, colors: [UIColor],
                         locations: [CGFloat], vertical: Bool = true) {
        let cg = colors.map { $0.cgColor } as CFArray
        guard let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cg, locations: locations) else { return }
        ctx.saveGState()
        ctx.clip(to: rect)
        let start = vertical ? CGPoint(x: rect.midX, y: rect.minY) : CGPoint(x: rect.minX, y: rect.midY)
        let end = vertical ? CGPoint(x: rect.midX, y: rect.maxY) : CGPoint(x: rect.maxX, y: rect.midY)
        ctx.drawLinearGradient(g, start: start, end: end, options: [])
        ctx.restoreGState()
    }

    /// Repite una imagen como mosaico dentro de un rectángulo.
    static func tile(_ img: UIImage, in rect: CGRect, tile: CGSize, ctx: CGContext) {
        guard tile.width > 0.5, tile.height > 0.5 else { return }
        ctx.saveGState()
        ctx.clip(to: rect)
        var y = rect.minY
        while y < rect.maxY {
            var x = rect.minX
            while x < rect.maxX {
                img.draw(in: CGRect(x: x, y: y, width: tile.width, height: tile.height))
                x += tile.width
            }
            y += tile.height
        }
        ctx.restoreGState()
    }

    static func softCircle(_ d: CGFloat, color: UIColor = .white) -> UIImage {
        render(CGSize(width: d, height: d)) { ctx in
            let cg = [color.cgColor, color.withAlphaComponent(0).cgColor] as CFArray
            guard let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cg, locations: [0, 1]) else { return }
            let c = CGPoint(x: d / 2, y: d / 2)
            ctx.drawRadialGradient(g, startCenter: c, startRadius: 0, endCenter: c, endRadius: d / 2, options: [])
        }
    }

    static func star(_ d: CGFloat, color: UIColor = .white) -> UIImage {
        render(CGSize(width: d, height: d)) { ctx in
            let c = CGPoint(x: d / 2, y: d / 2)
            let p = UIBezierPath()
            let outer = d / 2, inner = d * 0.12
            for k in 0..<8 {
                let a = CGFloat(k) * .pi / 4 - .pi / 2
                let r = k % 2 == 0 ? outer : inner
                let pt = CGPoint(x: c.x + cos(a) * r, y: c.y + sin(a) * r)
                if k == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.close()
            ctx.setFillColor(color.cgColor)
            ctx.addPath(p.cgPath)
            ctx.fillPath()
        }
    }

    static func clod(_ d: CGFloat) -> UIImage {
        render(CGSize(width: d, height: d)) { ctx in
            let p = UIBezierPath()
            let pts: [CGPoint] = [
                CGPoint(x: 0.15, y: 0.35), CGPoint(x: 0.45, y: 0.08), CGPoint(x: 0.85, y: 0.22),
                CGPoint(x: 0.95, y: 0.62), CGPoint(x: 0.6, y: 0.95), CGPoint(x: 0.18, y: 0.8),
            ]
            for (k, q) in pts.enumerated() {
                let pt = CGPoint(x: q.x * d, y: q.y * d)
                if k == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.close()
            ctx.setFillColor(UIColor(white: 0.92, alpha: 1).cgColor)
            ctx.addPath(p.cgPath)
            ctx.fillPath()
            ctx.setFillColor(UIColor(white: 1, alpha: 1).cgColor)
            ctx.fillEllipse(in: CGRect(x: d * 0.35, y: d * 0.25, width: d * 0.3, height: d * 0.22))
        }
    }

    static func symbol(_ name: String, size: CGFloat, color: UIColor) -> UIImage? {
        let cfg = UIImage.SymbolConfiguration(pointSize: size, weight: .bold)
        return UIImage(systemName: name, withConfiguration: cfg)?.withTintColor(color, renderingMode: .alwaysOriginal)
    }
}

// MARK: - Imagen de juego en SwiftUI (con reemplazo si falta)

struct GameImage: View {
    let name: String
    var size: CGFloat
    var fallback: String = "questionmark.circle.fill"

    var body: some View {
        Group {
            if let ui = Art.image(name) {
                Image(uiImage: ui)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            } else {
                Image(systemName: fallback)
                    .resizable()
                    .scaledToFit()
                    .foregroundColor(.gYellow)
                    .padding(size * 0.12)
            }
        }
        .frame(width: size, height: size)
    }
}

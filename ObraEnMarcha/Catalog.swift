import Foundation
import UIKit

// MARK: - Herramientas

struct Tool {
    let name: String
    let image: String     // nombre de la imagen en Assets.xcassets
    let radius: CGFloat   // alcance de cada palada (puntos)
    let capacity: Int     // carga base de la carretilla
    let power: Int        // golpes por palada (rompe tosca y piedra más rápido)
    let price: Double
}

// MARK: - Obras (niveles)

struct Obra {
    let name: String
    let cols: Int
    let rows: Int
    let toscaChance: Double
    let piedraChance: Double
    let tesoroChance: Double
    let valueMult: Double
    let reward: Double
}

// MARK: - Tipos de suelo

enum CellKind: Int {
    case tierra = 0, tosca, piedra, tesoro

    var maxHP: Int {
        switch self {
        case .tierra: return 1
        case .tosca: return 3
        case .piedra: return 7
        case .tesoro: return 4
        }
    }

    var value: Double {
        switch self {
        // Las celdas ahora son más chicas (más detalle): cada una vale la mitad
        // y la carretilla lleva el doble, así la economía queda igual por superficie.
        case .tierra: return 0.5
        case .tosca: return 1.5
        case .piedra: return 4
        case .tesoro: return 40
        }
    }

    var rgb: (CGFloat, CGFloat, CGFloat) {
        switch self {
        case .tierra: return (0.58, 0.40, 0.24)
        case .tosca: return (0.80, 0.68, 0.46)
        case .piedra: return (0.55, 0.56, 0.60)
        case .tesoro: return (0.98, 0.80, 0.20)
        }
    }
}

enum Catalog {
    static let tools: [Tool] = [
        Tool(name: "Pala", image: "tool_pala", radius: 16, capacity: 24, power: 1, price: 0),
        Tool(name: "Pala ancha", image: "tool_pala_ancha", radius: 23, capacity: 50, power: 1, price: 400),
        Tool(name: "Pico y pala", image: "tool_pico", radius: 26, capacity: 90, power: 2, price: 3_000),
        Tool(name: "Minicargadora", image: "tool_minicargadora", radius: 34, capacity: 200, power: 3, price: 25_000),
        Tool(name: "Retroexcavadora", image: "tool_retro", radius: 44, capacity: 480, power: 5, price: 200_000),
        Tool(name: "Excavadora gigante", image: "tool_excavadora", radius: 58, capacity: 1_200, power: 9, price: 1_600_000),
    ]

    private static let obraNames = [
        "Lote en Funes",
        "Zanjas para cimientos",
        "Pileta de barrio",
        "Cochera subterránea",
        "Sótano del edificio",
        "Cantera",
    ]

    static func obra(_ i: Int) -> Obra {
        let k = i % obraNames.count
        let cycle = i / obraNames.count
        let level = Double(i)
        let cols = min(26 + k * 2 + cycle * 2, 36)
        let rows = Int((Double(cols) * 1.05).rounded())
        let name = cycle == 0 ? obraNames[k] : "\(obraNames[k]) \(cycle + 1)"
        return Obra(
            name: name,
            cols: cols,
            rows: rows,
            toscaChance: min(0.10 + 0.07 * level, 0.40),
            piedraChance: min(0.02 + 0.045 * level, 0.30),
            tesoroChance: 0.006,
            valueMult: pow(1.9, level),
            reward: (500 * pow(2.4, level)).rounded()
        )
    }
}

// MARK: - Generador aleatorio con semilla (cada obra siempre sale igual)

struct SeededRNG: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

// MARK: - Formato de plata

enum Fmt {
    private static let intFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = Locale(identifier: "es_AR")
        f.maximumFractionDigits = 0
        return f
    }()

    static func money(_ v: Double) -> String {
        let a = abs(v)
        if a < 10_000 {
            return "$" + (intFormatter.string(from: NSNumber(value: v.rounded())) ?? "\(Int(v))")
        }
        let table: [(Double, String)] = [(1e12, "B"), (1e9, "MM"), (1e6, "M"), (1e3, "K")]
        for (d, s) in table where a >= d {
            return "$" + String(format: "%.1f", v / d) + s
        }
        return "$\(Int(v))"
    }
}

// MARK: - Vibración

enum Haptics {
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private static let notify = UINotificationFeedbackGenerator()

    static func tap() { light.impactOccurred() }
    static func hit(_ intensity: CGFloat = 0.7) { rigid.impactOccurred(intensity: intensity) }
    static func success() { notify.notificationOccurred(.success) }
    static func error() { notify.notificationOccurred(.error) }
}

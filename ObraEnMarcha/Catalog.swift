import Foundation
import UIKit

// MARK: - Herramientas

struct Tool {
    let name: String
    let image: String     // nombre de la imagen en Assets.xcassets
    let model: String     // modelo 3D (Models/<model>.usdz)
    let radius: Float     // alcance de cada palada (en bloques)
    let capacity: Int     // carga base de la carretilla (bloques)
    let power: Int        // golpes por palada (rompe tosca y piedra más rápido)
    let price: Double

    /// Las máquinas cavan desde el borde del pozo; las herramientas de mano, en el punto tocado.
    var isMachine: Bool { model.hasPrefix("machine_") }
}

// MARK: - Obras (niveles)

struct Obra {
    let name: String
    let width: Int    // bloques en X
    let length: Int   // bloques en Z
    let layers: Int   // bloques de profundidad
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

    /// Valor base de un bloque (el lote 3D tiene muchos más bloques que la grilla 2D,
    /// así que cada uno vale menos y la carretilla lleva más). Más profundo paga más: ver `value(depth:)`.
    var value: Double {
        switch self {
        case .tierra: return 0.12
        case .tosca: return 0.35
        case .piedra: return 0.9
        case .tesoro: return 12
        }
    }

    /// Valor según la profundidad (0 = arriba, 1 = fondo del lote).
    func value(depth: Double) -> Double { value * (1 + 1.2 * depth) }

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
        Tool(name: "Pala", image: "tool_pala", model: "tool_shovel",
             radius: 1.3, capacity: 100, power: 1, price: 0),
        Tool(name: "Pala ancha", image: "tool_pala_ancha", model: "tool_shovel",
             radius: 1.65, capacity: 220, power: 1, price: 400),
        Tool(name: "Pico y pala", image: "tool_pico", model: "tool_pickaxe",
             radius: 1.95, capacity: 400, power: 2, price: 3_000),
        Tool(name: "Minicargadora", image: "tool_minicargadora", model: "machine_skidsteer",
             radius: 2.4, capacity: 900, power: 3, price: 25_000),
        Tool(name: "Retroexcavadora", image: "tool_retro", model: "machine_backhoe",
             radius: 3.0, capacity: 2_200, power: 5, price: 200_000),
        Tool(name: "Excavadora gigante", image: "tool_excavadora", model: "machine_excavator",
             radius: 3.8, capacity: 5_500, power: 9, price: 1_600_000),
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
        let width = min(18 + k * 2 + cycle * 2, 28)
        let layers = min(12 + k + cycle, 20)
        let name = cycle == 0 ? obraNames[k] : "\(obraNames[k]) \(cycle + 1)"
        return Obra(
            name: name,
            width: width,
            length: width,
            layers: layers,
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

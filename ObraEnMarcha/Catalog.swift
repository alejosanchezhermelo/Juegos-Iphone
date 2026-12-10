import Foundation
import UIKit

// MARK: - Herramientas

/// Escalera de herramientas: cada una se juega distinto (no sólo cambian los números).
enum ToolID: String, CaseIterable {
    case hand, shovel, pickaxe, jackhammer, skidsteer, backhoe, dynamite, excavator, bucketwheel
}

/// Mejoras de cada herramienta (cada herramienta tiene las suyas, con nivel propio).
enum UpgradeKind: Int {
    case size, force, speed, blast, charges

    var title: String {
        switch self {
        case .size: return "Tamaño"
        case .force: return "Fuerza"
        case .speed: return "Velocidad"
        case .blast: return "Potencia"
        case .charges: return "Cartuchos por detonación"
        }
    }

    var symbol: String {
        switch self {
        case .size: return "arrow.up.left.and.arrow.down.right"
        case .force: return "bolt.fill"
        case .speed: return "hare.fill"
        case .blast: return "flame.fill"
        case .charges: return "square.stack.3d.up.fill"
        }
    }

    var maxLevel: Int {
        switch self {
        case .size: return 8
        case .force: return 8
        case .speed: return 10
        case .blast: return 8
        case .charges: return 6
        }
    }

    var priceMult: Double {
        switch self {
        case .size: return 1.0
        case .force: return 0.85
        case .speed: return 0.9
        case .blast: return 1.1
        case .charges: return 1.3
        }
    }
}

struct Tool {
    let id: ToolID
    let name: String
    let image: String     // ícono en Assets.xcassets
    let model: String     // modelo 3D (Models/<model>.usdz)
    let blurb: String     // cómo se usa (se muestra en la tienda y al elegirla)
    let radius: Float     // alcance de cada golpe (en bloques)
    let depth: Float      // profundidad por golpe en el centro
    let interval: Double  // segundos entre golpes (o espera entre mordiscos)
    let force: Float      // fuerza base (la tierra pide 1, la tosca 3, la piedra 7)
    let toscaMult: Float  // bonus contra la tosca
    let piedraMult: Float // bonus contra la piedra
    let capacity: Int     // carga de la carretilla/camión con esta herramienta
    let price: Double
    let upgrades: [UpgradeKind]

    var isMachine: Bool { model.hasPrefix("machine_") }

    /// Nombre corto para el HUD (los largos no entran en la pastilla).
    var shortName: String {
        switch id {
        case .jackhammer: return "Martillo"
        case .skidsteer: return "Minicargadora"
        case .backhoe: return "Retro"
        case .excavator: return "Excavadora"
        default: return name
        }
    }
}

// MARK: - Dificultad

enum Difficulty: Int, CaseIterable {
    case facil = 0, normal, dificil

    var name: String {
        switch self {
        case .facil: return "Fácil"
        case .normal: return "Normal"
        case .dificil: return "Difícil"
        }
    }

    var priceMult: Double { [0.6, 1.0, 1.6][rawValue] }
    var payMult: Double { [1.5, 1.0, 0.75][rawValue] }
    /// Dureza de la tosca y la piedra.
    var hardMult: Float { [0.7, 1.0, 1.35][rawValue] }
    /// Qué parte de lo que gana la cuadrilla se cobra mientras no jugás.
    var offlineMult: Double { [0.8, 0.5, 0.3][rawValue] }

    var summary: String {
        switch self {
        case .facil: return "Precios ×0,6 · la tierra paga ×1,5 · suelo más blando · más ganancias offline"
        case .normal: return "Precios, pago y dureza del suelo normales"
        case .dificil: return "Precios ×1,6 · la tierra paga ×0,75 · suelo más duro · menos ganancias offline"
        }
    }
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

    /// Valor de un bloque³ de este suelo. Más profundo paga más: ver `value(depth:)`.
    var value: Double {
        switch self {
        case .tierra: return 0.75
        case .tosca: return 2.0
        case .piedra: return 5.0
        case .tesoro: return 60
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
        Tool(id: .hand, name: "Mano", image: "tool_mano", model: "tool_hand",
             blurb: "Arrastrá el dedo y sacá tierra de a poquito.",
             radius: 0.75, depth: 0.22, interval: 0.12, force: 1.0, toscaMult: 1, piedraMult: 1,
             capacity: 10, price: 0, upgrades: [.size, .force, .speed]),
        Tool(id: .shovel, name: "Pala", image: "tool_pala", model: "tool_shovel",
             blurb: "Paladas medianas: rinde en la tierra blanda.",
             radius: 1.3, depth: 0.42, interval: 0.17, force: 1.6, toscaMult: 1, piedraMult: 1,
             capacity: 22, price: 60, upgrades: [.size, .force, .speed]),
        Tool(id: .pickaxe, name: "Pico", image: "tool_pico", model: "tool_pickaxe",
             blurb: "Golpes fuertes y lentos que parten la tosca.",
             radius: 1.15, depth: 0.8, interval: 0.3, force: 2.0, toscaMult: 2.4, piedraMult: 1.3,
             capacity: 60, price: 450, upgrades: [.size, .force, .speed]),
        Tool(id: .jackhammer, name: "Martillo neumático", image: "tool_martillo", model: "tool_jackhammer",
             blurb: "Mantené el dedo en un punto: perfora rápido y rompe la piedra.",
             radius: 0.9, depth: 0.2, interval: 0.05, force: 3.0, toscaMult: 1.5, piedraMult: 3.2,
             capacity: 100, price: 2_500, upgrades: [.size, .force, .speed]),
        Tool(id: .skidsteer, name: "Minicargadora", image: "tool_minicargadora", model: "machine_skidsteer",
             blurb: "Arrastrá en línea: barre una franja ancha de la capa de arriba.",
             radius: 1.5, depth: 0.16, interval: 0.07, force: 2.6, toscaMult: 1.0, piedraMult: 0.45,
             capacity: 160, price: 12_000, upgrades: [.size, .force, .speed]),
        Tool(id: .backhoe, name: "Retroexcavadora", image: "tool_retro", model: "machine_backhoe",
             blurb: "Tocá un punto: el brazo va y saca un mordisco grande y profundo.",
             radius: 2.3, depth: 2.2, interval: 0.8, force: 5, toscaMult: 1.2, piedraMult: 1.0,
             capacity: 360, price: 70_000, upgrades: [.size, .force, .speed]),
        Tool(id: .dynamite, name: "Dinamita", image: "tool_dinamita", model: "dynamite",
             blurb: "Tocá para poner cartuchos y apretá ¡DETONAR! Lo mejor contra la piedra.",
             radius: 2.4, depth: 2.6, interval: 0.15, force: 12, toscaMult: 1, piedraMult: 1.4,
             capacity: 600, price: 350_000, upgrades: [.blast, .charges]),
        Tool(id: .excavator, name: "Excavadora gigante", image: "tool_excavadora", model: "machine_excavator",
             blurb: "Tocá o arrastrá: mordiscos enormes en cualquier capa.",
             radius: 3.2, depth: 1.5, interval: 0.45, force: 8, toscaMult: 1, piedraMult: 1.1,
             capacity: 900, price: 1_800_000, upgrades: [.size, .force, .speed]),
        Tool(id: .bucketwheel, name: "Rotopala", image: "tool_rotopala", model: "machine_bucketwheel",
             blurb: "Arrastrá: la rueda gira y se come una franja enorme sin parar.",
             radius: 3.8, depth: 0.32, interval: 0.07, force: 12, toscaMult: 1, piedraMult: 1,
             capacity: 2_400, price: 12_000_000, upgrades: [.size, .force, .speed]),
    ]

    static func index(of id: ToolID) -> Int { tools.firstIndex { $0.id == id } ?? 0 }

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
        let layers = min(6 + k + cycle, 12)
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
        guard v.isFinite else { return "$∞" }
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
    private static let heavyGen = UIImpactFeedbackGenerator(style: .heavy)
    private static let soft = UIImpactFeedbackGenerator(style: .soft)
    static func heavy(_ intensity: CGFloat = 1) { heavyGen.impactOccurred(intensity: intensity) }
    /// Golpecitos seguidos (martillo neumático): se llama muchas veces por segundo.
    static func buzz(_ intensity: CGFloat = 0.55) { soft.impactOccurred(intensity: intensity) }
    static func error() { notify.notificationOccurred(.error) }
}

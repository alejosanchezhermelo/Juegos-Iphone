import Foundation
import SwiftUI

/// Todo el progreso del jugador. Se guarda en el iPhone (UserDefaults).
final class GameState: ObservableObject {
    static let goal = 0.75  // porcentaje del volumen del lote a excavar para terminar la obra
    static let cellSize: Float = 0.25   // separación de los vértices del terreno (en bloques)

    @Published var money: Double = 0
    @Published var toolIndex = 0
    @Published var capacityLevel = 0
    @Published var speedLevel = 0
    @Published var valueLevel = 0
    @Published var workers = 0
    @Published var obraIndex = 0
    @Published var load = 0
    @Published var loadValue: Double = 0
    @Published var progress: Double = 0
    @Published var turboUntil = Date.distantPast
    @Published var coffeeUntil = Date.distantPast
    @Published var offlineEarnings: Double = 0
    @Published var showObraComplete = false
    /// El camión salió a vender y todavía no volvió (no se guarda).
    @Published var truckAway = false
    /// Sube cada vez que las monedas de una venta llegan al contador (para animar el HUD).
    @Published var coinPulse = 0

    var completedCurrent = false
    var totalEarned: Double = 0
    var lastActive = Date()

    // Estado del lote actual: un campo de alturas (profundidad cavada en cada vértice).
    // Índice = j * (lotNX + 1) + i; el vértice (i, j) está en x = i * cellSize, z = j * cellSize.
    var lotW = 0          // ancho en X (bloques)
    var lotD = 0          // fondo en Z
    var lotH = 0          // profundidad máxima
    var lotNX = 0
    var lotNZ = 0
    var lotDepth: [Float] = []
    var removedVolume: Double = 0
    var treasures: [BuriedTreasure] = []
    var foundTreasures = Set<Int>()
    /// Fracción de carga que todavía no completa una unidad.
    var loadFraction: Double = 0
    /// Cambia cada vez que se genera un lote nuevo (la escena lo usa para rearmarse).
    var gridGeneration = 0
    private var layerPhase: [Float] = [0, 0, 0, 0, 0, 0]

    var totalVolume: Double { Double(lotNX + 1) * Double(lotNZ + 1) * Double(GameState.cellSize * GameState.cellSize) * Double(lotH) }

    // MARK: Valores derivados

    var tool: Tool { Catalog.tools[min(toolIndex, Catalog.tools.count - 1)] }
    var nextTool: Tool? { toolIndex + 1 < Catalog.tools.count ? Catalog.tools[toolIndex + 1] : nil }
    var obra: Obra { Catalog.obra(obraIndex) }

    var capacity: Int { capacity(atLevel: capacityLevel) }
    var nextCapacity: Int { capacity(atLevel: capacityLevel + 1) }
    private func capacity(atLevel l: Int) -> Int {
        Int((Double(tool.capacity) * pow(1.3, Double(l))).rounded())
    }

    var upgradeValueMult: Double { pow(1.22, Double(valueLevel)) }
    var turboActive: Bool { turboUntil > Date() }
    var coffeeActive: Bool { coffeeUntil > Date() }
    var sellMultiplier: Double { upgradeValueMult * obra.valueMult * (turboActive ? 2 : 1) }
    var digInterval: TimeInterval { 0.17 / (1 + 0.2 * Double(speedLevel)) }
    var workerInterval: TimeInterval { coffeeActive ? 0.5 : 1.5 }
    var isFull: Bool { load >= capacity }
    var speedMaxed: Bool { speedLevel >= 15 }

    // MARK: Precios (suben con cada compra)

    var capacityCost: Double { price(60, 1.7, capacityLevel) }
    var speedCost: Double { price(90, 1.75, speedLevel) }
    var valueCost: Double { price(150, 1.8, valueLevel) }
    var workerCost: Double { price(300, 1.85, workers) }
    var turboCost: Double { price(250, 2.0, obraIndex) }
    var coffeeCost: Double { price(400, 2.0, obraIndex) }

    private func price(_ base: Double, _ growth: Double, _ level: Int) -> Double {
        (base * pow(growth, Double(level))).rounded()
    }

    // MARK: Compras

    private func pay(_ p: Double) -> Bool {
        guard money >= p else { Haptics.error(); return false }
        money -= p
        Haptics.success()
        return true
    }

    func buyNextTool() {
        guard let t = nextTool, pay(t.price) else { return }
        toolIndex += 1
        save()
    }

    func buyCapacity() {
        guard pay(capacityCost) else { return }
        capacityLevel += 1
        save()
    }

    func buySpeed() {
        guard !speedMaxed, pay(speedCost) else { return }
        speedLevel += 1
        save()
    }

    func buyValue() {
        guard pay(valueCost) else { return }
        valueLevel += 1
        save()
    }

    func hireWorker() {
        guard pay(workerCost) else { return }
        workers += 1
        save()
    }

    func buyTurbo() {
        guard pay(turboCost) else { return }
        turboUntil = max(turboUntil, Date()).addingTimeInterval(60)
        save()
    }

    func buyCoffee() {
        guard pay(coffeeCost) else { return }
        coffeeUntil = max(coffeeUntil, Date()).addingTimeInterval(60)
        save()
    }

    // MARK: Juego

    /// Suma tierra a la carretilla (volumen en bloques³ y su valor).
    func addVolume(_ v: Double, value: Double) {
        guard v > 0 else { return }
        loadFraction += v
        loadValue += value
        if loadFraction >= 1 {
            let whole = Int(loadFraction)
            loadFraction -= Double(whole)
            load = min(capacity, load + whole)
        }
    }

    /// Un tesoro encontrado se cobra en el acto.
    func earnTreasure(_ base: Double) -> Double {
        let e = max(1, (base * sellMultiplier).rounded())
        money += e
        totalEarned += e
        return e
    }

    /// Vende la carga de la carretilla y devuelve lo ganado.
    func sell() -> Double {
        let earned = max(1, (loadValue * sellMultiplier).rounded())
        money += earned
        totalEarned += earned
        load = 0
        loadValue = 0
        loadFraction = 0
        save()
        return earned
    }

    /// Lo que gana la cuadrilla cuando rompe bloques (va directo a la caja).
    func earnFromWorkers(raw: Double) -> Double {
        let e = max(1, (raw * upgradeValueMult * obra.valueMult * 0.6 * (turboActive ? 2 : 1)).rounded())
        money += e
        totalEarned += e
        return e
    }

    /// Cada obrero saca ~0,6 bloques³ cada 1,5 s, que valen ~1 en promedio.
    var workerIncomePerSecond: Double {
        Double(workers) * 0.6 / 1.5 * upgradeValueMult * obra.valueMult * 0.6
    }

    func completeObra() {
        guard !completedCurrent else { return }
        completedCurrent = true
        showObraComplete = true
        Haptics.success()
        save()
    }

    func nextObra() {
        money += obra.reward
        totalEarned += obra.reward
        obraIndex += 1
        completedCurrent = false
        showObraComplete = false
        progress = 0
        generateLot()
        save()
    }

    func updateProgress() {
        let total = totalVolume
        guard total > 0 else { return }
        let p = min(1, removedVolume / total)
        if abs(progress - p) > 0.0005 { progress = p }
        if p >= GameState.goal && !completedCurrent { completeObra() }
    }

    // MARK: Capas del suelo (deterministas: la misma función decide dureza, valor y color)

    private var layerTierra: Float { max(0.22, 0.36 - 0.025 * Float(obraIndex)) }
    private var layerTosca: Float { max(0.48, 0.7 - 0.035 * Float(obraIndex)) }

    func layer(x: Float, z: Float, depth d: Float) -> CellKind {
        let H = Float(lotH)
        let p = layerPhase
        let n1 = 0.5 * sin(x * 0.31 + p[0]) + 0.5 * sin(z * 0.27 + p[1])
        let n2 = 0.5 * sin(x * 0.23 + z * 0.19 + p[2]) + 0.5 * cos(z * 0.33 - x * 0.12 + p[3])
        let tierraEnd = H * (layerTierra + 0.07 * n1)
        let toscaEnd = H * (layerTosca + 0.07 * n2)
        let pocket = sin(x * 0.55 + p[4]) * sin(z * 0.5 + p[5]) * sin(d * 0.9 + p[0])
        if d < tierraEnd {
            return pocket > 0.7 - Float(obra.toscaChance) ? .tosca : .tierra
        }
        if d < toscaEnd {
            return pocket < -0.85 + Float(obra.piedraChance) ? .piedra : .tosca
        }
        return pocket > 0.75 ? .tosca : .piedra
    }

    @inline(__always) func lotIndex(_ i: Int, _ j: Int) -> Int { j * (lotNX + 1) + i }

    /// Profundidad cavada en un punto cualquiera (interpolada).
    func depthAt(x: Float, z: Float) -> Float {
        let cs = GameState.cellSize
        let fx = min(max(x / cs, 0), Float(lotNX)), fz = min(max(z / cs, 0), Float(lotNZ))
        let i = min(Int(fx), lotNX - 1), j = min(Int(fz), lotNZ - 1)
        let tx = fx - Float(i), tz = fz - Float(j)
        let a = lotDepth[lotIndex(i, j)], b = lotDepth[lotIndex(i + 1, j)]
        let c = lotDepth[lotIndex(i, j + 1)], d = lotDepth[lotIndex(i + 1, j + 1)]
        return (a * (1 - tx) + b * tx) * (1 - tz) + (c * (1 - tx) + d * tx) * tz
    }

    private func setupLayers() {
        var rng = SeededRNG(seed: UInt64(obraIndex + 1) &* 7919)
        layerPhase = (0..<6).map { _ in Float(Double.random(in: 0...6.28, using: &rng)) }
        // Tesoros y reliquias enterrados (siempre los mismos para cada obra)
        treasures = []
        let W = Float(lotW), D = Float(lotD), H = Float(lotH)
        let count = 6 + min(obraIndex, 6)
        for k in 0..<count {
            let kind = k == 0 ? 2 : (k % 2)
            let depth = kind == 2 ? Float.random(in: (H * 0.55)...(H - 0.9), using: &rng)
                                  : Float.random(in: 0.9...(H - 0.5), using: &rng)
            let margin: Float = kind == 2 ? 3 : 1.5
            let x = Float.random(in: margin...(W - margin), using: &rng)
            let z = Float.random(in: margin...(D - margin), using: &rng)
            let base: Double = kind == 2 ? 400 : (kind == 1 ? 60 : 40)
            treasures.append(BuriedTreasure(x: x, z: z, depth: depth, kind: kind,
                                            value: base * (1 + Double(depth / H)),
                                            yaw: Float.random(in: 0...6.28, using: &rng)))
        }
    }

    func generateLot() {
        let o = obra
        lotW = o.width
        lotD = o.length
        lotH = o.layers
        lotNX = Int((Float(lotW) / GameState.cellSize).rounded())
        lotNZ = Int((Float(lotD) / GameState.cellSize).rounded())
        lotDepth = [Float](repeating: 0, count: (lotNX + 1) * (lotNZ + 1))
        removedVolume = 0
        foundTreasures = []
        setupLayers()
        gridGeneration += 1
    }

    func recomputeRemoved() {
        let a = Double(GameState.cellSize * GameState.cellSize)
        var v = 0.0
        for d in lotDepth { v += Double(d) }
        removedVolume = v * a
    }

    // MARK: Ganancias mientras no jugás

    func computeOffline() {
        let elapsed = min(Date().timeIntervalSince(lastActive), 2 * 3600)
        lastActive = Date()
        guard elapsed > 60, workers > 0 else { return }
        let e = (workerIncomePerSecond * elapsed * 0.5).rounded()
        if e >= 1 { offlineEarnings += e }
    }

    func collectOffline() {
        money += offlineEarnings
        totalEarned += offlineEarnings
        offlineEarnings = 0
        save()
    }

    // MARK: Guardado

    private struct SaveData: Codable {
        var money: Double
        var toolIndex: Int
        var capacityLevel: Int
        var speedLevel: Int
        var valueLevel: Int
        var workers: Int
        var obraIndex: Int
        var load: Int
        var loadValue: Double
        var turboUntil: Date
        var coffeeUntil: Date
        var completedCurrent: Bool
        var totalEarned: Double
        var lastActive: Date
        // Lote 3D (las partidas viejas no lo tienen: se arma el lote de nuevo)
        var lotW: Int?
        var lotD: Int?
        var lotH: Int?
        /// Profundidad de cada vértice en milímetros (UInt16, little endian).
        var lotDepth: Data?
        var found: [Int]?
        var loadFraction: Double?
    }

    private static let saveKey = "obraEnMarcha.save.v1"

    func save() {
        lastActive = Date()
        var packed = Data(count: lotDepth.count * 2)
        packed.withUnsafeMutableBytes { (buf: UnsafeMutableRawBufferPointer) in
            for i in 0..<lotDepth.count {
                let mm = UInt16(min(65_000, max(0, (lotDepth[i] * 1000).rounded())))
                buf[i * 2] = UInt8(mm & 0xFF)
                buf[i * 2 + 1] = UInt8(mm >> 8)
            }
        }
        let d = SaveData(
            money: money, toolIndex: toolIndex, capacityLevel: capacityLevel,
            speedLevel: speedLevel, valueLevel: valueLevel, workers: workers,
            obraIndex: obraIndex, load: load, loadValue: loadValue,
            turboUntil: turboUntil, coffeeUntil: coffeeUntil,
            completedCurrent: completedCurrent, totalEarned: totalEarned,
            lastActive: lastActive, lotW: lotW, lotD: lotD, lotH: lotH, lotDepth: packed,
            found: Array(foundTreasures), loadFraction: loadFraction
        )
        if let data = try? JSONEncoder().encode(d) {
            UserDefaults.standard.set(data, forKey: Self.saveKey)
        }
    }

    static func loadFromDisk() -> GameState {
        let g = GameState()
        let demo = UserDefaults.standard.string(forKey: "demo")
        if demo == nil, let data = UserDefaults.standard.data(forKey: saveKey),
           let d = try? JSONDecoder().decode(SaveData.self, from: data) {
            g.money = d.money
            g.toolIndex = d.toolIndex
            g.capacityLevel = d.capacityLevel
            g.speedLevel = d.speedLevel
            g.valueLevel = d.valueLevel
            g.workers = d.workers
            g.obraIndex = d.obraIndex
            g.load = d.load
            g.loadValue = d.loadValue
            g.turboUntil = d.turboUntil
            g.coffeeUntil = d.coffeeUntil
            g.completedCurrent = d.completedCurrent
            g.showObraComplete = d.completedCurrent
            g.totalEarned = d.totalEarned
            g.lastActive = d.lastActive
            g.loadFraction = d.loadFraction ?? 0
            if let w = d.lotW, let h = d.lotH, let dd = d.lotD, let data = d.lotDepth,
               w == g.obra.width, h == g.obra.layers, dd == g.obra.length {
                g.generateLot()
                if data.count == g.lotDepth.count * 2 {
                    let bytes = [UInt8](data)
                    for i in 0..<g.lotDepth.count {
                        let mm = UInt16(bytes[i * 2]) | (UInt16(bytes[i * 2 + 1]) << 8)
                        g.lotDepth[i] = min(Float(h), Float(mm) / 1000)
                    }
                    g.foundTreasures = Set(d.found ?? [])
                    g.recomputeRemoved()
                }
            }
            // La carga se cuenta en bloques 3D (más chicos): si quedó algo raro, se recorta.
            g.load = min(g.load, g.capacity)
        }
        if g.lotDepth.isEmpty {
            // Partida nueva o partida vieja: se arma el lote desde cero (la plata y las compras se conservan)
            g.generateLot()
        }
        g.progress = min(1, g.removedVolume / max(g.totalVolume, 1))
        if let demo = demo {
            g.applyDemo(demo)
        } else {
            g.computeOffline()
        }
        return g
    }

    // MARK: Modo demo (solo para sacar capturas: se activa con el argumento -demo <estado>)

    var demoMode: String? { UserDefaults.standard.string(forKey: "demo") }

    func applyDemo(_ name: String) {
        obraIndex = 0
        generateLot()
        progress = 0
        guard name != "inicio" else { return }
        if name == "offline" {
            workers = 3
            money = 2_340
            totalEarned = 5_000
            offlineEarnings = 1_850
            return
        }
        money = 12_340
        toolIndex = 3
        capacityLevel = 3
        speedLevel = 2
        valueLevel = 2
        workers = 4
        totalEarned = 25_000
        load = Int(Double(capacity) * 0.7)
        loadValue = Double(load) * 2
        turboUntil = Date().addingTimeInterval(42)
        // Pozo con fondo plano, una terraza y la pared de atrás cortada a pique (se ven las capas)
        let cs = GameState.cellSize
        let W = Float(lotW), D = Float(lotD), H = Float(lotH)
        func smooth(_ e0: Float, _ e1: Float, _ x: Float) -> Float {
            let t = min(1, max(0, (x - e0) / (e1 - e0)))
            return t * t * (3 - 2 * t)
        }
        for j in 0...lotNZ {
            for i in 0...lotNX {
                let x = Float(i) * cs, z = Float(j) * cs
                let dx = (x - W * 0.52) / (W * 0.4), dz = (z - D * 0.36) / (D * 0.4)
                let r = pow(pow(abs(dx), 3) + pow(abs(dz), 3), 1 / 3)
                var d = H * 0.95 * (1 - smooth(0.5, 1.0, r))
                let terrace = H * 0.45 * (1 - smooth(1.0, 1.25, r))
                d = max(d, terrace)
                lotDepth[lotIndex(i, j)] = min(H, d)
            }
        }
        recomputeRemoved()
        for (k, t) in treasures.enumerated() where depthAt(x: t.x, z: t.z) > t.depth + 0.4 {
            foundTreasures.insert(k)
        }
        progress = min(1, removedVolume / max(totalVolume, 1))
        if name == "terminada" {
            completedCurrent = true
            showObraComplete = true
        }
    }
}

/// Algo enterrado en el lote (aparece cuando el terreno baja hasta ahí).
struct BuriedTreasure {
    let x: Float
    let z: Float
    let depth: Float
    let kind: Int        // 0 pepita de oro, 1 moneda antigua, 2 fósil de gliptodonte
    let value: Double
    let yaw: Float

    var model: String { ["gold_nugget", "relic_coin", "relic_glyptodon"][min(max(kind, 0), 2)] }
}

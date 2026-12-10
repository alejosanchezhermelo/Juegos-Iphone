import Foundation
import SwiftUI

/// Todo el progreso del jugador. Se guarda en el iPhone (UserDefaults).
final class GameState: ObservableObject {
    static let goal = 0.85  // porcentaje del lote a excavar para terminar la obra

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

    // Estado del lote actual: un volumen de bloques (lo usa la escena 3D).
    // Índice = (y * gridD + z) * gridW + x, con y = 0 la capa de arriba.
    var gridW = 0
    var gridH = 0
    var gridD = 0
    var voxKind: [UInt8] = []
    var voxHP: [UInt8] = []
    /// Bloques que quedan sin romper (se mantiene al día al cavar).
    var remainingBlocks = 0
    /// Cambia cada vez que se genera un lote nuevo (la escena lo usa para rearmarse).
    var gridGeneration = 0

    var totalBlocks: Int { gridW * gridH * gridD }

    @inline(__always) func voxIndex(_ x: Int, _ y: Int, _ z: Int) -> Int { (y * gridD + z) * gridW + x }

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

    func addLoad(value: Double) {
        load += 1
        loadValue += value
    }

    /// Vende la carga de la carretilla y devuelve lo ganado.
    func sell() -> Double {
        let earned = max(1, (loadValue * sellMultiplier).rounded())
        money += earned
        totalEarned += earned
        load = 0
        loadValue = 0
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

    /// Cada obrero da 3 golpes cada 1,5 s sobre bloques que valen ~0,2 en promedio.
    var workerIncomePerSecond: Double {
        Double(workers) * 3 * 0.2 / 1.5 * upgradeValueMult * obra.valueMult * 0.6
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
        generateGrid()
        save()
    }

    func updateProgress() {
        let total = totalBlocks
        guard total > 0 else { return }
        let p = 1 - Double(remainingBlocks) / Double(total)
        if abs(progress - p) > 0.0005 { progress = p }
        if p >= GameState.goal && !completedCurrent { completeObra() }
    }

    /// Tipo de suelo de la pared de tierra que rodea el lote (no se cava; solo se ve).
    func wallKind(x: Int, y: Int, z: Int) -> CellKind {
        let d = Double(y) / Double(max(gridH - 1, 1))
        let wob = 0.05 * sin(Double(x) * 0.7 + Double(z) * 0.45) + 0.04 * sin(Double(x + z) * 0.31 + 1.3)
        if d < layerTierra + wob { return .tierra }
        if d < layerTosca + wob { return .tosca }
        return .piedra
    }

    private var layerTierra: Double { max(0.2, 0.36 - 0.025 * Double(obraIndex)) }
    private var layerTosca: Double { max(0.45, 0.7 - 0.035 * Double(obraIndex)) }

    func generateGrid() {
        let o = obra
        var rng = SeededRNG(seed: UInt64(obraIndex + 1) &* 7919)
        gridW = o.width
        gridH = o.layers
        gridD = o.length
        gridGeneration += 1
        let n = gridW * gridH * gridD
        voxKind = [UInt8](repeating: 0, count: n)
        voxHP = [UInt8](repeating: 0, count: n)

        // Ondas suaves (deterministas) para que las capas no sean planas y haya bolsones.
        var allWaves: [(Double, Double, Double, Double)] = []
        for _ in 0..<9 {
            let a = Double.random(in: 0.18...0.55, using: &rng)
            let b = Double.random(in: 0.2...0.6, using: &rng)
            let c = Double.random(in: 0.18...0.55, using: &rng)
            let p = Double.random(in: 0...6.28, using: &rng)
            allWaves.append((a, b, c, p))
        }
        let layerWaves = Array(allWaves[0..<3])
        let pocketWaves = Array(allWaves[3..<6])
        let stoneWaves = Array(allWaves[6..<9])
        func eval(_ w: [(Double, Double, Double, Double)], _ x: Double, _ y: Double, _ z: Double) -> Double {
            var s = 0.0
            for (a, b, c, p) in w { s += sin(x * a + y * b * 0.5 + z * c + p) }
            return s / Double(w.count)
        }

        var count = 0
        for y in 0..<gridH {
            let d = Double(y) / Double(max(gridH - 1, 1))
            for z in 0..<gridD {
                for x in 0..<gridW {
                    let fx = Double(x), fy = Double(y), fz = Double(z)
                    let wob = 0.09 * eval(layerWaves, fx, 0, fz)
                    let pocket = eval(pocketWaves, fx, fy, fz)
                    let stone = eval(stoneWaves, fx, fy, fz)
                    let r = Double.random(in: 0..<1, using: &rng)
                    var kind: CellKind
                    if y == 0 {
                        kind = .tierra
                    } else if d < layerTierra + wob {
                        kind = pocket > 0.62 - o.toscaChance ? .tosca : .tierra
                        if r < o.piedraChance * 0.08 { kind = .piedra }
                    } else if d < layerTosca + wob {
                        kind = .tosca
                        if pocket < -0.7 { kind = .tierra }
                        if stone > 0.75 - o.piedraChance { kind = .piedra }
                    } else {
                        kind = stone < -0.55 ? .tosca : .piedra
                    }
                    if y >= 2 && r > 1 - o.tesoroChance * 0.5 * (0.3 + 1.6 * d) { kind = .tesoro }
                    let i = (y * gridD + z) * gridW + x
                    voxKind[i] = UInt8(kind.rawValue)
                    voxHP[i] = UInt8(kind.maxHP)
                    count += 1
                }
            }
        }
        remainingBlocks = count
    }

    func recountRemaining() {
        var c = 0
        for h in voxHP where h > 0 { c += 1 }
        remainingBlocks = c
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
        // Lote 3D (las partidas 2D viejas no los tienen: se arma el lote de nuevo)
        var gridW: Int?
        var gridH: Int?
        var gridD: Int?
        /// Un byte por bloque: tipo en los 2 bits altos (<< 6), golpes que le quedan en los bajos.
        var vox: Data?
    }

    private static let saveKey = "obraEnMarcha.save.v1"

    func save() {
        lastActive = Date()
        var packed = Data(count: voxHP.count)
        packed.withUnsafeMutableBytes { (buf: UnsafeMutableRawBufferPointer) in
            for i in 0..<voxHP.count {
                buf[i] = (voxKind[i] << 6) | (voxHP[i] & 0x3F)
            }
        }
        let d = SaveData(
            money: money, toolIndex: toolIndex, capacityLevel: capacityLevel,
            speedLevel: speedLevel, valueLevel: valueLevel, workers: workers,
            obraIndex: obraIndex, load: load, loadValue: loadValue,
            turboUntil: turboUntil, coffeeUntil: coffeeUntil,
            completedCurrent: completedCurrent, totalEarned: totalEarned,
            lastActive: lastActive, gridW: gridW, gridH: gridH, gridD: gridD, vox: packed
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
            if let w = d.gridW, let h = d.gridH, let dd = d.gridD, let vox = d.vox,
               w == g.obra.width, h == g.obra.layers, dd == g.obra.length, vox.count == w * h * dd {
                g.gridW = w
                g.gridH = h
                g.gridD = dd
                g.voxKind = vox.map { $0 >> 6 }
                g.voxHP = vox.map { $0 & 0x3F }
                g.gridGeneration += 1
                g.recountRemaining()
            }
            // La carga se cuenta en bloques 3D (más chicos): si quedó algo raro, se recorta.
            g.load = min(g.load, g.capacity)
        }
        if g.voxHP.isEmpty {
            // Partida nueva o partida 2D vieja: se arma el lote 3D desde cero (la plata y las compras se conservan)
            g.generateGrid()
        }
        g.progress = 1 - Double(g.remainingBlocks) / Double(max(g.totalBlocks, 1))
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
        generateGrid()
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
        loadValue = Double(load) * 0.3
        turboUntil = Date().addingTimeInterval(42)
        // Pozo escalonado (en terrazas) para que se vean las capas de suelo
        let cx = Double(gridW) * 0.52, cz = Double(gridD) * 0.5
        for z in 0..<gridD {
            for x in 0..<gridW {
                let dx = (Double(x) + 0.5 - cx) / (Double(gridW) * 0.5)
                let dz = (Double(z) + 0.5 - cz) / (Double(gridD) * 0.5)
                let r = max(abs(dx) * 0.9, abs(dz)) * 0.75 + sqrt(dx * dx + dz * dz) * 0.3
                var depth = Int((Double(gridH) * (1.12 - r * 1.05)).rounded(.down))
                depth = max(0, min(gridH, depth))
                if depth < gridH { depth -= depth % 2 }   // terrazas de 2 bloques
                if x <= 1 || z <= 1 || x >= gridW - 2 { depth = min(depth, 1) }
                for y in 0..<depth {
                    voxHP[voxIndex(x, y, z)] = 0
                }
            }
        }
        // Algunos bloques golpeados
        for i in stride(from: 0, to: voxHP.count, by: 7) where voxHP[i] > 1 {
            voxHP[i] = 1
        }
        recountRemaining()
        progress = 1 - Double(remainingBlocks) / Double(max(totalBlocks, 1))
        if name == "terminada" {
            completedCurrent = true
            showObraComplete = true
        }
    }
}

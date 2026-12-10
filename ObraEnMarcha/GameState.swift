import Foundation
import SwiftUI

/// Todo el progreso del jugador. Se guarda en el iPhone (UserDefaults).
final class GameState: ObservableObject {
    static let goal = 0.9   // porcentaje del lote a excavar para terminar la obra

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

    // Estado del lote actual (lo usa la escena)
    var gridCols = 0
    var gridRows = 0
    var cellKind: [Int] = []
    var cellHP: [Int] = []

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

    var workerIncomePerSecond: Double {
        Double(workers) / 1.5 * 1.5 * upgradeValueMult * obra.valueMult * 0.6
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

    func generateGrid() {
        let o = obra
        var rng = SeededRNG(seed: UInt64(obraIndex + 1) &* 7919)
        gridCols = o.cols
        gridRows = o.rows
        cellKind = []
        cellHP = []
        cellKind.reserveCapacity(o.cols * o.rows)
        cellHP.reserveCapacity(o.cols * o.rows)
        for r in 0..<o.rows {
            let depth = Double(r) / Double(max(o.rows - 1, 1))
            for _ in 0..<o.cols {
                let x = Double.random(in: 0..<1, using: &rng)
                let pT = o.tesoroChance * (0.5 + depth)
                let pP = o.piedraChance * (0.3 + 1.4 * depth)
                let pTo = o.toscaChance
                let kind: CellKind
                if x < pT {
                    kind = .tesoro
                } else if x < pT + pP {
                    kind = .piedra
                } else if x < pT + pP + pTo {
                    kind = .tosca
                } else {
                    kind = .tierra
                }
                cellKind.append(kind.rawValue)
                cellHP.append(kind.maxHP)
            }
        }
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
        var gridCols: Int
        var gridRows: Int
        var cellKind: [Int]
        var cellHP: [Int]
    }

    private static let saveKey = "obraEnMarcha.save.v1"

    func save() {
        lastActive = Date()
        let d = SaveData(
            money: money, toolIndex: toolIndex, capacityLevel: capacityLevel,
            speedLevel: speedLevel, valueLevel: valueLevel, workers: workers,
            obraIndex: obraIndex, load: load, loadValue: loadValue,
            turboUntil: turboUntil, coffeeUntil: coffeeUntil,
            completedCurrent: completedCurrent, totalEarned: totalEarned,
            lastActive: lastActive, gridCols: gridCols, gridRows: gridRows,
            cellKind: cellKind, cellHP: cellHP
        )
        if let data = try? JSONEncoder().encode(d) {
            UserDefaults.standard.set(data, forKey: Self.saveKey)
        }
    }

    static func loadFromDisk() -> GameState {
        let g = GameState()
        if let data = UserDefaults.standard.data(forKey: saveKey),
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
            g.gridCols = d.gridCols
            g.gridRows = d.gridRows
            g.cellKind = d.cellKind
            g.cellHP = d.cellHP
        }
        if g.cellHP.isEmpty || g.cellHP.count != g.gridCols * g.gridRows || g.cellKind.count != g.cellHP.count
            || g.gridCols != g.obra.cols || g.gridRows != g.obra.rows {
            // Partidas viejas tenían otra grilla: se arma el lote de nuevo con celdas más chicas
            g.generateGrid()
            g.progress = 0
        }
        if let demo = UserDefaults.standard.string(forKey: "demo") {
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
        guard name != "inicio" else { return }
        if name == "offline" {
            workers = 3
            money = 2_340
            totalEarned = 5_000
            offlineEarnings = 1_850
            return
        }
        money = 2_340
        toolIndex = 2
        capacityLevel = 3
        speedLevel = 2
        valueLevel = 2
        workers = 3
        totalEarned = 5_000
        load = 120
        loadValue = 90
        turboUntil = Date().addingTimeInterval(42)
        // Excavar un pozo con forma de embudo
        let mid = Double(gridCols - 1) / 2
        for r in 0..<gridRows {
            for c in 0..<gridCols {
                let depth = Double(r) / Double(gridRows)
                let half = Double(gridCols) * (0.48 - depth * 0.55)
                if abs(Double(c) - mid) < half || (r < 2 && c % 3 != 0) {
                    cellHP[r * gridCols + c] = 0
                }
            }
        }
        // Algunos bloques golpeados
        for i in stride(from: 0, to: cellHP.count, by: 7) where cellHP[i] > 1 {
            cellHP[i] = 1
        }
        if name == "terminada" {
            completedCurrent = true
            showObraComplete = true
        }
    }
}

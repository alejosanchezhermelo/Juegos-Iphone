import Foundation
import SwiftUI

/// Todo el progreso del jugador. Se guarda en el iPhone (UserDefaults).
final class GameState: ObservableObject {
    static let goal = 0.75  // porcentaje del volumen del lote a excavar para terminar la obra
    static let cellSize: Float = 0.25   // separación de los vértices del terreno (en bloques)
    static let maxCapacityLevel = 30
    static let maxValueLevel = 30

    @Published var money: Double = 0
    /// Cuántas herramientas de la escalera están desbloqueadas (siempre al menos la mano).
    @Published var unlocked = 1
    /// Herramienta elegida en la barra de abajo.
    @Published var selectedTool = 0
    /// Nivel de cada mejora de cada herramienta: toolLevels[herramienta][mejora].
    @Published var toolLevels: [[Int]] = Catalog.tools.map { $0.upgrades.map { _ in 0 } }
    @Published var capacityLevel = 0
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
    /// Cartuchos de dinamita en el depósito.
    @Published var charges = 0
    /// Cartuchos puestos en el lote esperando el ¡DETONAR! (lo maneja la escena; no se guarda).
    @Published var placedCharges = 0
    @Published var difficulty: Difficulty = .normal
    /// Partida de prueba: plata infinita y atajos. Se guarda aparte de la partida real.
    @Published private(set) var testMode = false
    /// Partida nueva: se pregunta la dificultad.
    @Published var askDifficulty = false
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

    // MARK: Herramientas

    var tool: Tool { Catalog.tools[min(max(selectedTool, 0), Catalog.tools.count - 1)] }
    var toolID: ToolID { tool.id }
    /// La mejor herramienta que tenés (define la carga del camión).
    var bestTool: Tool { Catalog.tools[min(max(unlocked, 1), Catalog.tools.count) - 1] }
    var nextTool: Tool? { unlocked < Catalog.tools.count ? Catalog.tools[unlocked] : nil }
    var obra: Obra { Catalog.obra(obraIndex) }

    func level(_ tool: Int, _ kind: UpgradeKind) -> Int {
        guard tool < toolLevels.count, let k = Catalog.tools[tool].upgrades.firstIndex(of: kind),
              k < toolLevels[tool].count else { return 0 }
        return toolLevels[tool][k]
    }

    private func lv(_ kind: UpgradeKind) -> Float { Float(level(selectedTool, kind)) }

    /// Valores de la herramienta elegida, con sus mejoras.
    var toolRadius: Float {
        tool.id == .dynamite ? tool.radius * (1 + 0.12 * lv(.blast)) : tool.radius * (1 + 0.12 * lv(.size))
    }
    var toolDepth: Float { tool.id == .dynamite ? tool.depth * (1 + 0.1 * lv(.blast)) : tool.depth }
    var toolForce: Float {
        tool.id == .dynamite ? tool.force * (1 + 0.2 * lv(.blast)) : tool.force * (1 + 0.3 * lv(.force))
    }
    var toolInterval: Double { tool.interval / (1 + 0.15 * Double(lv(.speed))) }
    var chargesPerBlast: Int { 2 + level(Catalog.index(of: .dynamite), .charges) }
    var hardnessMult: Float { difficulty.hardMult }

    // MARK: Valores derivados

    var capacity: Int { capacity(atLevel: capacityLevel) }
    var nextCapacity: Int { capacity(atLevel: capacityLevel + 1) }
    private func capacity(atLevel l: Int) -> Int {
        Int((Double(bestTool.capacity) * pow(1.3, Double(l))).rounded())
    }

    var upgradeValueMult: Double { pow(1.25, Double(valueLevel)) }
    var turboActive: Bool { turboUntil > Date() }
    var coffeeActive: Bool { coffeeUntil > Date() }
    var sellMultiplier: Double { upgradeValueMult * obra.valueMult * difficulty.payMult * (turboActive ? 2 : 1) }
    var workerInterval: TimeInterval { coffeeActive ? 0.5 : 1.5 }
    var isFull: Bool { load >= capacity }
    var capacityMaxed: Bool { capacityLevel >= Self.maxCapacityLevel }
    var valueMaxed: Bool { valueLevel >= Self.maxValueLevel }

    // MARK: Precios (suben con cada compra; la dificultad los multiplica)
    // Regla de balance: lo que se gana crece ×1,9 por obra (y los lotes son más grandes), mientras que
    // cada nivel de mejora sube ×1,55–1,8. Así las ganancias le sacan ventaja a los precios con el tiempo.

    var capacityCost: Double { price(60, 1.65, capacityLevel) }
    var valueCost: Double { price(150, 1.75, valueLevel) }
    var workerCost: Double { price(300, 1.8, workers) }
    var turboCost: Double { price(250, 1.9, obraIndex) }
    var coffeeCost: Double { price(400, 1.9, obraIndex) }
    var chargeCost: Double { price(15, 1.9, obraIndex) }
    var chargePackCost: Double { (chargeCost * 8).rounded() }

    func toolCost(_ t: Tool) -> Double { scaled(t.price) }

    func upgradeCost(_ tool: Int, _ kind: UpgradeKind) -> Double? {
        let l = level(tool, kind)
        guard l < kind.maxLevel else { return nil }
        let t = Catalog.tools[tool]
        let base = max(20, t.price * 0.18) * kind.priceMult
        return scaled(base * pow(1.55, Double(l)))
    }

    private func price(_ base: Double, _ growth: Double, _ level: Int) -> Double {
        scaled(base * pow(growth, Double(level)))
    }

    private func scaled(_ p: Double) -> Double { (p * difficulty.priceMult).rounded() }

    func canAfford(_ p: Double) -> Bool { testMode || money >= p }

    // MARK: Compras

    private func pay(_ p: Double) -> Bool {
        if testMode {
            Haptics.success()
            return true
        }
        guard money >= p else { Haptics.error(); return false }
        money -= p
        Haptics.success()
        return true
    }

    /// `expected`: la herramienta que mostraba el botón (un doble toque no compra la siguiente sin querer).
    func buyNextTool(expected: ToolID? = nil) {
        guard let t = nextTool, expected == nil || expected == t.id, pay(toolCost(t)) else { return }
        unlocked += 1
        selectedTool = unlocked - 1
        if t.id == .dynamite { charges += 5 }
        save()
    }

    func selectTool(_ i: Int) {
        guard i >= 0, i < unlocked, i != selectedTool else { return }
        selectedTool = i
        Haptics.tap()
    }

    func buyUpgrade(_ tool: Int, _ kind: UpgradeKind) {
        guard let k = Catalog.tools[tool].upgrades.firstIndex(of: kind),
              let cost = upgradeCost(tool, kind), pay(cost) else { return }
        toolLevels[tool][k] += 1
        save()
    }

    func buyCharges(_ n: Int) {
        guard pay(n >= 10 ? chargePackCost : chargeCost * Double(n)) else { return }
        charges += n
        save()
    }

    func buyCapacity() {
        guard !capacityMaxed, pay(capacityCost) else { return }
        capacityLevel += 1
        save()
    }

    func buyValue() {
        guard !valueMaxed, pay(valueCost) else { return }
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

    func setDifficulty(_ d: Difficulty) {
        guard d != difficulty else { return }
        difficulty = d
        Haptics.tap()
        save()
    }

    // MARK: Juego

    /// Suma tierra a la carretilla (volumen en bloques³ y su valor).
    func addVolume(_ v: Double, value: Double) {
        guard v > 0, v.isFinite, value.isFinite else { return }
        // Con la carretilla llena no entra más: sólo se cobra la parte que cabe.
        let room = Double(capacity - load) - loadFraction
        guard room > 0 else { return }
        let take = min(v, room)
        loadFraction += take
        loadValue += max(0, value) * (take / v)
        if loadFraction >= 1 {
            let whole = Int(loadFraction)
            loadFraction -= Double(whole)
            load = min(capacity, load + whole)
        }
        // Redondeo: si quedó a un pelo de llenarse, se da por llena (si no, nunca llegaría a "llena").
        if Double(load) + loadFraction >= Double(capacity) - 1e-6 {
            load = capacity
            loadFraction = 0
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
        guard load > 0 else { return 0 }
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
        let e = max(1, (raw * upgradeValueMult * obra.valueMult * difficulty.payMult * 0.6 * (turboActive ? 2 : 1)).rounded())
        money += e
        totalEarned += e
        return e
    }

    /// Cada obrero saca ~0,6 bloques³ cada 1,5 s, que valen ~1 en promedio.
    var workerIncomePerSecond: Double {
        Double(workers) * 0.6 / 1.5 * upgradeValueMult * obra.valueMult * difficulty.payMult * 0.6
    }

    func completeObra() {
        guard !completedCurrent else { return }
        completedCurrent = true
        showObraComplete = true
        Haptics.success()
        save()
    }

    func nextObra() {
        guard completedCurrent else { return }   // un doble toque no cobra el premio dos veces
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
        let raw = Date().timeIntervalSince(lastActive)
        let elapsed = min(raw, 2 * 3600)
        lastActive = Date()
        // Si el reloj se atrasó, los impulsos no se estiran: se corren lo mismo que el reloj.
        if raw < 0 {
            if turboUntil > Date() { turboUntil = turboUntil.addingTimeInterval(raw) }
            if coffeeUntil > Date() { coffeeUntil = coffeeUntil.addingTimeInterval(raw) }
        }
        guard elapsed > 60, workers > 0 else { return }
        let e = (workerIncomePerSecond * elapsed * difficulty.offlineMult).rounded()
        if e >= 1 { offlineEarnings += e }
    }

    func collectOffline() {
        money += offlineEarnings
        totalEarned += offlineEarnings
        offlineEarnings = 0
        save()
    }

    // MARK: Modo prueba (partida aparte, plata infinita y atajos)

    func setTestMode(_ on: Bool) {
        guard on != testMode else { return }
        save()                               // la partida que se deja queda guardada tal cual
        testMode = on
        if demoMode == nil { UserDefaults.standard.set(on, forKey: Self.testFlagKey) }
        truckAway = false
        placedCharges = 0
        offlineEarnings = 0
        if demoMode == nil, let d = Self.readSave(key: saveKey) {
            apply(d)
        } else {
            newGame()
            askDifficulty = demoMode == nil
        }
        // El tiempo que pasaste en la otra partida no cuenta como "offline"
        lastActive = Date()
        save()
    }

    func testUnlockAll() {
        unlocked = Catalog.tools.count
        charges += 20
        Haptics.success()
        save()
    }

    func testMaxUpgrades() {
        toolLevels = Catalog.tools.map { t in t.upgrades.map { $0.maxLevel } }
        capacityLevel = max(capacityLevel, 20)
        valueLevel = max(valueLevel, 20)
        Haptics.success()
        save()
    }

    func testAddCharges() {
        charges += 10
        Haptics.success()
        save()
    }

    func testNextObra() {
        if !completedCurrent { completedCurrent = true }
        nextObra()
    }

    func testFillLoad() {
        load = capacity
        loadFraction = 0
        loadValue = max(loadValue, Double(capacity) * 1.6)
        Haptics.success()
    }

    func testResetLot() {
        completedCurrent = false
        showObraComplete = false
        load = 0
        loadValue = 0
        loadFraction = 0
        progress = 0
        generateLot()
        Haptics.success()
        save()
    }

    // MARK: Guardado

    private struct SaveData: Codable {
        var money: Double
        var toolIndex: Int?            // partidas viejas: índice de la herramienta (escalera de 6)
        var capacityLevel: Int
        var speedLevel: Int?           // partidas viejas: velocidad global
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
        // Versión 2: escalera de 9 herramientas, mejoras por herramienta, dinamita y dificultad
        var version: Int?
        var unlocked: Int?
        var selectedTool: Int?
        var toolLevels: [[Int]]?
        var charges: Int?
        var difficulty: Int?
    }

    private static let realSaveKey = "obraEnMarcha.save.v1"
    private static let testSaveKey = "obraEnMarcha.save.prueba"
    private static let testFlagKey = "obraEnMarcha.modoPrueba"
    private var saveKey: String { testMode ? Self.testSaveKey : Self.realSaveKey }

    func save() {
        guard demoMode == nil else { return }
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
            money: money, toolIndex: selectedTool, capacityLevel: capacityLevel,
            speedLevel: 0, valueLevel: valueLevel, workers: workers,
            obraIndex: obraIndex, load: load, loadValue: loadValue,
            turboUntil: turboUntil, coffeeUntil: coffeeUntil,
            completedCurrent: completedCurrent, totalEarned: totalEarned,
            lastActive: lastActive, lotW: lotW, lotD: lotD, lotH: lotH, lotDepth: packed,
            found: Array(foundTreasures), loadFraction: loadFraction,
            version: 2, unlocked: unlocked, selectedTool: selectedTool, toolLevels: toolLevels,
            charges: charges, difficulty: difficulty.rawValue
        )
        if let data = try? JSONEncoder().encode(d) {
            UserDefaults.standard.set(data, forKey: saveKey)
        }
    }

    private static func readSave(key: String) -> SaveData? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(SaveData.self, from: data)
    }

    /// Partida desde cero (mano, lote 1, sin plata).
    private func newGame() {
        money = 0
        unlocked = 1
        selectedTool = 0
        toolLevels = Catalog.tools.map { $0.upgrades.map { _ in 0 } }
        capacityLevel = 0
        valueLevel = 0
        workers = 0
        obraIndex = 0
        load = 0
        loadValue = 0
        loadFraction = 0
        turboUntil = .distantPast
        coffeeUntil = .distantPast
        completedCurrent = false
        showObraComplete = false
        totalEarned = 0
        charges = 0
        difficulty = .normal
        progress = 0
        generateLot()
    }

    private func apply(_ d: SaveData) {
        money = d.money.isFinite ? max(0, d.money) : 0
        capacityLevel = max(0, d.capacityLevel)
        valueLevel = max(0, d.valueLevel)
        workers = max(0, d.workers)
        obraIndex = max(0, d.obraIndex)
        toolLevels = Catalog.tools.map { $0.upgrades.map { _ in 0 } }
        if (d.version ?? 1) >= 2 {
            unlocked = min(max(d.unlocked ?? 1, 1), Catalog.tools.count)
            selectedTool = min(max(d.selectedTool ?? 0, 0), unlocked - 1)
            if let saved = d.toolLevels {
                for (i, row) in saved.enumerated() where i < toolLevels.count {
                    for (k, l) in row.enumerated() where k < toolLevels[i].count {
                        toolLevels[i][k] = min(max(0, l), Catalog.tools[i].upgrades[k].maxLevel)
                    }
                }
            }
            charges = max(0, d.charges ?? 0)
            difficulty = Difficulty(rawValue: d.difficulty ?? 1) ?? .normal
        } else {
            // Partida de la versión anterior: las herramientas viejas pasan a la escalera nueva
            // (Pala, Pala ancha, Pico y pala, Minicargadora, Retro, Excavadora gigante).
            let old = min(max(d.toolIndex ?? 0, 0), 5)
            let mapped: [ToolID] = [.shovel, .shovel, .pickaxe, .skidsteer, .backhoe, .excavator]
            let idx = Catalog.index(of: mapped[old])
            unlocked = idx + 1
            selectedTool = idx
            if old == 1 {
                toolLevels[idx][0] = 2          // la pala ancha era más grande
                capacityLevel += 2
            }
            // La velocidad global de antes pasa a la herramienta que estabas usando
            if let k = Catalog.tools[idx].upgrades.firstIndex(of: .speed) {
                toolLevels[idx][k] = min(d.speedLevel ?? 0, UpgradeKind.speed.maxLevel)
            }
            if unlocked > Catalog.index(of: .dynamite) { charges = 10 }
            difficulty = .normal
        }
        capacityLevel = min(capacityLevel, Self.maxCapacityLevel)
        valueLevel = min(valueLevel, Self.maxValueLevel)
        load = max(0, d.load)
        loadValue = d.loadValue.isFinite ? max(0, d.loadValue) : 0
        turboUntil = d.turboUntil
        coffeeUntil = d.coffeeUntil
        completedCurrent = d.completedCurrent
        showObraComplete = d.completedCurrent
        totalEarned = d.totalEarned
        lastActive = d.lastActive
        loadFraction = min(max(d.loadFraction ?? 0, 0), 0.999)
        generateLot()
        if let w = d.lotW, let h = d.lotH, let dd = d.lotD, let data = d.lotDepth,
           w == lotW, h == lotH, dd == lotD, data.count == lotDepth.count * 2 {
            let bytes = [UInt8](data)
            for i in 0..<lotDepth.count {
                let mm = UInt16(bytes[i * 2]) | (UInt16(bytes[i * 2 + 1]) << 8)
                lotDepth[i] = min(Float(h), Float(mm) / 1000)
            }
            foundTreasures = Set(d.found ?? [])
            recomputeRemoved()
        }
        // La carga se cuenta en bloques 3D: si quedó algo raro, se recorta.
        load = min(load, capacity)
        progress = min(1, removedVolume / max(totalVolume, 1))
    }

    static func loadFromDisk() -> GameState {
        let g = GameState()
        if let demo = g.demoMode {
            g.generateLot()
            g.applyDemo(demo)
            return g
        }
        g.testMode = UserDefaults.standard.bool(forKey: testFlagKey)
        if let d = readSave(key: g.saveKey) {
            g.apply(d)
            g.computeOffline()
        } else {
            g.newGame()
            g.askDifficulty = true
        }
        return g
    }

    // MARK: Modo demo (solo para sacar capturas: se activa con el argumento -demo <estado>)

    var demoMode: String? { UserDefaults.standard.string(forKey: "demo") }

    func applyDemo(_ name: String) {
        obraIndex = 0
        generateLot()
        progress = 0
        switch name {
        case "inicio":
            return
        case "nueva":
            askDifficulty = true
            return
        case "offline":
            workers = 3
            unlocked = 2
            selectedTool = 1
            money = 2_340
            totalEarned = 5_000
            offlineEarnings = 1_850
            return
        default:
            break
        }
        money = 12_340
        unlocked = 5
        selectedTool = 4
        capacityLevel = 3
        valueLevel = 2
        workers = 4
        totalEarned = 25_000
        toolLevels[1] = [3, 2, 4]
        toolLevels[4] = [2, 1, 3]
        switch name {
        case "herramientas":
            unlocked = 7
            selectedTool = 3
            charges = 12
            workers = 2
        case "dinamita", "explosion":
            unlocked = 7
            selectedTool = Catalog.index(of: .dynamite)
            charges = 40
            toolLevels[selectedTool] = [3, 3]
            obraIndex = 3
            generateLot()
        case "retro":
            unlocked = 6
            selectedTool = 5
        case "rotopala":
            unlocked = 9
            selectedTool = 8
            obraIndex = 4
            generateLot()
            money = 48_200_000
        case "ajustes", "prueba":
            setTestMode(true)
            unlocked = 9
            selectedTool = 6
            charges = 30
            workers = 3
            difficulty = .facil
        default:
            break
        }
        load = Int(Double(capacity) * 0.7)
        loadValue = Double(load) * 2
        if name == "partida" || name == "tienda" { turboUntil = Date().addingTimeInterval(42) }
        // Pozo con fondo plano, una terraza y la pared de atrás cortada a pique (se ven las capas)
        let cs = GameState.cellSize
        let W = Float(lotW), D = Float(lotD), H = Float(lotH)
        let deep: Float = name == "rotopala" || name == "dinamita" || name == "explosion" ? 0.55 : 0.95
        func smooth(_ e0: Float, _ e1: Float, _ x: Float) -> Float {
            let t = min(1, max(0, (x - e0) / (e1 - e0)))
            return t * t * (3 - 2 * t)
        }
        for j in 0...lotNZ {
            for i in 0...lotNX {
                let x = Float(i) * cs, z = Float(j) * cs
                let dx = (x - W * 0.52) / (W * 0.4), dz = (z - D * 0.36) / (D * 0.4)
                let r = pow(pow(abs(dx), 3) + pow(abs(dz), 3), 1 / 3)
                var d = H * deep * (1 - smooth(0.5, 1.0, r))
                let terrace = H * 0.45 * deep * (1 - smooth(1.0, 1.25, r))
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

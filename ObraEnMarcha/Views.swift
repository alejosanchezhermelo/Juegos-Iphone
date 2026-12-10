import SpriteKit
import SwiftUI

@main
struct ObraEnMarchaApp: App {
    @StateObject private var game = GameState.loadFromDisk()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(game)
                .preferredColorScheme(.dark)
        }
    }
}

/// Mantiene viva una sola escena de SpriteKit.
final class SceneHolder: ObservableObject {
    private(set) var dig: DigScene?

    func scene(for game: GameState) -> DigScene {
        if let s = dig { return s }
        let s = DigScene(size: CGSize(width: 390, height: 844))
        s.scaleMode = .resizeFill
        s.game = game
        dig = s
        return s
    }
}

struct ContentView: View {
    @EnvironmentObject var game: GameState
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var holder = SceneHolder()
    @State private var showShop = false

    private let autosave = Timer.publish(every: 15, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            SpriteView(scene: holder.scene(for: game), options: [.ignoresSiblingOrder])
                .ignoresSafeArea()

            VStack(spacing: 0) {
                TopHUD()
                Spacer(minLength: 0)
                BottomHUD(onSell: { holder.dig?.sellLoad() },
                          onShop: { showShop = true })
            }
            .padding(.vertical, 6)

            if game.showObraComplete {
                ObraCompleteView()
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: game.showObraComplete)
        .statusBarHidden(true)
        .sheet(isPresented: $showShop) {
            ShopView().environmentObject(game)
        }
        .alert("¡Bienvenido de vuelta!",
               isPresented: Binding(get: { game.offlineEarnings > 0 }, set: { _ in })) {
            Button("Cobrar") { game.collectOffline() }
        } message: {
            Text("Mientras no estabas, tu cuadrilla ganó \(Fmt.money(game.offlineEarnings)).")
        }
        .onAppear {
            if game.demoMode == "tienda" { showShop = true }
        }
        .onReceive(autosave) { _ in if game.demoMode == nil { game.save() } }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                if game.demoMode == nil { game.computeOffline() }
            } else if game.demoMode == nil {
                game.save()
            }
        }
    }
}

// MARK: - Paneles

struct TopHUD: View {
    @EnvironmentObject var game: GameState

    var body: some View {
        let shown = min(game.progress / GameState.goal, 1)
        VStack(spacing: 8) {
            HStack(alignment: .center) {
                Text(Fmt.money(game.money))
                    .font(.system(size: 32, weight: .heavy, design: .rounded))
                    .foregroundStyle(.yellow)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(game.tool.emoji) \(game.tool.name)")
                        .font(.subheadline.bold())
                    if game.workers > 0 {
                        Text("👷 Cuadrilla: \(game.workers)")
                            .font(.caption)
                    }
                }
                .foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Obra \(game.obraIndex + 1): \(game.obra.name)")
                        .bold()
                        .lineLimit(1)
                    Spacer()
                    Text("\(Int(shown * 100))%")
                        .monospacedDigit()
                }
                .font(.subheadline)
                .foregroundStyle(.white)
                ProgressView(value: shown)
                    .tint(.orange)
            }
        }
        .padding(12)
        .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 18))
        .padding(.horizontal, 10)
    }
}

struct BottomHUD: View {
    @EnvironmentObject var game: GameState
    var onSell: () -> Void
    var onShop: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                HStack(spacing: 8) {
                    if game.turboUntil > ctx.date {
                        BoostBadge(text: "⚡️ Ganancia x2 · \(Int(game.turboUntil.timeIntervalSince(ctx.date)))s",
                                   color: .purple)
                    }
                    if game.coffeeUntil > ctx.date {
                        BoostBadge(text: "☕️ Cuadrilla x3 · \(Int(game.coffeeUntil.timeIntervalSince(ctx.date)))s",
                                   color: .brown)
                    }
                }
            }

            HStack {
                Text("🛒 Carretilla")
                Spacer()
                Text("\(game.load) / \(game.capacity)")
                    .monospacedDigit()
            }
            .font(.footnote.bold())
            .foregroundStyle(.white)

            ProgressView(value: Double(min(game.load, game.capacity)), total: Double(max(game.capacity, 1)))
                .tint(game.isFull ? .red : .yellow)

            HStack(spacing: 10) {
                Button(action: onSell) {
                    Label("Vender carga", systemImage: "truck.box.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(BigButtonStyle(color: .orange))
                .disabled(game.load == 0)

                Button(action: onShop) {
                    Label("Tienda", systemImage: "cart.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(BigButtonStyle(color: .blue))
            }
        }
        .padding(12)
        .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 18))
        .padding(.horizontal, 10)
    }
}

struct BoostBadge: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.caption.bold())
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(color, in: Capsule())
    }
}

struct BigButtonStyle: ButtonStyle {
    var color: Color
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .padding(.vertical, 14)
            .background(isEnabled ? color.opacity(configuration.isPressed ? 0.75 : 1) : Color.gray.opacity(0.5),
                        in: RoundedRectangle(cornerRadius: 14))
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

// MARK: - Obra terminada

struct ObraCompleteView: View {
    @EnvironmentObject var game: GameState

    var body: some View {
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea()
            VStack(spacing: 14) {
                Text("🏗️").font(.system(size: 72))
                Text("¡Obra terminada!")
                    .font(.largeTitle.bold())
                Text(game.obra.name)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                Text("Premio: \(Fmt.money(game.obra.reward))")
                    .font(.title2.bold())
                    .foregroundStyle(.orange)
                Text("Próxima obra: \(Catalog.obra(game.obraIndex + 1).name)\nTerreno más duro, pero paga más.")
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                Button {
                    game.nextObra()
                } label: {
                    Text("Cobrar y seguir")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(BigButtonStyle(color: .orange))
            }
            .padding(24)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 26))
            .padding(28)
        }
    }
}

// MARK: - Tienda

struct ShopView: View {
    @EnvironmentObject var game: GameState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        Text("Tu plata")
                        Spacer()
                        Text(Fmt.money(game.money))
                            .font(.title3.bold())
                            .foregroundStyle(.yellow)
                            .monospacedDigit()
                    }
                }

                Section("Herramienta") {
                    ShopRow(icon: game.tool.emoji,
                            title: "Actual: \(game.tool.name)",
                            detail: toolDetail(game.tool),
                            price: nil)
                    if let t = game.nextTool {
                        ShopRow(icon: t.emoji, title: t.name, detail: toolDetail(t), price: t.price) {
                            game.buyNextTool()
                        }
                    } else {
                        Text("¡Ya tenés la máquina más grande!")
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Mejoras") {
                    ShopRow(icon: "🛒",
                            title: "Capacidad · nivel \(game.capacityLevel)",
                            detail: "Carretilla: \(game.capacity) → \(game.nextCapacity)",
                            price: game.capacityCost) { game.buyCapacity() }
                    ShopRow(icon: "💨",
                            title: "Velocidad · nivel \(game.speedLevel)",
                            detail: game.speedMaxed ? "Al máximo" : "Cavás un 20% más rápido",
                            price: game.speedMaxed ? nil : game.speedCost) { game.buySpeed() }
                    ShopRow(icon: "💎",
                            title: "Valor · nivel \(game.valueLevel)",
                            detail: "Cada carga paga un 22% más",
                            price: game.valueCost) { game.buyValue() }
                }

                Section {
                    ShopRow(icon: "👷",
                            title: "Contratar obrero · tenés \(game.workers)",
                            detail: "Cava solo, y sigue ganando cuando no jugás",
                            price: game.workerCost) { game.hireWorker() }
                } header: {
                    Text("Cuadrilla")
                }

                Section {
                    ShopRow(icon: "⚡️",
                            title: "Turbo x2",
                            detail: "Duplica lo que ganás por 60 segundos",
                            price: game.turboCost) { game.buyTurbo() }
                    ShopRow(icon: "☕️",
                            title: "Mate para la cuadrilla",
                            detail: "La cuadrilla trabaja x3 por 60 segundos",
                            price: game.coffeeCost) { game.buyCoffee() }
                } header: {
                    Text("Impulsos")
                } footer: {
                    Text("Todo se paga con la plata que ganás en el juego.")
                }
            }
            .navigationTitle("Tienda")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") { dismiss() }
                }
            }
        }
    }

    private func toolDetail(_ t: Tool) -> String {
        "Alcance \(Int(t.radius)) · Fuerza \(t.power) · Carga \(t.capacity)"
    }
}

struct ShopRow: View {
    @EnvironmentObject var game: GameState
    let icon: String
    let title: String
    let detail: String
    let price: Double?
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 12) {
            Text(icon).font(.system(size: 30))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if let price = price, let action = action {
                Button(Fmt.money(price), action: action)
                    .buttonStyle(.borderedProminent)
                    .tint(game.money >= price ? .green : .gray)
                    .disabled(game.money < price)
                    .monospacedDigit()
            }
        }
        .padding(.vertical, 2)
    }
}

import SceneKit
import SwiftUI

@main
struct ObraEnMarchaApp: App {
    @StateObject private var game: GameState

    init() {
        GameFont.register()
        _game = StateObject(wrappedValue: GameState.loadFromDisk())
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(game)
                .preferredColorScheme(.dark)
        }
    }
}

/// Mantiene vivo un solo mundo 3D (escena de SceneKit + su vista).
final class SceneHolder: ObservableObject {
    private(set) var world: GameWorld?

    func world(for game: GameState) -> GameWorld {
        if let w = world { return w }
        let w = GameWorld(game: game)
        world = w
        return w
    }
}

/// La vista de SceneKit metida en SwiftUI (ocupa toda la pantalla, detrás del HUD).
struct GameSceneView: UIViewRepresentable {
    let world: GameWorld

    func makeUIView(context: Context) -> GameSCNView { world.view }
    func updateUIView(_ uiView: GameSCNView, context: Context) {}
}

// MARK: - Medidas de los paneles (para acomodar la escena entre ellos)

struct TopHUDFrameKey: PreferenceKey {
    static var defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let n = nextValue()
        if n != .zero { value = n }
    }
}

struct BottomHUDFrameKey: PreferenceKey {
    static var defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let n = nextValue()
        if n != .zero { value = n }
    }
}

struct CoinFrameKey: PreferenceKey {
    static var defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let n = nextValue()
        if n != .zero { value = n }
    }
}

extension View {
    func reportFrame<K: PreferenceKey>(_ key: K.Type) -> some View where K.Value == CGRect {
        background(GeometryReader { g in
            Color.clear.preference(key: key, value: g.frame(in: .global))
        })
    }
}

// MARK: - Pantalla principal

struct ContentView: View {
    @EnvironmentObject var game: GameState
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var holder = SceneHolder()
    @State private var showShop = false
    @State private var showSettings = false
    @State private var topFrame: CGRect = .zero
    @State private var bottomFrame: CGRect = .zero
    @State private var coinFrame: CGRect = .zero

    private let autosave = Timer.publish(every: 15, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            GameSceneView(world: holder.world(for: game))
                .ignoresSafeArea()

            VStack(spacing: 0) {
                TopHUD(onSettings: {
                    Haptics.tap()
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) { showSettings = true }
                })
                Spacer(minLength: 0)
                BottomHUD(onSell: {
                    Haptics.tap()
                    holder.world?.sellLoad()
                }, onShop: {
                    Haptics.tap()
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) { showShop = true }
                }, onDetonate: {
                    holder.world?.detonate()
                })
            }
            .padding(.top, 4)
            .padding(.bottom, 6)

            if showShop {
                ShopView(onClose: {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.9)) { showShop = false }
                })
                .transition(.move(edge: .bottom))
                .zIndex(5)
            }

            if showSettings {
                SettingsView(onClose: {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.9)) { showSettings = false }
                })
                .transition(.move(edge: .bottom))
                .zIndex(6)
            }

            if game.showObraComplete {
                ObraCompleteView()
                    .transition(.opacity)
                    .zIndex(10)
            } else if game.askDifficulty {
                DifficultyPromptView()
                    .transition(.opacity)
                    .zIndex(12)
            } else if game.offlineEarnings > 0 {
                OfflineView()
                    .transition(.opacity)
                    .zIndex(11)
            }
        }
        .animation(.easeOut(duration: 0.25), value: game.showObraComplete)
        .animation(.easeOut(duration: 0.25), value: game.askDifficulty)
        .animation(.easeOut(duration: 0.25), value: game.offlineEarnings > 0)
        .statusBarHidden(true)
        .onPreferenceChange(TopHUDFrameKey.self) { v in
            topFrame = v
            pushHUD()
        }
        .onPreferenceChange(BottomHUDFrameKey.self) { v in
            bottomFrame = v
            pushHUD()
        }
        .onPreferenceChange(CoinFrameKey.self) { v in
            coinFrame = v
            pushHUD()
        }
        .onAppear {
            if game.demoMode == "tienda" { showShop = true }
            if game.demoMode == "ajustes" { showSettings = true }
            pushHUD()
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

    private func pushHUD() {
        guard topFrame != .zero, bottomFrame != .zero else { return }
        let coin = coinFrame == .zero ? CGPoint(x: 50, y: topFrame.minY + 30)
                                      : CGPoint(x: coinFrame.midX, y: coinFrame.midY)
        holder.world?.setHUD(topEdge: topFrame.maxY, bottomEdge: bottomFrame.minY, coin: coin)
    }
}

// MARK: - Piezas de estilo

struct PanelBackground: View {
    var radius: CGFloat = 22

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(LinearGradient(colors: [Color(hex: 0x6E4628, alpha: 0.95), Color(hex: 0x3D2513, alpha: 0.95)],
                                 startPoint: .top, endPoint: .bottom))
            .overlay(
                RoundedRectangle(cornerRadius: radius - 3, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.13), lineWidth: 1.5)
                    .padding(3)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Color.gBrownDark, lineWidth: 3)
            )
            .shadow(color: Color.black.opacity(0.35), radius: 6, x: 0, y: 4)
    }
}

struct CardBackground: View {
    var radius: CGFloat = 18

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(LinearGradient(colors: [Color.gCream, Color.gCreamDark], startPoint: .top, endPoint: .bottom))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Color.gBrownDark, lineWidth: 3)
            )
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Color.gBrownDark)
                    .offset(y: 5)
            )
    }
}

/// Botón "3D": cara con brillo arriba y un canto más oscuro abajo; al tocarlo se hunde.
struct ChunkyButtonStyle: ButtonStyle {
    var face: Color
    var edge: Color
    var radius: CGFloat = 18
    var depth: CGFloat = 6
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed && isEnabled
        let f = isEnabled ? face : Color(hex: 0x9A8F84)
        let e = isEnabled ? edge : Color(hex: 0x5C5249)
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return configuration.label
            .foregroundColor(isEnabled ? .white : Color.white.opacity(0.75))
            .background(
                ZStack {
                    shape.fill(f)
                    shape
                        .fill(LinearGradient(colors: [Color.white.opacity(0.38), Color.white.opacity(0)],
                                             startPoint: .top, endPoint: .center))
                        .padding(3)
                    shape.strokeBorder(Color.black.opacity(0.3), lineWidth: 2)
                }
            )
            .offset(y: pressed ? depth : 0)
            .background(
                shape.fill(e)
                    .overlay(shape.strokeBorder(Color.black.opacity(0.3), lineWidth: 2))
                    .offset(y: depth)
            )
            .padding(.bottom, depth)
            .contentShape(Rectangle())
            .animation(.spring(response: 0.14, dampingFraction: 0.6), value: pressed)
    }
}

/// Texto con sombra dura (estilo juego).
struct GameText: View {
    let text: String
    var size: CGFloat
    var color: Color = .white
    var shadow: Color = .gInk

    var body: some View {
        Text(text)
            .font(.game(size))
            .foregroundColor(color)
            .shadow(color: shadow, radius: 0, x: 0, y: max(1, size / 13))
    }
}

/// Número de plata que "rueda" hasta el valor nuevo.
struct RollingMoney: ViewModifier, Animatable {
    var value: Double
    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    func body(content: Content) -> some View {
        Text(Fmt.money(value))
    }
}

struct HazardStripes: View {
    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.gYellow))
            var p = Path()
            let step: CGFloat = 16
            var x: CGFloat = -size.height
            while x < size.width + size.height {
                p.move(to: CGPoint(x: x, y: size.height))
                p.addLine(to: CGPoint(x: x + size.height, y: 0))
                p.addLine(to: CGPoint(x: x + size.height + step / 2, y: 0))
                p.addLine(to: CGPoint(x: x + step / 2, y: size.height))
                p.closeSubpath()
                x += step
            }
            ctx.fill(p, with: .color(Color(hex: 0x2A1A0E)))
        }
    }
}

/// Rayas diagonales que se desplazan (dentro de las barras de progreso).
struct MovingStripes: View {
    @State private var phase: CGFloat = 0
    private let step: CGFloat = 14

    var body: some View {
        GeometryReader { g in
            Canvas { ctx, size in
                var p = Path()
                var x: CGFloat = -size.height
                while x < size.width + size.height {
                    p.move(to: CGPoint(x: x, y: size.height))
                    p.addLine(to: CGPoint(x: x + size.height, y: 0))
                    p.addLine(to: CGPoint(x: x + size.height + step / 2, y: 0))
                    p.addLine(to: CGPoint(x: x + step / 2, y: size.height))
                    p.closeSubpath()
                    x += step
                }
                ctx.fill(p, with: .color(.white))
            }
            .frame(width: g.size.width + step * 2, height: g.size.height)
            .offset(x: phase - step * 2)
        }
        .clipped()
        .onAppear {
            withAnimation(.linear(duration: 0.8).repeatForever(autoreverses: false)) { phase = step }
        }
    }
}

struct GameBar: View {
    var value: Double
    var fill: Color
    var fillDark: Color
    var height: CGFloat = 18

    var body: some View {
        GeometryReader { g in
            let v = CGFloat(max(0, min(1, value)))
            let w = v > 0 ? max(height, g.size.width * v) : 0
            ZStack(alignment: .leading) {
                Capsule().fill(Color.black.opacity(0.5))
                Capsule()
                    .fill(LinearGradient(colors: [fill, fillDark], startPoint: .top, endPoint: .bottom))
                    .overlay(MovingStripes().opacity(0.2).clipShape(Capsule()))
                    .overlay(
                        Capsule()
                            .fill(Color.white.opacity(0.4))
                            .frame(height: height * 0.24)
                            .padding(.horizontal, height * 0.4)
                            .padding(.top, height * 0.16),
                        alignment: .top
                    )
                    .frame(width: w)
                Capsule().strokeBorder(Color.gBrownDark, lineWidth: 2.5)
            }
        }
        .frame(height: height)
        .animation(.easeOut(duration: 0.25), value: value)
    }
}

/// Late (escala) mientras `active` sea verdadero.
struct Pulse: ViewModifier {
    var active: Bool

    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !active)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            content.scaleEffect(active ? 1 + 0.035 * CGFloat(sin(t * 9)) : 1)
        }
    }
}

// MARK: - HUD superior (liviano: la escena se ve casi entera)

struct TopHUD: View {
    @EnvironmentObject var game: GameState
    var onSettings: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 7) {
                MoneyCounter()
                ToolChip()
                if game.testMode {
                    TestModeBadge()
                }
            }
            Spacer(minLength: 4)
            SettingsButton(action: onSettings)
                .padding(.top, 4)
            ObraRing()
        }
        .padding(.horizontal, 14)
        .reportFrame(TopHUDFrameKey.self)
    }
}

struct SettingsButton: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "gearshape.fill")
                .font(.system(size: 21, weight: .bold))
                .foregroundColor(.white)
                .shadow(color: Color.black.opacity(0.4), radius: 0, x: 0, y: 1.5)
                .frame(width: 42, height: 42)
                .background(
                    Circle().fill(Color.black.opacity(0.42))
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.18), lineWidth: 1.5))
                )
                .shadow(color: Color.black.opacity(0.25), radius: 4, x: 0, y: 2)
        }
        .buttonStyle(.plain)
    }
}

/// Cartel de "MODO PRUEBA" (rayas de obra) para no confundirlo con la partida real.
struct TestModeBadge: View {
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "testtube.2")
                .font(.system(size: 12, weight: .black))
                .foregroundColor(.gYellow)
            GameText(text: "MODO PRUEBA", size: 13, color: .white)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(Capsule().fill(Color(hex: 0x2A1A0E, alpha: 0.92)))
        .padding(3)
        .background(HazardStripes().clipShape(Capsule()))
        .overlay(Capsule().strokeBorder(Color(hex: 0x2A1A0E), lineWidth: 1.5))
        .shadow(color: Color.black.opacity(0.3), radius: 3, x: 0, y: 2)
    }
}

/// Fondo de las piezas del HUD que flotan sobre la escena.
struct GlassCapsule: View {
    var body: some View {
        Capsule()
            .fill(Color.black.opacity(0.4))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 1.5))
            .shadow(color: Color.black.opacity(0.25), radius: 4, x: 0, y: 2)
    }
}

struct ToolChip: View {
    @EnvironmentObject var game: GameState

    var body: some View {
        HStack(spacing: 5) {
            GameImage(name: game.tool.image, size: 26, fallback: "hammer.fill")
            GameText(text: game.tool.shortName.uppercased(), size: 13, color: .white)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
            if game.workers > 0 {
                Rectangle().fill(Color.white.opacity(0.25)).frame(width: 1.5, height: 16)
                GameImage(name: "icon_worker", size: 20, fallback: "person.fill")
                GameText(text: "x\(game.workers)", size: 13, color: .gYellow)
            }
        }
        .padding(.leading, 5)
        .padding(.trailing, 11)
        .padding(.vertical, 3)
        .background(GlassCapsule())
    }
}

struct ObraRing: View {
    @EnvironmentObject var game: GameState

    var body: some View {
        let shown = min(game.progress / GameState.goal, 1)
        VStack(spacing: 4) {
            ZStack {
                Circle().fill(Color.black.opacity(0.42))
                Circle().strokeBorder(Color.white.opacity(0.16), lineWidth: 1.5)
                Circle()
                    .stroke(Color.white.opacity(0.18), lineWidth: 7)
                    .padding(7)
                Circle()
                    .trim(from: 0, to: CGFloat(max(0.001, shown)))
                    .stroke(LinearGradient(colors: [Color(hex: 0xFFE36A), Color.gOrange],
                                           startPoint: .top, endPoint: .bottom),
                            style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(7)
                VStack(spacing: -3) {
                    GameText(text: "\(Int(shown * 100))%", size: 19, color: .white)
                    Text("OBRA \(game.obraIndex + 1)")
                        .font(.game(10))
                        .foregroundColor(.gYellow)
                }
            }
            .frame(width: 70, height: 70)
            .shadow(color: Color.black.opacity(0.25), radius: 4, x: 0, y: 2)
            .animation(.easeOut(duration: 0.3), value: shown)
            GameText(text: game.obra.name, size: 12, color: .white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: 120)
        }
    }
}

struct MoneyCounter: View {
    @EnvironmentObject var game: GameState
    @State private var bump = false
    @State private var spin = 0.0

    var body: some View {
        HStack(spacing: 0) {
            GameImage(name: "icon_coin", size: 42, fallback: "dollarsign.circle.fill")
                .rotation3DEffect(.degrees(spin), axis: (x: 0, y: 1, z: 0))
                .reportFrame(CoinFrameKey.self)
                .zIndex(1)
            Group {
                if game.testMode {
                    Text("∞")
                        .font(.system(size: 34, weight: .black, design: .rounded))
                } else {
                    Color.clear
                        .frame(width: 0, height: 0)
                        .modifier(RollingMoney(value: game.money))
                        .animation(.easeOut(duration: 0.7), value: game.money)
                        .font(.game(27))
                }
            }
                .foregroundColor(.gYellow)
                .shadow(color: .gInk, radius: 0, x: 0, y: 2)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.leading, 26)
                .padding(.trailing, 14)
                .frame(minWidth: 96, alignment: .leading)
                .frame(height: 36)
                .background(GlassCapsule())
                .padding(.leading, -22)
        }
        .scaleEffect(bump ? 1.14 : 1, anchor: .leading)
        .onChange(of: game.coinPulse) { _ in
            withAnimation(.spring(response: 0.16, dampingFraction: 0.45)) { bump = true }
            withAnimation(.easeOut(duration: 0.5)) { spin += 360 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.55)) { bump = false }
            }
        }
    }
}

// MARK: - Panel inferior

struct BottomHUD: View {
    @EnvironmentObject var game: GameState
    var onSell: () -> Void
    var onShop: () -> Void
    var onDetonate: () -> Void

    var body: some View {
        let away = game.truckAway
        VStack(spacing: 8) {
            ToolHotbar(onLocked: onShop)
            LoadBar()
            HStack(spacing: 10) {
                // Nunca se deshabilita: si no se puede vender, la escena avisa por qué (camión en viaje, vacía)
                Button(action: onSell) {
                    BigButtonLabel(icon: "icon_truck",
                                   title: away ? "EN VIAJE…" : "VENDER",
                                   subtitle: sellSubtitle,
                                   fallback: "truck.box.fill")
                }
                .buttonStyle(ChunkyButtonStyle(face: away || game.load == 0 ? Color(hex: 0xA39A90) : .gOrange,
                                               edge: away || game.load == 0 ? Color(hex: 0x6B6157) : .gOrangeDark))

                Button(action: onShop) {
                    BigButtonLabel(icon: "icon_shop", title: "TIENDA", subtitle: nil, fallback: "cart.fill")
                }
                .buttonStyle(ChunkyButtonStyle(face: .gBlue, edge: .gBlueDark))
            }
        }
        .padding(.horizontal, 14)
        .reportFrame(BottomHUDFrameKey.self)
        .overlay(AboveBottomRow(onDetonate: onDetonate).alignmentGuide(.top) { d in d.height + 8 }, alignment: .top)
    }

    private var sellSubtitle: String? {
        if game.truckAway { return "vuelve enseguida" }
        guard game.load > 0 else { return "carretilla vacía" }
        return "+" + Fmt.money(max(1, (game.loadValue * game.sellMultiplier).rounded()))
    }
}

/// Lo que flota encima del panel de abajo: impulsos activos y los controles de la dinamita.
struct AboveBottomRow: View {
    @EnvironmentObject var game: GameState
    var onDetonate: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            if game.toolID == .dynamite {
                DynamiteControls(onDetonate: onDetonate)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
            BoostRow()
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: game.toolID == .dynamite)
    }
}

struct DynamiteControls: View {
    @EnvironmentObject var game: GameState
    var onDetonate: () -> Void

    var body: some View {
        let placed = game.placedCharges
        let limit = min(game.chargesPerBlast, game.charges)
        HStack(spacing: 10) {
            HStack(spacing: 4) {
                GameImage(name: "tool_dinamita", size: 30, fallback: "flame.fill")
                VStack(alignment: .leading, spacing: -2) {
                    GameText(text: "\(placed) / \(limit)", size: 17, color: .white)
                    Text(game.charges == 0 ? "sin cartuchos" : "quedan \(game.charges)")
                        .font(.game(11))
                        .foregroundColor(game.charges == 0 ? Color(hex: 0xFF8A7A) : .gYellow)
                }
            }
            .padding(.leading, 5)
            .padding(.trailing, 11)
            .padding(.vertical, 4)
            .background(GlassCapsule())

            Button {
                onDetonate()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "burst.fill")
                        .font(.system(size: 19, weight: .black))
                    GameText(text: "¡DETONAR!", size: 21, color: .white, shadow: Color.black.opacity(0.35))
                }
                .padding(.horizontal, 16)
                .frame(height: 46)
            }
            .buttonStyle(ChunkyButtonStyle(face: .gRed, edge: .gRedDark, radius: 16, depth: 5))
            .disabled(placed == 0)
            .modifier(Pulse(active: placed > 0))
        }
    }
}

// MARK: - Barra de herramientas (las compradas se conservan; se cambia con un toque)

struct ToolHotbar: View {
    @EnvironmentObject var game: GameState
    var onLocked: () -> Void

    var body: some View {
        GeometryReader { g in
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(0..<game.unlocked, id: \.self) { i in
                            HotbarSlot(index: i, selected: i == game.selectedTool) {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) { game.selectTool(i) }
                            }
                            .id(i)
                        }
                        if let next = game.nextTool {
                            LockedSlot(tool: next, action: onLocked)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.top, 4)
                    .frame(minWidth: g.size.width, minHeight: g.size.height)
                }
                .onAppear { proxy.scrollTo(game.selectedTool, anchor: .center) }
                .onChange(of: game.selectedTool) { i in
                    withAnimation(.easeOut(duration: 0.25)) { proxy.scrollTo(i, anchor: .center) }
                }
            }
        }
        .frame(height: 70)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.black.opacity(0.42))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.16), lineWidth: 1.5))
                .shadow(color: Color.black.opacity(0.25), radius: 4, x: 0, y: 2)
        )
    }
}

struct HotbarSlot: View {
    @EnvironmentObject var game: GameState
    let index: Int
    let selected: Bool
    let action: () -> Void

    var body: some View {
        let tool = Catalog.tools[index]
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        Button(action: action) {
            ZStack(alignment: .topTrailing) {
                ZStack {
                    shape.fill(selected
                               ? LinearGradient(colors: [Color(hex: 0xFFF1B8), Color(hex: 0xFFC94A)],
                                                startPoint: .top, endPoint: .bottom)
                               : LinearGradient(colors: [Color.white.opacity(0.2), Color.white.opacity(0.08)],
                                                startPoint: .top, endPoint: .bottom))
                    GameImage(name: tool.image, size: 42, fallback: "hammer.fill")
                }
                .frame(width: 50, height: 50)
                .overlay(shape.strokeBorder(selected ? Color.gOrangeDark : Color.white.opacity(0.22),
                                            lineWidth: selected ? 3 : 1.5))
                if tool.id == .dynamite {
                    Text("\(game.charges)")
                        .font(.game(12))
                        .foregroundColor(.white)
                        .padding(.horizontal, 5)
                        .frame(minWidth: 20, minHeight: 18)
                        .background(Capsule().fill(game.charges > 0 ? Color.gRed : Color(hex: 0x6B6157)))
                        .overlay(Capsule().strokeBorder(Color.white, lineWidth: 1.5))
                        .offset(x: 5, y: -4)
                }
            }
            .scaleEffect(selected ? 1.08 : 1)
            .offset(y: selected ? -2 : 0)
            .shadow(color: selected ? Color.gYellow.opacity(0.6) : .clear, radius: 6)
        }
        .buttonStyle(.plain)
    }
}

/// La próxima herramienta, bloqueada: un toque abre la tienda.
struct LockedSlot: View {
    @EnvironmentObject var game: GameState
    let tool: Tool
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        Button(action: action) {
            ZStack {
                shape.fill(Color.black.opacity(0.35))
                GameImage(name: tool.image, size: 38, fallback: "hammer.fill")
                    .colorMultiply(Color(white: 0.15))
                    .opacity(0.75)
                Image(systemName: "lock.fill")
                    .font(.system(size: 15, weight: .black))
                    .foregroundColor(.gYellow)
                    .shadow(color: .black, radius: 0, x: 0, y: 1.5)
                    .offset(y: -6)
                Text(Fmt.money(game.toolCost(tool)))
                    .font(.game(10))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, 3)
                    .offset(y: 15)
            }
            .frame(width: 50, height: 50)
            .overlay(shape.strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                .foregroundColor(Color.white.opacity(0.35)))
        }
        .buttonStyle(.plain)
    }
}

struct BigButtonLabel: View {
    let icon: String
    let title: String
    var subtitle: String?
    var fallback: String

    var body: some View {
        HStack(spacing: 7) {
            GameImage(name: icon, size: 36, fallback: fallback)
            VStack(alignment: .leading, spacing: -2) {
                GameText(text: title, size: 20, color: .white, shadow: Color.black.opacity(0.35))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if let s = subtitle {
                    GameText(text: s, size: 13, color: Color.white.opacity(0.92), shadow: Color.black.opacity(0.3))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity)
        .frame(height: 50)
    }
}

struct LoadBar: View {
    @EnvironmentObject var game: GameState

    var body: some View {
        let full = game.isFull
        let fill = Double(min(game.load, game.capacity)) / Double(max(game.capacity, 1))
        HStack(spacing: 0) {
            GameImage(name: "icon_carretilla", size: 38, fallback: "cart.fill")
                .zIndex(1)
            ZStack {
                GameBar(value: fill,
                        fill: full ? Color(hex: 0xFF6A5A) : Color(hex: 0xFFD54A),
                        fillDark: full ? Color.gRedDark : Color.gYellowDark,
                        height: 22)
                GameText(text: full ? "¡LLENA!  \(game.load) / \(game.capacity)" : "\(game.load) / \(game.capacity)",
                         size: 14, color: .white)
            }
            .padding(.leading, -12)
        }
        .padding(.horizontal, 30)
        .modifier(Pulse(active: full))
    }
}

struct BoostRow: View {
    @EnvironmentObject var game: GameState

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            HStack(spacing: 8) {
                if game.turboUntil > ctx.date {
                    BoostBadge(icon: "icon_turbo", text: "GANANCIA x2",
                               seconds: Int(game.turboUntil.timeIntervalSince(ctx.date)),
                               face: .gPurple, edge: .gPurpleDark, fallback: "bolt.fill")
                }
                if game.coffeeUntil > ctx.date {
                    BoostBadge(icon: "icon_mate", text: "CUADRILLA x3",
                               seconds: Int(game.coffeeUntil.timeIntervalSince(ctx.date)),
                               face: .gGreen, edge: .gGreenDark, fallback: "cup.and.saucer.fill")
                }
            }
        }
    }
}

struct BoostBadge: View {
    let icon: String
    let text: String
    let seconds: Int
    let face: Color
    let edge: Color
    var fallback: String

    var body: some View {
        HStack(spacing: 5) {
            GameImage(name: icon, size: 28, fallback: fallback)
            GameText(text: text, size: 14, color: .white, shadow: Color.black.opacity(0.4))
            Text("\(seconds)s")
                .font(.game(13))
                .foregroundColor(.white)
                .monospacedDigit()
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Capsule().fill(Color.black.opacity(0.3)))
        }
        .padding(.leading, 4)
        .padding(.trailing, 8)
        .padding(.vertical, 3)
        .background(
            Capsule().fill(face)
                .overlay(Capsule().strokeBorder(edge, lineWidth: 2.5))
        )
        .shadow(color: Color.black.opacity(0.3), radius: 3, x: 0, y: 2)
    }
}

// MARK: - Hoja con estilo de juego (tienda y ajustes)

struct GameSheet<Content: View>: View {
    let title: String
    let icon: String
    var symbol: String = "cart.fill"
    var showMoney = true
    var onClose: () -> Void
    @ViewBuilder var content: () -> Content
    @EnvironmentObject var game: GameState

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.5)
                .ignoresSafeArea()
                .onTapGesture(perform: onClose)

            VStack(spacing: 0) {
                header
                HazardStripes()
                    .frame(height: 10)
                    .overlay(Rectangle().stroke(Color.gBrownDark, lineWidth: 2))
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 12) {
                        content()
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 14)
                    .padding(.bottom, 40)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(LinearGradient(colors: [Color(hex: 0x704829), Color(hex: 0x3A2312)],
                                         startPoint: .top, endPoint: .bottom))
                    .overlay(
                        RoundedRectangle(cornerRadius: 30, style: .continuous)
                            .strokeBorder(Color.gBrownDark, lineWidth: 4)
                    )
                    .padding(.bottom, -60)
                    .ignoresSafeArea(edges: .bottom)
            )
            .padding(.top, 36)
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            GameImage(name: icon, size: 44, fallback: symbol)
            GameText(text: title, size: 32, color: .gYellow)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 4)
            if showMoney {
                HStack(spacing: 4) {
                    GameImage(name: "icon_coin", size: 26, fallback: "dollarsign.circle.fill")
                    if game.testMode {
                        Text("∞")
                            .font(.system(size: 22, weight: .black, design: .rounded))
                            .foregroundColor(.gYellow)
                    } else {
                        GameText(text: Fmt.money(game.money), size: 18, color: .gYellow)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                }
                .padding(.leading, 5)
                .padding(.trailing, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.black.opacity(0.35)))
            }
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .black))
                    .frame(width: 40, height: 36)
            }
            .buttonStyle(ChunkyButtonStyle(face: .gRed, edge: .gRedDark, radius: 12, depth: 4))
            .frame(width: 40)
        }
        .padding(.horizontal, 14)
        .padding(.top, 14)
        .padding(.bottom, 10)
    }
}

// MARK: - Tienda

struct ShopView: View {
    @EnvironmentObject var game: GameState
    var onClose: () -> Void
    @State private var tab: Int?

    var body: some View {
        GameSheet(title: "TIENDA", icon: "icon_shop", onClose: onClose) {
            newToolSection
            upgradeToolSection
            if game.unlocked > Catalog.index(of: .dynamite) {
                explosivesSection
            }
            upgradeSection
            crewSection
            boostSection
            Text(game.testMode ? "Modo prueba: comprar no gasta plata." : "Todo se paga con la plata que ganás en el juego.")
                .font(.gameBody(12))
                .foregroundColor(Color.gCream.opacity(0.6))
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
        }
    }

    private var current: Int { min(tab ?? game.selectedTool, game.unlocked - 1) }

    private var newToolSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "NUEVA HERRAMIENTA")
            if let t = game.nextTool {
                NewToolCard(tool: t, compare: game.bestTool)
            } else {
                Text("¡Ya tenés todas las herramientas, hasta la rotopala!")
                    .font(.game(16))
                    .foregroundColor(.gCream)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(10)
            }
        }
    }

    private var upgradeToolSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "MEJORAR HERRAMIENTAS")
            ToolTabs(selected: current) { i in
                Haptics.tap()
                tab = i
            }
            ToolUpgradePanel(index: current)
        }
    }

    private var explosivesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "EXPLOSIVOS")
            UpgradeCard(symbol: "flame.fill", tint: .gRed,
                        title: "1 cartucho",
                        detail: "Tenés \(game.charges) en el depósito",
                        level: nil, maxLevel: nil,
                        price: game.chargeCost, action: { game.buyCharges(1) })
            UpgradeCard(symbol: "shippingbox.fill", tint: .gRed,
                        title: "Caja de 10 cartuchos",
                        detail: "Sale como 8: te ahorrás dos",
                        level: nil, maxLevel: nil,
                        price: game.chargePackCost, action: { game.buyCharges(10) })
        }
    }

    private var upgradeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "MEJORAS")
            ShopCard(icon: "icon_carretilla", fallback: "cart.fill",
                     title: "Carretilla más grande",
                     detail: game.capacityMaxed ? "Carga \(game.capacity)" : "Carga \(game.capacity) › \(game.nextCapacity)",
                     level: game.capacityLevel, maxLevel: nil,
                     price: game.capacityMaxed ? nil : game.capacityCost, action: { game.buyCapacity() })
            ShopCard(icon: "icon_value", fallback: "diamond.fill",
                     title: "Mejor precio",
                     detail: "Cada carga paga un 25% más",
                     level: game.valueLevel, maxLevel: nil,
                     price: game.valueMaxed ? nil : game.valueCost, action: { game.buyValue() })
        }
    }

    private var crewSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "CUADRILLA")
            ShopCard(icon: "icon_worker", fallback: "person.fill",
                     title: "Contratar obrero",
                     detail: "Cava solo y gana aunque no juegues · tenés \(game.workers)",
                     level: nil, maxLevel: nil,
                     price: game.workerCost, action: { game.hireWorker() })
        }
    }

    private var boostSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "IMPULSOS")
            ShopCard(icon: "icon_turbo", fallback: "bolt.fill",
                     title: "Turbo x2",
                     detail: "Duplica lo que ganás por 60 segundos",
                     level: nil, maxLevel: nil,
                     price: game.turboCost, action: { game.buyTurbo() })
            ShopCard(icon: "icon_mate", fallback: "cup.and.saucer.fill",
                     title: "Mate para la cuadrilla",
                     detail: "La cuadrilla trabaja x3 por 60 segundos",
                     level: nil, maxLevel: nil,
                     price: game.coffeeCost, action: { game.buyCoffee() })
        }
    }
}

/// Fila de íconos para elegir qué herramienta mejorar.
struct ToolTabs: View {
    @EnvironmentObject var game: GameState
    let selected: Int
    let onSelect: (Int) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(0..<game.unlocked, id: \.self) { i in
                    let on = i == selected
                    Button {
                        onSelect(i)
                    } label: {
                        GameImage(name: Catalog.tools[i].image, size: 40, fallback: "hammer.fill")
                            .frame(width: 52, height: 52)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(on ? Color.gCream : Color.black.opacity(0.25))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(on ? Color.gOrange : Color.white.opacity(0.15), lineWidth: on ? 3 : 1.5)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 3)
            .padding(.horizontal, 2)
        }
    }
}

struct ToolUpgradePanel: View {
    @EnvironmentObject var game: GameState
    let index: Int

    var body: some View {
        let t = Catalog.tools[index]
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 11) {
                IconTile(icon: t.image, fallback: "hammer.fill", size: 62, tint: Color(hex: 0xFFE08A))
                VStack(alignment: .leading, spacing: 3) {
                    Text(t.name)
                        .font(.game(19))
                        .foregroundColor(.gInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(t.blurb)
                        .font(.gameBody(12))
                        .foregroundColor(Color.gInk.opacity(0.68))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 2)
                if index == game.selectedTool {
                    Text("EN USO")
                        .font(.game(12))
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.gGreen))
                } else {
                    Button {
                        game.selectTool(index)
                    } label: {
                        GameText(text: "USAR", size: 15, color: .white, shadow: Color.black.opacity(0.3))
                            .padding(.horizontal, 10)
                            .frame(height: 34)
                    }
                    .buttonStyle(ChunkyButtonStyle(face: .gBlue, edge: .gBlueDark, radius: 10, depth: 4))
                    .fixedSize()
                }
            }
            .padding(11)
            .background(CardBackground())
            .padding(.bottom, 5)

            ForEach(t.upgrades, id: \.rawValue) { kind in
                let l = game.level(index, kind)
                UpgradeCard(symbol: kind.symbol, tint: .gOrange,
                            title: kind.title,
                            detail: UpgradeText.detail(t, kind, l),
                            level: l, maxLevel: kind.maxLevel,
                            price: game.upgradeCost(index, kind),
                            action: { game.buyUpgrade(index, kind) })
            }
        }
    }
}

enum UpgradeText {
    private static func n(_ v: Float) -> String {
        String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",")
    }

    static func detail(_ t: Tool, _ kind: UpgradeKind, _ l: Int) -> String {
        let a = Float(l), b = Float(min(l + 1, kind.maxLevel))
        let maxed = l >= kind.maxLevel
        func pair(_ f: (Float) -> Float, _ label: String) -> String {
            maxed ? "\(label) \(n(f(a)))" : "\(label) \(n(f(a))) › \(n(f(b)))"
        }
        switch kind {
        case .size:
            return pair({ t.radius * (1 + 0.12 * $0) }, t.id == .skidsteer ? "Ancho" : "Alcance")
        case .force:
            return pair({ t.force * (1 + 0.3 * $0) }, "Fuerza")
        case .speed:
            if t.id == .backhoe || t.id == .excavator {
                return pair({ Float(t.interval) / (1 + 0.15 * $0) }, "Espera (s)")
            }
            return pair({ (1 + 0.15 * $0) * 100 }, "Ritmo %")
        case .blast:
            return pair({ t.radius * (1 + 0.12 * $0) }, "Cráter")
        case .charges:
            return maxed ? "\(2 + l) cartuchos juntos" : "\(2 + l) › \(3 + l) cartuchos juntos"
        }
    }
}

struct SymbolTile: View {
    let symbol: String
    var tint: Color = .gOrange
    var size: CGFloat = 62

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(RadialGradient(colors: [Color.white, Color(hex: 0xFFE7A6)], center: .topLeading,
                                     startRadius: 2, endRadius: size))
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.gBrown.opacity(0.5), lineWidth: 2)
            Image(systemName: symbol)
                .font(.system(size: size * 0.42, weight: .black))
                .foregroundColor(tint)
                .shadow(color: Color.gBrownDark.opacity(0.45), radius: 0, x: 0, y: 2)
        }
        .frame(width: size, height: size)
    }
}

struct UpgradeCard: View {
    let symbol: String
    var tint: Color
    let title: String
    let detail: String
    var level: Int?
    var maxLevel: Int?
    let price: Double?
    let action: () -> Void

    var body: some View {
        HStack(spacing: 11) {
            SymbolTile(symbol: symbol, tint: tint)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.game(18))
                    .foregroundColor(.gInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(detail)
                    .font(.gameBody(12.5))
                    .foregroundColor(Color.gInk.opacity(0.68))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                if let level = level {
                    LevelPips(level: level, maxLevel: maxLevel)
                }
            }
            Spacer(minLength: 2)
            if let p = price {
                PriceButton(price: p, action: action)
            } else {
                GameText(text: "MÁX", size: 18, color: .gGreen)
                    .frame(minWidth: 92)
            }
        }
        .padding(11)
        .background(CardBackground())
        .padding(.bottom, 5)
    }
}

struct SectionTitle: View {
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 2)
                .fill(Color.gYellow)
                .frame(width: 5, height: 18)
            GameText(text: text, size: 19, color: .gYellow)
            Rectangle()
                .fill(Color.gYellow.opacity(0.25))
                .frame(height: 2)
        }
        .padding(.top, 4)
    }
}

struct IconTile: View {
    let icon: String
    var fallback: String
    var size: CGFloat = 62
    var tint: Color = Color(hex: 0xFFE7A6)

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(RadialGradient(colors: [Color.white, tint], center: .topLeading,
                                     startRadius: 2, endRadius: size))
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.gBrown.opacity(0.5), lineWidth: 2)
            GameImage(name: icon, size: size * 0.82, fallback: fallback)
        }
        .frame(width: size, height: size)
    }
}

struct PriceButton: View {
    @EnvironmentObject var game: GameState
    let price: Double
    let action: () -> Void

    var body: some View {
        let ok = game.canAfford(price)
        Button(action: action) {
            HStack(spacing: 4) {
                GameImage(name: "icon_coin", size: 22, fallback: "dollarsign.circle.fill")
                GameText(text: Fmt.money(price), size: 17, color: .white, shadow: Color.black.opacity(0.35))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .padding(.horizontal, 9)
            .frame(minWidth: 92)
            .frame(height: 40)
        }
        .buttonStyle(ChunkyButtonStyle(face: .gGreen, edge: .gGreenDark, radius: 12, depth: 4))
        .disabled(!ok)
        .fixedSize()
    }
}

struct LevelPips: View {
    let level: Int
    var maxLevel: Int?

    var body: some View {
        let count = maxLevel.map { min($0, 15) } ?? 5
        let filled = maxLevel != nil ? min(level, count) : (level == 0 ? 0 : ((level - 1) % 5) + 1)
        let w: CGFloat = maxLevel != nil ? 5 : 11
        HStack(spacing: 3) {
            Text("NV \(level)")
                .font(.game(12))
                .foregroundColor(.gOrangeDark)
                .padding(.trailing, 2)
            ForEach(0..<count, id: \.self) { i in
                RoundedRectangle(cornerRadius: 2)
                    .fill(i < filled ? Color.gOrange : Color.black.opacity(0.14))
                    .frame(width: w, height: 8)
            }
        }
    }
}

struct ShopCard: View {
    let icon: String
    var fallback: String
    let title: String
    let detail: String
    var level: Int?
    var maxLevel: Int?
    let price: Double?
    let action: () -> Void

    var body: some View {
        HStack(spacing: 11) {
            IconTile(icon: icon, fallback: fallback)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.game(18))
                    .foregroundColor(.gInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(detail)
                    .font(.gameBody(12.5))
                    .foregroundColor(Color.gInk.opacity(0.68))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                if let level = level {
                    LevelPips(level: level, maxLevel: maxLevel)
                }
            }
            Spacer(minLength: 2)
            if let p = price {
                PriceButton(price: p, action: action)
            } else {
                GameText(text: "MÁX", size: 18, color: .gGreen)
                    .frame(minWidth: 92)
            }
        }
        .padding(11)
        .background(CardBackground())
        .padding(.bottom, 5)
    }
}

struct NewToolCard: View {
    @EnvironmentObject var game: GameState
    let tool: Tool
    let compare: Tool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(RadialGradient(colors: [Color.white, Color(hex: 0xBFE6FF)],
                                             center: .topLeading, startRadius: 2, endRadius: 100))
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.gBrown.opacity(0.5), lineWidth: 2)
                    GameImage(name: tool.image, size: 74, fallback: "hammer.fill")
                }
                .frame(width: 86, height: 86)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text(tool.name)
                            .font(.game(19))
                            .foregroundColor(.gInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text("NUEVA")
                            .font(.game(11))
                            .foregroundColor(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Color.gOrange))
                    }
                    HStack(spacing: 5) {
                        StatChip(symbol: "scope", value: Int(tool.radius * 10), old: Int(compare.radius * 10))
                        StatChip(symbol: "bolt.fill", value: Int(tool.force * 10), old: Int(compare.force * 10))
                        StatChip(symbol: "shippingbox.fill", value: tool.capacity, old: compare.capacity)
                    }
                    PriceButton(price: game.toolCost(tool), action: { game.buyNextTool(expected: tool.id) })
                }
                Spacer(minLength: 0)
            }
            Text(tool.blurb + (tool.id == .dynamite ? " Trae 5 cartuchos de regalo." : ""))
                .font(.gameBody(12.5))
                .foregroundColor(Color.gInk.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(11)
        .background(CardBackground())
        .padding(.bottom, 5)
    }
}

struct StatChip: View {
    let symbol: String
    let value: Int
    var old: Int?

    var body: some View {
        let better = old.map { value > $0 } ?? false
        HStack(spacing: 3) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .bold))
            Text("\(value)")
                .font(.game(13))
            if better {
                Image(systemName: "arrowtriangle.up.fill")
                    .font(.system(size: 8, weight: .bold))
            }
        }
        .foregroundColor(better ? Color.gGreenDark : Color.gBrown)
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(Capsule().fill(better ? Color.gGreen.opacity(0.2) : Color.black.opacity(0.08)))
    }
}

// MARK: - Obra terminada

struct ConfettiView: View {
    private struct Piece {
        let x: Double, speed: Double, offset: Double, sway: Double, phase: Double, spin: Double, flip: Double
        let w: Double, h: Double
        let color: Color
    }

    @State private var start = Date()
    private let pieces: [Piece]

    init() {
        var rng = SeededRNG(seed: 2024)
        let colors: [Color] = [.gYellow, .gOrange, .gGreen, .gBlue, .gRed, .gPurple, .white]
        var list: [Piece] = []
        for i in 0..<90 {
            list.append(Piece(
                x: Double.random(in: 0...1, using: &rng),
                speed: Double.random(in: 0.16...0.3, using: &rng),
                offset: Double.random(in: 0...1, using: &rng),
                sway: Double.random(in: 1...3, using: &rng),
                phase: Double.random(in: 0...6.28, using: &rng),
                spin: Double.random(in: 1...5, using: &rng),
                flip: Double.random(in: 2...7, using: &rng),
                w: Double.random(in: 6...11, using: &rng),
                h: Double.random(in: 4...6, using: &rng),
                color: colors[i % colors.count]
            ))
        }
        pieces = list
    }

    var body: some View {
        TimelineView(.animation) { tl in
            Canvas { ctx, size in
                let t = tl.date.timeIntervalSince(start)
                for p in pieces {
                    let life = (t * p.speed + p.offset).truncatingRemainder(dividingBy: 1)
                    let y = -20 + life * Double(size.height + 40)
                    let x = p.x * Double(size.width) + sin(t * p.sway + p.phase) * 18
                    var c = ctx
                    c.translateBy(x: x, y: y)
                    c.rotate(by: .radians(t * p.spin + p.phase))
                    c.scaleBy(x: max(0.08, abs(cos(t * p.flip + p.phase))), y: 1)
                    c.fill(Path(CGRect(x: -p.w / 2, y: -p.h / 2, width: p.w, height: p.h)), with: .color(p.color))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

struct SunRays: View {
    @State private var angle = 0.0

    var body: some View {
        Canvas { ctx, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let r = max(size.width, size.height)
            for k in 0..<16 {
                let a0 = Double(k) * .pi / 8
                var p = Path()
                p.move(to: c)
                p.addLine(to: CGPoint(x: c.x + cos(a0) * r, y: c.y + sin(a0) * r))
                p.addLine(to: CGPoint(x: c.x + cos(a0 + .pi / 16) * r, y: c.y + sin(a0 + .pi / 16) * r))
                p.closeSubpath()
                ctx.fill(p, with: .color(Color.gYellow.opacity(0.13)))
            }
        }
        .rotationEffect(.degrees(angle))
        .onAppear {
            withAnimation(.linear(duration: 30).repeatForever(autoreverses: false)) { angle = 360 }
        }
        .allowsHitTesting(false)
    }
}

struct RewardBox: View {
    let label: String
    let amount: Double

    var body: some View {
        VStack(spacing: 2) {
            GameText(text: label, size: 14, color: .gCream)
            HStack(spacing: 6) {
                GameImage(name: "icon_coin", size: 36, fallback: "dollarsign.circle.fill")
                GameText(text: Fmt.money(amount), size: 34, color: .gYellow)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0x6E4628), Color(hex: 0x4A2C16)],
                                     startPoint: .top, endPoint: .bottom))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.gBrownDark, lineWidth: 3))
        )
    }
}

struct Ribbon: View {
    let text: String

    var body: some View {
        GameText(text: text, size: 27, color: .white, shadow: Color.gOrangeDark)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 20)
            .padding(.vertical, 7)
            .background(
                Capsule()
                    .fill(LinearGradient(colors: [Color(hex: 0xFF9A3C), Color.gOrange],
                                         startPoint: .top, endPoint: .bottom))
                    .overlay(Capsule().strokeBorder(Color.gOrangeDark, lineWidth: 3))
            )
    }
}

struct ObraCompleteView: View {
    @EnvironmentObject var game: GameState
    @State private var appeared = false
    @State private var stars = 0

    var body: some View {
        ZStack {
            Color.black.opacity(0.62)
                .overlay(SunRays().frame(width: 900, height: 900))
                .clipped()
                .ignoresSafeArea()
            ConfettiView().ignoresSafeArea()

            VStack(spacing: 12) {
                Ribbon(text: "¡OBRA TERMINADA!")
                GameText(text: game.obra.name, size: 21, color: .gInk, shadow: Color.white.opacity(0.6))
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(0..<3, id: \.self) { i in
                        GameImage(name: "icon_star", size: i == 1 ? 70 : 54, fallback: "star.fill")
                            .scaleEffect(stars > i ? 1 : 0.01)
                            .rotationEffect(.degrees(stars > i ? 0 : -120))
                            .opacity(stars > i ? 1 : 0)
                            .offset(y: i == 1 ? -10 : 0)
                    }
                }
                .frame(height: 76)
                RewardBox(label: "PREMIO", amount: game.obra.reward)
                Text("Próxima obra: \(Catalog.obra(game.obraIndex + 1).name)\nTerreno más duro, pero paga más.")
                    .font(.gameBody(13))
                    .foregroundColor(Color.gInk.opacity(0.7))
                    .multilineTextAlignment(.center)
                Button {
                    Haptics.success()
                    game.nextObra()
                } label: {
                    GameText(text: "COBRAR Y SEGUIR", size: 24, color: .white, shadow: Color.black.opacity(0.35))
                        .frame(maxWidth: .infinity)
                        .frame(height: 60)
                }
                .buttonStyle(ChunkyButtonStyle(face: .gGreen, edge: .gGreenDark))
            }
            .padding(.horizontal, 20)
            .padding(.top, 70)
            .padding(.bottom, 18)
            .background(CardBackground(radius: 28))
            .overlay(GameImage(name: "icon_crane", size: 116, fallback: "building.2.fill").offset(y: -62),
                     alignment: .top)
            .padding(.horizontal, 26)
            .scaleEffect(appeared ? 1 : 0.5)
            .opacity(appeared ? 1 : 0)
        }
        .onAppear {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.62)) { appeared = true }
            for i in 1...3 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35 + 0.3 * Double(i)) {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.45)) { stars = i }
                    Haptics.hit(0.6)
                }
            }
        }
    }
}

// MARK: - Ganancias mientras no jugabas

struct OfflineView: View {
    @EnvironmentObject var game: GameState
    @State private var appeared = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.62)
                .overlay(SunRays().frame(width: 900, height: 900))
                .clipped()
                .ignoresSafeArea()

            VStack(spacing: 12) {
                Ribbon(text: "¡VOLVISTE!")
                Text("Tu cuadrilla siguió cavando mientras no estabas.")
                    .font(.gameBody(15))
                    .foregroundColor(Color.gInk.opacity(0.75))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                RewardBox(label: "GANASTE", amount: game.offlineEarnings)
                Button {
                    Haptics.success()
                    game.collectOffline()
                } label: {
                    GameText(text: "COBRAR", size: 24, color: .white, shadow: Color.black.opacity(0.35))
                        .frame(maxWidth: .infinity)
                        .frame(height: 60)
                }
                .buttonStyle(ChunkyButtonStyle(face: .gGreen, edge: .gGreenDark))
            }
            .padding(.horizontal, 20)
            .padding(.top, 66)
            .padding(.bottom, 18)
            .background(CardBackground(radius: 28))
            .overlay(GameImage(name: "icon_worker", size: 104, fallback: "person.fill").offset(y: -58),
                     alignment: .top)
            .padding(.horizontal, 30)
            .scaleEffect(appeared ? 1 : 0.5)
            .opacity(appeared ? 1 : 0)
        }
        .onAppear {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.62)) { appeared = true }
        }
    }
}

// MARK: - Ajustes (dificultad y modo prueba)

extension Difficulty {
    var face: Color { [Color.gGreen, Color.gBlue, Color.gRed][rawValue] }
    var edge: Color { [Color.gGreenDark, Color.gBlueDark, Color.gRedDark][rawValue] }
    var symbol: String { ["leaf.fill", "hammer.fill", "flame.fill"][rawValue] }
}

struct SettingsView: View {
    @EnvironmentObject var game: GameState
    var onClose: () -> Void

    var body: some View {
        GameSheet(title: "AJUSTES", icon: "icon_settings", symbol: "gearshape.fill", showMoney: false, onClose: onClose) {
            SectionTitle(text: "DIFICULTAD")
            HStack(spacing: 8) {
                ForEach(Difficulty.allCases, id: \.rawValue) { d in
                    DifficultyOption(difficulty: d, selected: game.difficulty == d) {
                        game.setDifficulty(d)
                    }
                }
            }
            Text(game.difficulty.summary + ". Se aplica desde ahora; lo que ya compraste no cambia.")
                .font(.gameBody(13))
                .foregroundColor(Color.gInk.opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(CardBackground(radius: 14))
                .padding(.bottom, 5)

            SectionTitle(text: "MODO PRUEBA")
            TestModeCard()
            if game.testMode {
                SectionTitle(text: "ATAJOS DE PRUEBA")
                TestShortcuts()
            }
            Text("Obra en Marcha · versión \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?")")
                .font(.gameBody(12))
                .foregroundColor(Color.gCream.opacity(0.5))
                .frame(maxWidth: .infinity)
                .padding(.top, 6)
        }
    }
}

struct DifficultyOption: View {
    let difficulty: Difficulty
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: difficulty.symbol)
                    .font(.system(size: 22, weight: .black))
                GameText(text: difficulty.name.uppercased(), size: 16, color: .white, shadow: Color.black.opacity(0.35))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 66)
            .overlay(alignment: .topTrailing) {
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 20, weight: .black))
                        .foregroundStyle(Color.white, Color.gInk)
                        .offset(x: 5, y: -5)
                }
            }
        }
        .buttonStyle(ChunkyButtonStyle(face: selected ? difficulty.face : difficulty.face.opacity(0.45),
                                       edge: selected ? difficulty.edge : difficulty.edge.opacity(0.5)))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.white, lineWidth: selected ? 3 : 0)
                .padding(.bottom, 6)
        )
        .scaleEffect(selected ? 1.0 : 0.95)
        .animation(.spring(response: 0.25, dampingFraction: 0.6), value: selected)
    }
}

/// Interruptor grueso, con estilo de juego.
struct GameSwitch: View {
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(isOn ? Color.gGreen : Color(hex: 0x9A8F84))
                    .overlay(Capsule().strokeBorder(Color.gBrownDark, lineWidth: 2.5))
                Circle()
                    .fill(LinearGradient(colors: [Color.white, Color.gCreamDark], startPoint: .top, endPoint: .bottom))
                    .overlay(Circle().strokeBorder(Color.gBrownDark, lineWidth: 2.5))
                    .padding(3)
                    .shadow(color: Color.black.opacity(0.25), radius: 2, x: 0, y: 2)
            }
            .frame(width: 66, height: 38)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isOn)
        }
        .buttonStyle(.plain)
    }
}

struct TestModeCard: View {
    @EnvironmentObject var game: GameState

    var body: some View {
        HStack(spacing: 11) {
            SymbolTile(symbol: "testtube.2", tint: .gPurple)
            VStack(alignment: .leading, spacing: 3) {
                Text("Modo prueba")
                    .font(.game(18))
                    .foregroundColor(.gInk)
                Text(game.testMode
                     ? "Estás en la partida de prueba: plata infinita. Apagalo para volver a tu partida, tal cual la dejaste."
                     : "Partida aparte con plata infinita y atajos. Tu partida real queda guardada y vuelve intacta al apagarlo.")
                    .font(.gameBody(12.5))
                    .foregroundColor(Color.gInk.opacity(0.68))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 2)
            GameSwitch(isOn: game.testMode) {
                Haptics.hit(0.6)
                withAnimation(.easeOut(duration: 0.2)) { game.setTestMode(!game.testMode) }
            }
        }
        .padding(11)
        .background(CardBackground())
        .padding(.bottom, 5)
    }
}

struct TestShortcuts: View {
    @EnvironmentObject var game: GameState

    var body: some View {
        let cols = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
        LazyVGrid(columns: cols, spacing: 10) {
            ShortcutButton(symbol: "lock.open.fill", title: "Desbloquear todo", face: .gBlue, edge: .gBlueDark) {
                game.testUnlockAll()
            }
            ShortcutButton(symbol: "arrow.up.circle.fill", title: "Mejoras al máximo", face: .gPurple, edge: .gPurpleDark) {
                game.testMaxUpgrades()
            }
            ShortcutButton(symbol: "flame.fill", title: "+10 cartuchos", face: .gRed, edge: .gRedDark) {
                game.testAddCharges()
            }
            ShortcutButton(symbol: "forward.fill", title: "Siguiente obra", face: .gGreen, edge: .gGreenDark) {
                game.testNextObra()
            }
            ShortcutButton(symbol: "cart.fill", title: "Llenar carretilla", face: .gOrange, edge: .gOrangeDark) {
                game.testFillLoad()
            }
            ShortcutButton(symbol: "arrow.counterclockwise", title: "Reiniciar lote", face: Color(hex: 0x8A7A6A),
                           edge: Color(hex: 0x5C5249)) {
                game.testResetLot()
            }
        }
        .padding(.bottom, 4)
    }
}

struct ShortcutButton: View {
    let symbol: String
    let title: String
    let face: Color
    let edge: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: symbol)
                    .font(.system(size: 17, weight: .black))
                GameText(text: title, size: 15, color: .white, shadow: Color.black.opacity(0.35))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
        }
        .buttonStyle(ChunkyButtonStyle(face: face, edge: edge, radius: 14, depth: 5))
    }
}

// MARK: - Partida nueva: se elige la dificultad

struct DifficultyPromptView: View {
    @EnvironmentObject var game: GameState
    @State private var appeared = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.62)
                .overlay(SunRays().frame(width: 900, height: 900))
                .clipped()
                .ignoresSafeArea()

            VStack(spacing: 10) {
                Ribbon(text: game.testMode ? "¡PARTIDA DE PRUEBA!" : "¡OBRA NUEVA!")
                Text("¿Qué tan difícil la querés? La podés cambiar cuando quieras en Ajustes.")
                    .font(.gameBody(14))
                    .foregroundColor(Color.gInk.opacity(0.75))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(Difficulty.allCases, id: \.rawValue) { d in
                    Button {
                        Haptics.success()
                        game.difficulty = d
                        game.askDifficulty = false
                        game.save()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: d.symbol)
                                .font(.system(size: 24, weight: .black))
                                .frame(width: 34)
                            VStack(alignment: .leading, spacing: 0) {
                                GameText(text: d.name.uppercased(), size: 21, color: .white, shadow: Color.black.opacity(0.35))
                                Text(d.summary)
                                    .font(.gameBody(11))
                                    .foregroundColor(Color.white.opacity(0.92))
                                    .lineLimit(2)
                                    .minimumScaleFactor(0.8)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(ChunkyButtonStyle(face: d.face, edge: d.edge))
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 66)
            .padding(.bottom, 16)
            .background(CardBackground(radius: 28))
            .overlay(GameImage(name: "icon_crane", size: 110, fallback: "building.2.fill").offset(y: -60),
                     alignment: .top)
            .padding(.horizontal, 24)
            .scaleEffect(appeared ? 1 : 0.5)
            .opacity(appeared ? 1 : 0)
        }
        .onAppear {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.62)) { appeared = true }
        }
    }
}

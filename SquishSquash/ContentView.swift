import SpriteKit
import SwiftUI
import UIKit

struct ContentView: View {
    @EnvironmentObject private var appModel: AppModel

    var body: some View {
        let overlayVisible = appModel.activeSheet != nil

        ZStack {
            if let session = appModel.session {
                GameView(controller: session)
                    .blur(radius: overlayVisible ? 6 : 0)
                    .opacity(overlayVisible ? 0.5 : 1)
                    .transition(.opacity)
            } else {
                MainMenuView()
                    .blur(radius: overlayVisible ? 5 : 0)
                    .scaleEffect(overlayVisible ? 0.985 : 1)
                    .opacity(overlayVisible ? 0.4 : 1)
                    .transition(.opacity)
            }
        }
        .overlay(alignment: .center) {
            if let sheet = appModel.activeSheet {
                MenuOverlayContainer(isGameplay: appModel.session != nil) {
                    switch sheet {
                    case .settings:
                        SettingsSheet()
                    case .themes:
                        ThemePickerSheet()
                    case .gameMenu:
                        GameMenuSheet()
                    case .debugUnlock:
                        DebugUnlockSheet()
                    case .debugLab:
                        DebugLabSheet()
                    }
                }
                .id(sheet.id)
                .transition(.opacity.combined(with: .scale(scale: 0.98)))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: appModel.activeSheet != nil)
        .animation(.easeInOut(duration: 0.2), value: appModel.session == nil)
    }
}

private struct MainMenuView: View {
    @EnvironmentObject private var appModel: AppModel
    
    var body: some View {
        GeometryReader { proxy in
            let cardWidth = min(proxy.size.width - 48, 400)
            
            ZStack {
                MenuStudioBackdrop(theme: appModel.settings.theme)
                    .ignoresSafeArea()
                
                VStack(spacing: 0) {
                    Spacer()
                    
                    SquishSquashWordmark(maxWidth: cardWidth)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 60)
                    
                    MainMenuActionDeck(
                        hasSavedGame: appModel.hasSavedGame,
                        onNewGame: { appModel.startNewGame() },
                        onContinue: { appModel.resumeSavedGame() }
                    )
                    .frame(width: cardWidth)
                    
                    Spacer()
                    
                    HStack(spacing: 24) {
                        GlassIconButton(theme: appModel.settings.theme, systemName: "gearshape.fill", action: { appModel.present(.settings) })
                        GlassIconButton(theme: appModel.settings.theme, systemName: "trophy.fill", action: { appModel.showLeaderboards() })
                        GlassIconButton(theme: appModel.settings.theme, systemName: "sparkles.rectangle.stack.fill", action: { appModel.showAchievements() })
                    }
                    .padding(.bottom, 16)
                    
                    Text(versionString)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color.white.opacity(0.6))
                        .tracking(1.5)
                        .padding(.bottom, max(proxy.safeAreaInsets.bottom + 12, 24))
                }
            }
        }
    }
    
    private var versionString: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        return "v\(short)"
    }
}

private struct GlassIconButton: View {
    let theme: ThemeStyle
    let systemName: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 22, weight: .semibold, design: .rounded))
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, theme.accent.opacity(0.95))
                .shadow(color: .black.opacity(0.35), radius: 2, x: 0, y: 1)
                .frame(width: 54, height: 54)
                .liquidGlass(shape: Circle(), material: .thinMaterial)
        }
        .buttonStyle(.plain)
    }
}

private struct GameView: View {
    @EnvironmentObject private var appModel: AppModel
    @ObservedObject var controller: GameSessionController

    var body: some View {
        ZStack {
            GameSceneView(scene: controller.scene)
                .ignoresSafeArea()

            ReferenceCanvas { metrics in
                ZStack(alignment: .topLeading) {
                    topLeftHUD(metrics: metrics)

                    if controller.isGameOver {
                        GameOverOverlay(
                            score: controller.score,
                            squashes: controller.runSquashes,
                            onNewGame: {
                                appModel.restartCurrentRun()
                            },
                            onMainMenu: {
                                appModel.returnToMenuAfterGameOver()
                            }
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                        .padding(.horizontal, max(metrics.width(48), 20))
                    }

                    if !controller.isGameOver {
                        gameplayPowerupHUD(metrics: metrics)
                        ArcadeToolbarButton(
                            theme: appModel.settings.theme,
                            systemName: "line.3.horizontal",
                            width: max(metrics.width(144), UIDevice.current.userInterfaceIdiom == .phone ? 92 : 0),
                            height: max(metrics.height(72), UIDevice.current.userInterfaceIdiom == .phone ? 56 : 0)
                        ) {
                            appModel.present(.gameMenu)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .padding(.top, max(metrics.height(120), 72))
                        .padding(.trailing, max(metrics.width(24), 18))
                    }
                }
            }
            .ignoresSafeArea()
        }
    }

    private func topLeftHUD(metrics: ReplicaMetrics) -> some View {
        let scoreFont = max(metrics.width(92), 38)
        let detailFont = max(metrics.width(50), 21)
        let iconSize = max(metrics.width(64), 34)
        return VStack(alignment: .leading, spacing: max(metrics.height(8), 6)) {
            Text("\(controller.score)")
                .font(.system(size: scoreFont, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.35), radius: 0, x: 2, y: 2)

            HStack(spacing: max(metrics.width(8), 7)) {
                VegitableSpritesThumbnail(kind: .tier10, size: iconSize)
                    .shadow(color: .black.opacity(0.22), radius: 2, x: 0, y: 1)
                Text("\(controller.runSquashes)")
                    .font(.system(size: detailFont, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.35), radius: 0, x: 2, y: 2)
            }

            Text(formattedElapsed(controller.elapsedTime))
                .font(.system(size: detailFont, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.95))
                .shadow(color: .black.opacity(0.35), radius: 0, x: 2, y: 2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.top, max(metrics.height(126), 88))
        .padding(.leading, max(metrics.width(20), 14))
    }

    private func gameplayPowerupHUD(metrics: ReplicaMetrics) -> some View {
        let sidePadding = max(metrics.width(28), 18)
        let bottomPadding = max(metrics.height(104), 68)
        let hasWildSquash = controller.isDebugSession || appModel.progress.availableSquashes > 0
        let canUseWildSquash = hasWildSquash && controller.currentVegitableSpritesKind != .tierWild
        let canTriggerShake = !controller.didUseShakeUp
        let shakeStatusText = canTriggerShake ? "ONE-TIME SHAKE-UP" : "SHAKE-UP USED"
        let shakeButtonTitle = canTriggerShake ? "SHAKE-UP" : "USED"
        let wildCountText = controller.isDebugSession ? "INF" : "\(appModel.progress.availableSquashes)"

        return HStack(alignment: .bottom, spacing: max(metrics.width(24), 16)) {
            WildSquashButton(countText: wildCountText, metrics: metrics) {
                appModel.useWildSquash()
            }
            .opacity(canUseWildSquash ? 1 : 0.52)
            .disabled(!canUseWildSquash)

            Spacer(minLength: max(metrics.width(24), 16))

            VStack(alignment: .trailing, spacing: max(metrics.height(12), 8)) {
                Text(shakeStatusText)
                    .font(.system(size: max(metrics.width(20), 12), weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.3), radius: 0, x: 2, y: 2)

                ShakeLineButton(
                    title: shakeButtonTitle,
                    metrics: metrics,
                    isEnabled: canTriggerShake,
                    action: {
                        appModel.triggerShakeUp()
                    }
                )
            }
        }
        .padding(.horizontal, sidePadding)
        .padding(.bottom, bottomPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }

    private func formattedElapsed(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded(.down))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}

private final class GameSKView: SKView {
    override var canBecomeFirstResponder: Bool { false }
    override var editingInteractionConfiguration: UIEditingInteractionConfiguration { .none }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        suppressSystemMenuInteractions()
    }

    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        false
    }

    override func target(forAction action: Selector, withSender sender: Any?) -> Any? {
        nil
    }

    override func buildMenu(with builder: any UIMenuBuilder) {}

    override func addInteraction(_ interaction: any UIInteraction) {
        guard !isSystemMenuInteraction(interaction) else { return }
        super.addInteraction(interaction)
    }

    private func suppressSystemMenuInteractions() {
        interactions
            .filter(isSystemMenuInteraction)
            .forEach(removeInteraction)
    }

    private func isSystemMenuInteraction(_ interaction: any UIInteraction) -> Bool {
        interaction is UIEditMenuInteraction || interaction is UIContextMenuInteraction
    }
}

private struct GameSceneView: UIViewRepresentable {
    let scene: SKScene

    func makeUIView(context: Context) -> SKView {
        let view = GameSKView()
        view.isOpaque = false
        view.backgroundColor = .clear
        view.allowsTransparency = true
        view.ignoresSiblingOrder = true
        view.shouldCullNonVisibleNodes = true
        view.isMultipleTouchEnabled = false
        view.preferredFramesPerSecond = min(UIScreen.main.maximumFramesPerSecond, 60)
        view.presentScene(scene)
        return view
    }

    func updateUIView(_ uiView: SKView, context: Context) {
        uiView.isOpaque = false
        uiView.backgroundColor = .clear
        uiView.allowsTransparency = true
        uiView.isMultipleTouchEnabled = false
        uiView.preferredFramesPerSecond = min(UIScreen.main.maximumFramesPerSecond, 60)
        if uiView.scene !== scene {
            uiView.presentScene(scene)
        }
    }
}

private struct GameMenuSheet: View {
    @EnvironmentObject private var appModel: AppModel

    var body: some View {
        GlassSheet {
            VStack(spacing: 14) {
                HStack(spacing: 14) {
                    GlassCompactButton(title: "Resume", systemName: "play.fill") {
                        appModel.dismissPresentedSheet()
                    }
                    GlassCompactButton(title: "Restart", systemName: "arrow.clockwise") {
                        appModel.restartCurrentRun()
                    }
                }

                GlassCompactButton(title: "Main Menu", systemName: "house.fill") {
                    appModel.returnToMenuFromCurrentSession()
                }

                if appModel.isDebugUnlocked {
                    GlassCompactButton(
                        title: appModel.isDebugSessionActive ? "Debug Lab On" : "Debug Lab",
                        systemName: appModel.isDebugSessionActive ? "ladybug.fill" : "hammer.fill"
                    ) {
                        appModel.openDebugLab()
                    }
                }

                HStack(spacing: 14) {
                    GlassTogglePill(systemName: appModel.settings.musicEnabled ? "music.note" : "music.note.slash", isOn: appModel.settings.musicEnabled) { appModel.updateMusicEnabled(!appModel.settings.musicEnabled) }
                    GlassTogglePill(systemName: appModel.settings.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill", isOn: appModel.settings.soundEnabled) { appModel.updateSoundEnabled(!appModel.settings.soundEnabled) }
                    GlassTogglePill(systemName: appModel.settings.hapticsEnabled ? "dot.radiowaves.left.and.right" : "iphone.slash", isOn: appModel.settings.hapticsEnabled) { appModel.updateHapticsEnabled(!appModel.settings.hapticsEnabled) }
                }
            }
        }
    }
}

private struct SettingsSheet: View {
    @EnvironmentObject private var appModel: AppModel

    var body: some View {
        GlassSheet {
            VStack(spacing: 14) {
                HStack(spacing: 14) {
                    GlassTogglePill(systemName: appModel.settings.musicEnabled ? "music.note" : "music.note.slash", isOn: appModel.settings.musicEnabled) { appModel.updateMusicEnabled(!appModel.settings.musicEnabled) }
                    GlassTogglePill(systemName: appModel.settings.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill", isOn: appModel.settings.soundEnabled) { appModel.updateSoundEnabled(!appModel.settings.soundEnabled) }
                    GlassTogglePill(systemName: appModel.settings.hapticsEnabled ? "dot.radiowaves.left.and.right" : "iphone.slash", isOn: appModel.settings.hapticsEnabled) { appModel.updateHapticsEnabled(!appModel.settings.hapticsEnabled) }
                }

                HStack(spacing: 14) {
                    GlassCompactButton(title: "Themes", systemName: "paintpalette.fill") {
                        appModel.present(.themes)
                    }
                    GlassCompactButton(title: "Done", systemName: "checkmark") {
                        appModel.dismissPresentedSheet()
                    }
                }

                if appModel.isDebugUnlocked {
                    GlassCompactButton(
                        title: appModel.isDebugSessionActive ? "Debug Lab On" : "Debug Lab",
                        systemName: appModel.isDebugSessionActive ? "ladybug.fill" : "hammer.fill"
                    ) {
                        appModel.openDebugLab()
                    }
                }
            }
        }
    }
}

private struct HarvestStatsBoard: View {
    let topScore: Int
    let totalSquashes: Int

    var body: some View {
        StudioCard(
            fill: Color(red: 0.97, green: 0.94, blue: 0.87),
            accent: Color(red: 0.42, green: 0.31, blue: 0.18)
        ) {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("HARVEST LEDGER")
                            .font(.system(size: 11, weight: .heavy, design: .monospaced))
                            .tracking(1.9)
                            .foregroundStyle(Color(red: 0.44, green: 0.28, blue: 0.17))

                        Text("Your best runs and your saved squash stash.")
                            .font(.system(size: 13, weight: .medium, design: .serif))
                            .foregroundStyle(Color.black.opacity(0.58))
                    }

                    Spacer(minLength: 10)

                    Text("LIVE")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .tracking(1.4)
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Color(red: 0.20, green: 0.23, blue: 0.27)))
                }

                HStack(spacing: 12) {
                    StudioStatCard(
                        eyebrow: "TOP SCORE",
                        value: "\(topScore)",
                        accent: Color(red: 0.93, green: 0.47, blue: 0.26),
                        icon: "rosette"
                    )

                    StudioStatCard(
                        eyebrow: "SQUASH BANK",
                        value: "\(totalSquashes)",
                        accent: Color(red: 0.22, green: 0.56, blue: 0.28),
                        customIcon: {
                            VegitableSpritesThumbnail(kind: .tier10, size: 28)
                        }
                    )
                }
            }
        }
    }
}

private enum StudioActionAccent {
    case leaf
    case sun
    case berry

    var colors: [Color] {
        switch self {
        case .leaf:
            return [
                Color(red: 0.34, green: 0.68, blue: 0.34),
                Color(red: 0.16, green: 0.43, blue: 0.22)
            ]
        case .sun:
            return [
                Color(red: 1.0, green: 0.82, blue: 0.35),
                Color(red: 0.92, green: 0.54, blue: 0.16)
            ]
        case .berry:
            return [
                Color(red: 0.86, green: 0.36, blue: 0.39),
                Color(red: 0.54, green: 0.16, blue: 0.24)
            ]
        }
    }
}

private enum ArcadeTone: Equatable {
    case ember
    case cloud

    var colors: [Color] {
        switch self {
        case .ember:
            return [
                Color(red: 0.96, green: 0.44, blue: 0.28),
                Color(red: 0.74, green: 0.20, blue: 0.16)
            ]
        case .cloud:
            return [
                Color.white,
                Color(red: 0.94, green: 0.95, blue: 0.98)
            ]
        }
    }

    var stroke: Color {
        switch self {
        case .ember:
            return Color(red: 0.45, green: 0.12, blue: 0.10).opacity(0.32)
        case .cloud:
            return Color.black.opacity(0.06)
        }
    }
}

private struct ArcadeChrome: View {
    let tone: ArcadeTone
    var cornerRadius: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(LinearGradient(colors: tone.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(tone.stroke, lineWidth: 1)
            )
            .shadow(color: .black.opacity(tone == .cloud ? 0.08 : 0.18), radius: 14, y: 8)
    }
}

private struct MenuStudioBackdrop: View {
    let theme: ThemeStyle

    var body: some View {
        ZStack {
            ThemeBackdrop(theme: theme, mode: .menu)

            LinearGradient(
                colors: [
                    Color.black.opacity(0.08),
                    Color.black.opacity(0.22)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(spacing: 0) {
                HStack {
                    RoundedRectangle(cornerRadius: 56, style: .continuous)
                        .fill(Color.white.opacity(0.10))
                        .frame(width: 210, height: 210)
                        .rotationEffect(.degrees(-16))
                        .blur(radius: 22)
                        .offset(x: -60, y: -40)
                    Spacer()
                }

                Spacer()

                RoundedRectangle(cornerRadius: 64, style: .continuous)
                    .fill(Color.black.opacity(0.15))
                    .frame(height: 208)
                    .blur(radius: 38)
                    .offset(y: 112)
            }
        }
    }
}

private struct MarketHeroCard: View {
    let versionString: String
    let theme: ThemeStyle

    var body: some View {
        StudioCard(
            fill: Color(red: 0.98, green: 0.94, blue: 0.86),
            accent: Color(red: 0.29, green: 0.22, blue: 0.14)
        ) {
            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                theme.accent.opacity(0.22),
                                Color.white.opacity(0.12),
                                Color.clear
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                HStack(alignment: .top, spacing: 18) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 8) {
                            MenuInfoBadge(title: "KITCHEN STACKER", fill: Color.white.opacity(0.78), textColor: Color(red: 0.33, green: 0.22, blue: 0.14))
                            MenuInfoBadge(title: theme.displayName.uppercased(), fill: theme.accent.opacity(0.20), textColor: Color(red: 0.18, green: 0.20, blue: 0.24))
                        }

                        SquishSquashWordmark(maxWidth: nil)

                        Text("Build a bright little produce tower, chase high scores, and keep the pile balanced before the garden closes.")
                            .font(.system(size: 15, weight: .medium, design: .serif))
                            .foregroundStyle(Color.black.opacity(0.66))
                            .fixedSize(horizontal: false, vertical: true)

                        HStack(spacing: 10) {
                            Label("Stack fast", systemImage: "square.stack.3d.up.fill")
                            Label("Merge big", systemImage: "sparkles")
                        }
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(red: 0.26, green: 0.31, blue: 0.25))
                    }

                    Spacer(minLength: 0)

                    VStack(alignment: .trailing, spacing: 12) {
                        Text(versionString)
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .tracking(1.6)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Color.white.opacity(0.82)))

                        MenuProduceCluster()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(minHeight: 254)
    }
}

private struct StudioSectionHeader: View {
    let eyebrow: String
    let title: String

    var body: some View {
        VStack(spacing: 6) {
            Text(eyebrow)
                .font(.system(size: 11, weight: .heavy, design: .monospaced))
                .tracking(2)
                .foregroundStyle(Color(red: 0.54, green: 0.31, blue: 0.15))
            Text(title)
                .font(.system(size: 27, weight: .black, design: .serif))
                .foregroundStyle(Color(red: 0.16, green: 0.18, blue: 0.22))
        }
    }
}

private struct StudioSheet<Content: View>: View {
    let width: CGFloat
    let height: CGFloat
    let content: () -> Content

    var body: some View {
        GlassSheet(content: content)
    }
}

private struct GlassSheet<Content: View>: View {
    @EnvironmentObject private var appModel: AppModel
    let content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 22)
        .frame(maxWidth: 300)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 32, style: .continuous)
                    .fill(appModel.settings.theme.glassTint.opacity(0.10))
                RoundedRectangle(cornerRadius: 32, style: .continuous)
                    .fill(.regularMaterial)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [.white.opacity(0.45), .clear, .white.opacity(0.15)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: .black.opacity(0.18), radius: 20, x: 0, y: 10)
    }
}

private struct GlassCompactButton: View {
    @EnvironmentObject private var appModel: AppModel
    let title: String
    let systemName: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: systemName)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                Text(title)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(appModel.settings.theme.modalButtonBackdrop))
            .liquidGlass(shape: RoundedRectangle(cornerRadius: 16, style: .continuous), material: .thinMaterial)
        }
        .buttonStyle(.plain)
    }
}

private struct GlassTogglePill: View {
    @EnvironmentObject private var appModel: AppModel
    let systemName: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundStyle(isOn ? Color.white : Color.white.opacity(0.48))
                .frame(width: 48, height: 48)
                .background(Circle().fill(isOn ? appModel.settings.theme.modalButtonBackdrop : Color.black.opacity(0.18)))
                .liquidGlass(shape: Circle(), material: .thinMaterial)
        }
        .buttonStyle(.plain)
    }
}

private struct StudioCard<Content: View>: View {
    let fill: Color
    let accent: Color
    let content: () -> Content

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(fill)
                .overlay(
                    RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .stroke(Color.black.opacity(0.08), lineWidth: 1)
                )

            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(accent)
                .frame(width: 66, height: 8)
                .padding(.top, 14)
                .padding(.leading, 18)

            content()
                .padding(18)
        }
        .shadow(color: .black.opacity(0.10), radius: 14, y: 8)
    }
}

private struct StudioStatCard<CustomIcon: View>: View {
    let eyebrow: String
    let value: String
    let accent: Color
    var icon: String? = nil
    @ViewBuilder var customIcon: () -> CustomIcon

    init(eyebrow: String, value: String, accent: Color, icon: String) where CustomIcon == EmptyView {
        self.eyebrow = eyebrow
        self.value = value
        self.accent = accent
        self.icon = icon
        self.customIcon = { EmptyView() }
    }

    init(eyebrow: String, value: String, accent: Color, @ViewBuilder customIcon: @escaping () -> CustomIcon) {
        self.eyebrow = eyebrow
        self.value = value
        self.accent = accent
        self.customIcon = customIcon
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.white.opacity(0.82))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(Color.black.opacity(0.06), lineWidth: 1)
                )

            Circle()
                .fill(accent.opacity(0.16))
                .frame(width: 46, height: 46)
                .overlay(
                    Group {
                        if let icon {
                            Image(systemName: icon)
                                .font(.system(size: 18, weight: .black))
                                .foregroundStyle(accent)
                        } else {
                            customIcon()
                        }
                    }
                )
                .padding(.top, 14)
                .padding(.leading, 14)

            VStack(alignment: .leading, spacing: 10) {
                Spacer(minLength: 34)

                Text(value)
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundStyle(Color(red: 0.16, green: 0.18, blue: 0.22))

                Text(eyebrow)
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .tracking(1.4)
                    .foregroundStyle(Color.black.opacity(0.58))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, minHeight: 134)
    }
}

private struct StudioActionButton: View {
    let title: String
    let subtitle: String
    let accent: StudioActionAccent
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Circle()
                    .fill(Color.white.opacity(0.18))
                    .frame(width: 42, height: 42)
                    .overlay(
                        Image(systemName: symbolName)
                            .font(.system(size: 16, weight: .black))
                            .foregroundStyle(.white)
                    )

                VStack(alignment: .leading, spacing: 3) {
                    Text(title.uppercased())
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .tracking(0.7)
                        .foregroundStyle(.white)
                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium, design: .serif))
                        .foregroundStyle(Color.white.opacity(0.82))
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 8)

                Image(systemName: "arrow.right")
                    .font(.system(size: 14, weight: .black))
                    .foregroundStyle(Color.white.opacity(0.92))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(LinearGradient(colors: accent.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
            )
        }
        .buttonStyle(.plain)
    }

    private var symbolName: String {
        switch accent {
        case .leaf:
            return "leaf.fill"
        case .sun:
            return "sun.max.fill"
        case .berry:
            return "house.fill"
        }
    }
}

private struct StudioSettingsBoard<Content: View>: View {
    let width: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        StudioCard(fill: Color(red: 0.97, green: 0.95, blue: 0.90), accent: Color(red: 0.31, green: 0.28, blue: 0.20)) {
            content()
                .padding(.horizontal, 18)
                .padding(.vertical, 16)
        }
        .frame(width: width)
        .frame(minHeight: 116)
    }
}

private struct StudioToggleBoard: View {
    @EnvironmentObject private var appModel: AppModel
    let width: CGFloat

    var body: some View {
        StudioSettingsBoard(width: width) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("ROOM CONTROLS")
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .tracking(1.9)
                        .foregroundStyle(Color(red: 0.42, green: 0.29, blue: 0.17))

                    Text("Quick switches for the studio mood and feel.")
                        .font(.system(size: 13, weight: .medium, design: .serif))
                        .foregroundStyle(Color.black.opacity(0.58))
                }

                HStack(spacing: 10) {
                    StudioToggleButton(
                        title: "Music",
                        systemName: appModel.settings.musicEnabled ? "music.note.list" : "music.note.slash",
                        isOn: appModel.settings.musicEnabled
                    ) {
                        appModel.updateMusicEnabled(!appModel.settings.musicEnabled)
                    }

                    StudioToggleButton(
                        title: "Sound",
                        systemName: appModel.settings.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill",
                        isOn: appModel.settings.soundEnabled
                    ) {
                        appModel.updateSoundEnabled(!appModel.settings.soundEnabled)
                    }

                    StudioToggleButton(
                        title: "Haptics",
                        systemName: appModel.settings.hapticsEnabled ? "dot.radiowaves.left.and.right" : "iphone.slash",
                        isOn: appModel.settings.hapticsEnabled
                    ) {
                        appModel.updateHapticsEnabled(!appModel.settings.hapticsEnabled)
                    }
                }
            }
        }
    }
}

private struct StudioToggleButton: View {
    let title: String
    let systemName: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Circle()
                    .fill(isOn ? Color.white.opacity(0.18) : Color.black.opacity(0.05))
                    .frame(width: 36, height: 36)
                    .overlay(
                        Image(systemName: systemName)
                            .font(.system(size: 16, weight: .black))
                    )

                Text(title.uppercased())
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(0.7)
                Text(isOn ? "ACTIVE" : "OFF")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .tracking(1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 86)
            .foregroundStyle(isOn ? Color.white : Color(red: 0.30, green: 0.28, blue: 0.24))
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(
                        isOn
                            ? LinearGradient(
                                colors: [
                                    Color(red: 0.30, green: 0.64, blue: 0.33),
                                    Color(red: 0.17, green: 0.42, blue: 0.22)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            : LinearGradient(
                                colors: [
                                    Color.white.opacity(0.86),
                                    Color(red: 0.95, green: 0.93, blue: 0.88)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .stroke(Color.black.opacity(isOn ? 0.12 : 0.08), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

private struct StudioUtilityButton: View {
    let label: String
    let subtitle: String
    let systemName: String
    let action: () -> Void

    init(label: String, subtitle: String = "", systemName: String, action: @escaping () -> Void) {
        self.label = label
        self.subtitle = subtitle
        self.systemName = systemName
        self.action = action
    }

    var body: some View {
        let showsSubtitle = !subtitle.isEmpty

        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                Circle()
                    .fill(Color(red: 0.98, green: 0.86, blue: 0.58))
                    .frame(width: 38, height: 38)
                    .overlay(
                        Image(systemName: systemName)
                            .font(.system(size: 15, weight: .black))
                            .foregroundStyle(Color(red: 0.28, green: 0.23, blue: 0.16))
                    )

                VStack(alignment: .leading, spacing: 4) {
                    Text(label.uppercased())
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    if showsSubtitle {
                        Text(subtitle)
                            .font(.system(size: 12, weight: .medium, design: .serif))
                            .foregroundStyle(Color.black.opacity(0.58))
                            .lineLimit(2)
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .frame(minHeight: showsSubtitle ? 108 : 74, alignment: .topLeading)
            .foregroundStyle(Color(red: 0.20, green: 0.22, blue: 0.24))
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color.white.opacity(0.86))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .stroke(Color.black.opacity(0.08), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

private struct MainMenuMoodCard: View {
    let theme: ThemeStyle

    var body: some View {
        StudioCard(fill: Color(red: 0.95, green: 0.96, blue: 0.91), accent: theme.accent.opacity(0.9)) {
            VStack(alignment: .leading, spacing: 14) {
                Text("CURRENT MOOD")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .tracking(1.9)
                    .foregroundStyle(Color(red: 0.25, green: 0.26, blue: 0.22))

                HStack(spacing: 14) {
                    ThemePreviewSwatch(theme: theme)
                        .frame(width: 88, height: 108)
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

                    VStack(alignment: .leading, spacing: 6) {
                        Text(theme.displayName)
                            .font(.system(size: 25, weight: .black, design: .serif))
                            .foregroundStyle(Color(red: 0.16, green: 0.18, blue: 0.22))

                        Text(theme.description)
                            .font(.system(size: 13, weight: .medium, design: .serif))
                            .foregroundStyle(Color.black.opacity(0.60))
                            .fixedSize(horizontal: false, vertical: true)

                        MenuInfoBadge(
                            title: "DESIGNED FOR QUICK RUNS",
                            fill: Color.white.opacity(0.78),
                            textColor: Color(red: 0.27, green: 0.29, blue: 0.26)
                        )
                    }
                }
            }
        }
    }
}

private struct MainMenuActionDeck: View {
    let hasSavedGame: Bool
    let onNewGame: () -> Void
    let onContinue: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            MenuLaunchCard(
                eyebrow: hasSavedGame ? "FRESH START" : "READY TO PLAY",
                title: "Start Fresh Run",
                subtitle: "Open a new board and start building your next produce tower.",
                accent: .sun,
                symbolName: "play.fill",
                isPrimary: true,
                action: onNewGame
            )

            if hasSavedGame {
                MenuLaunchCard(
                    eyebrow: "PICK UP WHERE YOU LEFT OFF",
                    title: "Continue Crop",
                    subtitle: "Jump back into your saved stack and keep climbing.",
                    accent: .leaf,
                    symbolName: "arrow.clockwise",
                    isPrimary: false,
                    action: onContinue
                )
            }
        }
    }
}

private struct MenuLaunchCard: View {
    let eyebrow: String
    let title: String
    let subtitle: String
    let accent: StudioActionAccent
    let symbolName: String
    let isPrimary: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: symbolName)
                    .font(.system(size: isPrimary ? 22 : 18, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.25), radius: 2, x: 0, y: 1)
                    .frame(width: isPrimary ? 50 : 44, height: isPrimary ? 50 : 44)
                    .background(Circle().fill(Color.black.opacity(0.22)))
                    .liquidGlass(shape: Circle(), material: .thinMaterial)

                VStack(alignment: .leading, spacing: 3) {
                    Text(eyebrow.uppercased())
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .tracking(0.8)
                        .foregroundStyle(.white.opacity(0.72))
                    Text(title)
                        .font(.system(size: isPrimary ? 22 : 18, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.2), radius: 2, x: 0, y: 1)
                    Text(subtitle)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.78))
                        .lineLimit(2)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, isPrimary ? 18 : 14)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Color.black.opacity(0.12)))
            .liquidGlass(shape: RoundedRectangle(cornerRadius: 24, style: .continuous), material: .ultraThinMaterial)
        }
        .buttonStyle(.plain)
    }
}

private struct MenuInfoBadge: View {
    let title: String
    let fill: Color
    let textColor: Color

    var body: some View {
        Text(title)
            .font(.system(size: 10, weight: .heavy, design: .monospaced))
            .tracking(1.3)
            .foregroundStyle(textColor)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Capsule().fill(fill))
    }
}

private struct MenuProduceCluster: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(Color.white.opacity(0.22))
                .frame(width: 118, height: 118)

            Circle()
                .fill(Color.white.opacity(0.10))
                .frame(width: 78, height: 78)
                .offset(x: 28, y: 22)

            VegitableSpritesThumbnail(kind: .tier6, size: 72)
                .offset(x: -14, y: 10)

            VegitableSpritesThumbnail(kind: .tier7, size: 62)
                .offset(x: 24, y: -10)

            VegitableSpritesThumbnail(kind: .tier10, size: 58)
                .offset(x: 10, y: 36)
        }
        .frame(width: 126, height: 136)
    }
}

private struct ThemePickerSheet: View {
    @EnvironmentObject private var appModel: AppModel

    var body: some View {
        GlassSheet {
            VStack(spacing: 12) {
                ForEach(ThemeStyle.allCases) { theme in
                    Button {
                        appModel.handleThemeSelection(theme)
                    } label: {
                        HStack(spacing: 12) {
                            ThemePreviewSwatch(theme: theme)
                                .frame(width: 44, height: 44)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                            Text(theme.displayName)
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)

                            Spacer()

                            if theme == appModel.settings.theme {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                                    .foregroundStyle(theme.accent)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(theme == appModel.settings.theme ? theme.modalButtonBackdrop : Color.black.opacity(0.12))
                        )
                        .liquidGlass(
                            shape: RoundedRectangle(cornerRadius: 16, style: .continuous),
                            material: .thinMaterial
                        )
                    }
                    .buttonStyle(.plain)
                }

                GlassCompactButton(title: "Done", systemName: "checkmark") {
                    appModel.dismissPresentedSheet()
                }
            }
        }
    }
}

private struct DebugUnlockSheet: View {
    @EnvironmentObject private var appModel: AppModel
    @State private var pin = ""
    @State private var showsError = false

    var body: some View {
        GlassSheet {
            VStack(spacing: 14) {
                Text("DEBUG SIGNAL")
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .foregroundStyle(.white)

                Text("Ocean tapped 10 times. Enter the lab PIN to unlock the separate debug sandbox.")
                    .font(.system(size: 14, weight: .medium, design: .serif))
                    .foregroundStyle(Color.white.opacity(0.82))
                    .multilineTextAlignment(.center)

                SecureField("PIN", text: $pin)
                    .textContentType(.oneTimeCode)
                    .keyboardType(.numberPad)
                    .font(.system(size: 20, weight: .bold, design: .monospaced))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 14)
                    .frame(height: 52)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Color.black.opacity(0.18))
                    )

                if showsError {
                    Text("Incorrect PIN.")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(red: 1.0, green: 0.72, blue: 0.72))
                }

                HStack(spacing: 14) {
                    GlassCompactButton(title: "Cancel", systemName: "xmark") {
                        appModel.cancelDebugUnlock()
                    }
                    GlassCompactButton(title: "Unlock", systemName: "lock.open.fill") {
                        showsError = !appModel.submitDebugUnlock(pin: pin)
                    }
                }
            }
        }
    }
}

private struct DebugLabSheet: View {
    @EnvironmentObject private var appModel: AppModel

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        GlassSheet {
            VStack(spacing: 14) {
                Text("DEBUG LAB")
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .foregroundStyle(.white)

                Text("Runs launched here stay separate from normal saves, rewards, and leaderboards.")
                    .font(.system(size: 14, weight: .medium, design: .serif))
                    .foregroundStyle(Color.white.opacity(0.82))
                    .multilineTextAlignment(.center)

                if appModel.session != nil, !appModel.isDebugSessionActive {
                    Text("Starting a debug run will replace the current live run, but your normal saved run stays untouched.")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.76))
                        .multilineTextAlignment(.center)
                }

                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(DebugDropChoice.allCases) { choice in
                        DebugDropChoiceButton(
                            choice: choice,
                            isSelected: appModel.debugToolkit.preferredDropChoice == choice
                        ) {
                            appModel.updateDebugDropChoice(choice)
                        }
                    }
                }

                if appModel.isDebugSessionActive {
                    Text("Debug run active: unlimited shakes, unlimited wild fruits, and forced drop selection are live now.")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.82))
                        .multilineTextAlignment(.center)
                }

                HStack(spacing: 14) {
                    if appModel.isDebugSessionActive {
                        GlassCompactButton(title: "Turn Off", systemName: "power") {
                            appModel.turnOffDebugMode()
                        }
                    } else {
                        GlassCompactButton(title: "Start Debug", systemName: "ladybug.fill") {
                            appModel.startDebugGame()
                        }
                    }

                    GlassCompactButton(title: "Close", systemName: "checkmark") {
                        appModel.dismissPresentedSheet()
                    }
                }
            }
        }
    }
}

private struct DebugDropChoiceButton: View {
    let choice: DebugDropChoice
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                if let kind = choice.vegitableKind {
                    VegitableSpritesThumbnail(kind: kind, size: 40)
                        .frame(width: 40, height: 40)
                } else {
                    Image(systemName: "die.face.5.fill")
                        .font(.system(size: 24, weight: .black))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                }

                Text(choice.displayName.uppercased())
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 96)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(isSelected ? Color.white.opacity(0.26) : Color.black.opacity(0.18))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(isSelected ? Color.white.opacity(0.55) : Color.clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct ThemeCard: View {
    let theme: ThemeStyle
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack(alignment: .topTrailing) {
                    if let image = BundleAsset.image(named: theme.previewResource, folder: .sprites) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 82, height: 82)
                            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    } else {
                        ThemePreviewSwatch(theme: theme)
                            .frame(width: 82, height: 82)
                    }

                    Circle()
                        .fill(isSelected ? theme.accent : Color.white.opacity(0.85))
                        .frame(width: 22, height: 22)
                        .overlay(
                            Image(systemName: isSelected ? "checkmark" : "plus")
                                .font(.system(size: 11, weight: .black))
                                .foregroundStyle(isSelected ? .white : Color.black.opacity(0.5))
                        )
                        .offset(x: 6, y: -6)
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text(theme.displayName.uppercased())
                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                        .foregroundStyle(Color(red: 0.16, green: 0.19, blue: 0.22))
                        .tracking(0.8)
                    Text(theme.description)
                        .font(.system(size: 13, weight: .medium, design: .serif))
                        .foregroundStyle(Color.black.opacity(0.62))
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Color(red: 1.0, green: 0.98, blue: 0.94))
                    .overlay(
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .stroke(isSelected ? theme.accent.opacity(0.7) : Color.black.opacity(0.07), lineWidth: isSelected ? 2 : 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

private struct ThemePreviewSwatch: View {
    let theme: ThemeStyle

    var body: some View {
        ZStack {
            LinearGradient(
                colors: theme.menuGradient,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Image(systemName: symbolName)
                .font(.system(size: 28, weight: .black))
                .foregroundStyle(.white.opacity(0.92))
                .shadow(color: .black.opacity(0.16), radius: 4, y: 2)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var symbolName: String {
        switch theme {
        case .nocturne:
            return "moon.stars.fill"
        case .harvest:
            return "leaf.fill"
        case .ocean:
            return "drop.fill"
        }
    }
}

private enum BackdropMode {
    case menu
    case gameplay
}

private struct ThemeBackdrop: View {
    let theme: ThemeStyle
    let mode: BackdropMode

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                ThemeAnimatedMeshBackground(theme: theme)
                    .frame(width: proxy.size.width, height: proxy.size.height)

                if let image = BundleAsset.image(named: resourceName, folder: .sprites) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .clipped()
                        .opacity(0.14)
                        .blendMode(.overlay)
                }

                ThemeRadialGlowOverlay(theme: theme)
                    .opacity(mode == .gameplay ? 0.35 : 0.55)
                    .allowsHitTesting(false)
            }
        }
    }

    private var resourceName: String {
        switch mode {
        case .menu:
            return theme.menuBackdropResource
        case .gameplay:
            return theme.gameplayBackdropResource
        }
    }
}

private struct MenuOverlayContainer<Content: View>: View {
    let isGameplay: Bool
    @ViewBuilder let content: () -> Content

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea()

            Color.black.opacity(isGameplay ? 0.28 : 0.18)
                .ignoresSafeArea()

            content()
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
    }
}

private struct DangerStatusPill: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.95, green: 0.45, blue: 0.31),
                            Color(red: 0.60, green: 0.15, blue: 0.14)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Text("GAME OVER")
                .font(.system(size: 14, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
        }
        .frame(width: 170, height: 46)
        .shadow(color: .black.opacity(0.12), radius: 8, y: 4)
    }
}

private struct GameOverOverlay: View {
    let score: Int
    let squashes: Int
    let onNewGame: () -> Void
    let onMainMenu: () -> Void

    private let ink = Color(red: 0.12, green: 0.14, blue: 0.20)

    var body: some View {
        GlassSheet {
            VStack(spacing: 16) {
                Text("GAME OVER")
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .tracking(2)
                    .foregroundStyle(ink.opacity(0.62))

                Text("\(score)")
                    .font(.system(size: 48, weight: .heavy, design: .rounded))
                    .foregroundStyle(ink)

                GlassCompactButton(title: "Play Again", systemName: "play.fill") {
                    onNewGame()
                }
                GlassCompactButton(title: "Main Menu", systemName: "house.fill") {
                    onMainMenu()
                }
            }
        }
    }
}

private struct ArcadeToolbarButton: View {
    let theme: ThemeStyle
    let systemName: String
    let width: CGFloat
    let height: CGFloat
    let action: () -> Void

    var body: some View {
        let isPhone = UIDevice.current.userInterfaceIdiom == .phone
        let corner: CGFloat = isPhone ? 18 : 16
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)

        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: min(width, height) * (isPhone ? 0.36 : 0.42), weight: .heavy, design: .rounded))
                .symbolRenderingMode(.palette)
                .foregroundStyle(theme.accent, Color(red: 0.12, green: 0.14, blue: 0.22))
                .shadow(color: .black.opacity(0.2), radius: 2, x: 0, y: 1)
                .frame(width: width, height: height)
                .background(shape.fill(Color.black.opacity(0.14)))
                .liquidGlass(shape: shape, material: .ultraThinMaterial)
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
    }
}

private struct MenuLogoView: View {
    let maxWidth: CGFloat

    var body: some View {
        SquishSquashWordmark(maxWidth: maxWidth)
    }
}

private struct FloatingRestartButton: View {
    let size: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(Color.black.opacity(0.62))
                    .shadow(color: .black.opacity(0.18), radius: 8, y: 5)

                Image(systemName: "rocket.fill")
                    .font(.system(size: size * 0.32, weight: .black))
                    .foregroundStyle(.white)
                    .rotationEffect(.degrees(20))
            }
            .frame(width: size, height: size)
        }
        .buttonStyle(.plain)
    }
}

private struct MenuSheetButton: View {
    let title: String
    var tint: Color = .black
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 20, weight: .black, design: .rounded))
                .foregroundStyle(tint)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color(uiColor: .secondarySystemBackground))
                )
        }
        .buttonStyle(.plain)
    }
}

private struct WildSquashButton: View {
    let countText: String
    let metrics: ReplicaMetrics
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: metrics.height(8)) {
                Text("WILD")
                    .font(.system(size: max(metrics.width(22), 12), weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.28), radius: 0, x: 2, y: 2)

                ZStack(alignment: .topTrailing) {
                    VegitableSpritesThumbnail(kind: .tierWild, size: metrics.width(78))
                        .frame(width: metrics.width(78), height: metrics.width(78))

                    Image(systemName: "sparkles")
                        .font(.system(size: max(metrics.width(16), 10), weight: .black))
                        .foregroundStyle(Color(red: 1, green: 0.93, blue: 0.54))
                }

                Text(countText)
                    .font(.system(size: metrics.width(28), weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.3), radius: 3, y: 1)
            }
            .padding(.vertical, metrics.height(14))
            .padding(.horizontal, metrics.width(12))
            .background(RoundedRectangle(cornerRadius: metrics.width(28), style: .continuous).fill(Color.black.opacity(0.14)))
            .liquidGlass(shape: RoundedRectangle(cornerRadius: metrics.width(28), style: .continuous), material: .ultraThinMaterial)
        }
        .buttonStyle(.plain)
    }
}

private struct ShakeLineButton: View {
    let title: String
    let metrics: ReplicaMetrics
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                ArcadeChrome(tone: .ember, cornerRadius: metrics.height(18))
                    .frame(width: metrics.width(188), height: metrics.height(60))

                Text(title)
                    .font(.system(size: metrics.width(28), weight: .black, design: .rounded))
                    .foregroundStyle(.white)
            }
        }
        .opacity(isEnabled ? 1 : 0.7)
        .buttonStyle(.plain)
        .disabled(!isEnabled)
    }
}

private struct SquishSquashWordmark: View {
    var maxWidth: CGFloat? = nil

    var body: some View {
        VStack(spacing: -4) {
            Text("SQUISH")
                .font(.system(size: 28, weight: .heavy, design: .rounded))
                .foregroundStyle(Color(red: 0.18, green: 0.30, blue: 0.15))
                .shadow(color: .white.opacity(0.35), radius: 0, x: 0, y: 1)

            Text("SQUASH")
                .font(.system(size: 34, weight: .heavy, design: .rounded))
                .foregroundStyle(Color(red: 0.96, green: 0.60, blue: 0.14))
                .shadow(color: .black.opacity(0.12), radius: 2, x: 0, y: 1)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .frame(maxWidth: maxWidth, minHeight: 92)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Color.black.opacity(0.08)))
        .liquidGlass(shape: RoundedRectangle(cornerRadius: 24, style: .continuous), material: .ultraThinMaterial)
    }
}

private struct ReferenceCanvas<Content: View>: View {
    let content: (ReplicaMetrics) -> Content

    var body: some View {
        GeometryReader { proxy in
            let metrics = ReplicaMetrics(size: proxy.size)
            ZStack(alignment: .topLeading) {
                content(metrics)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }
}

private struct ReplicaMetrics {
    static let referenceSize = CGSize(width: 1170, height: 2532)

    let size: CGSize
    let xScale: CGFloat
    let yScale: CGFloat

    init(size: CGSize) {
        self.size = size
        xScale = size.width / Self.referenceSize.width
        yScale = size.height / Self.referenceSize.height
    }

    func width(_ value: CGFloat) -> CGFloat {
        value * xScale
    }

    func height(_ value: CGFloat) -> CGFloat {
        value * yScale
    }

    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: x * xScale, y: y * yScale)
    }
}

private struct StatTile: View {
    let title: String
    let value: String
    let tint: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 22, weight: .black, design: .rounded))
            Text(title)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(Color.black.opacity(0.82))
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: 74)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(tint.opacity(0.2))
        )
    }
}

private struct VegitableSpritesThumbnail: View {
    let kind: VegitableSpritesKind
    let size: CGFloat

    var body: some View {
        if let image = BundleAsset.image(named: kind.resourceName, folder: .sprites) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
        } else {
            Circle()
                .fill(kind.fallbackColor)
                .frame(width: size, height: size)
        }
    }
}

import Combine
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    enum Sheet: String, Identifiable {
        case settings
        case themes
        case gameMenu
        case debugUnlock
        case debugLab

        var id: String { rawValue }
    }

    @Published var settings: GameSettings
    @Published var progress: GameProgress
    @Published var session: GameSessionController?
    @Published var activeSheet: Sheet?
    @Published private(set) var debugToolkit: DebugToolkitState

    private let persistence = PersistenceStore.shared
    private let debugToolkitStore = DebugToolkitStore.shared
    private let audioManager = AudioManager.shared
    private let gameCenter = GameCenterManager.shared
    private let hapticsManager = HapticsManager.shared
    private var oceanThemeTapTimestamps: [Date] = []

    private enum DebugUnlock {
        static let pin = "0000"
        static let requiredTapCount = 10
        static let rapidWindow: TimeInterval = 4
    }

    init() {
        settings = persistence.loadSettings()
        progress = persistence.loadProgress()
        debugToolkit = debugToolkitStore.loadState()

        BundleAsset.preloadGameplaySpriteTextures()
        audioManager.apply(settings: settings)
        hapticsManager.apply(settings: settings)
        audioManager.playMusic(for: settings.theme)
        gameCenter.authenticateIfNeeded()
    }

    var hasSavedGame: Bool {
        persistence.loadSnapshot() != nil
    }

    var isDebugUnlocked: Bool {
        debugToolkit.isUnlocked
    }

    var isDebugSessionActive: Bool {
        session?.isDebugSession == true
    }

    func present(_ sheet: Sheet) {
        activeSheet = sheet
    }

    func dismissPresentedSheet() {
        activeSheet = nil
    }

    func updateTheme(_ theme: ThemeStyle) {
        settings.theme = theme
        persistence.saveSettings(settings)
        audioManager.apply(settings: settings)
        hapticsManager.playSelection()
        audioManager.playMusic(for: theme)
        session?.updateTheme(theme)
    }

    func handleThemeSelection(_ theme: ThemeStyle) {
        updateTheme(theme)
        registerHiddenDebugTap(for: theme)
    }

    func updateMusicEnabled(_ enabled: Bool) {
        settings.musicEnabled = enabled
        persistence.saveSettings(settings)
        audioManager.apply(settings: settings)
        hapticsManager.playSelection()
        if enabled {
            audioManager.playMusic(for: settings.theme)
        } else {
            audioManager.stopMusic()
        }
    }

    func updateSoundEnabled(_ enabled: Bool) {
        settings.soundEnabled = enabled
        persistence.saveSettings(settings)
        audioManager.apply(settings: settings)
        hapticsManager.playSelection()
    }

    func updateHapticsEnabled(_ enabled: Bool) {
        settings.hapticsEnabled = enabled
        persistence.saveSettings(settings)
        hapticsManager.apply(settings: settings)
        if enabled {
            hapticsManager.playSelection()
        }
        session?.updateSettings(settings)
    }

    func startNewGame() {
        persistence.clearSnapshot()
        activeSheet = nil
        beginSession(snapshot: nil, debugConfiguration: nil)
    }

    func restartCurrentRun() {
        if session?.isDebugSession == true {
            startDebugGame()
        } else {
            startNewGame()
        }
    }

    func resumeSavedGame() {
        activeSheet = nil
        beginSession(snapshot: persistence.loadSnapshot(), debugConfiguration: nil)
    }

    func startDebugGame() {
        guard debugToolkit.isUnlocked else { return }

        if session?.isDebugSession == false {
            saveActiveSnapshot()
        }

        activeSheet = nil
        beginSession(
            snapshot: nil,
            debugConfiguration: DebugRunConfiguration(preferredDropChoice: debugToolkit.preferredDropChoice)
        )
    }

    func openDebugLab() {
        guard debugToolkit.isUnlocked else { return }
        activeSheet = .debugLab
    }

    func cancelDebugUnlock() {
        activeSheet = .themes
    }

    func submitDebugUnlock(pin: String) -> Bool {
        guard pin == DebugUnlock.pin else { return false }

        debugToolkit.isUnlocked = true
        debugToolkitStore.saveState(debugToolkit)
        hapticsManager.playPowerup()
        activeSheet = .debugLab
        return true
    }

    func updateDebugDropChoice(_ choice: DebugDropChoice) {
        debugToolkit.preferredDropChoice = choice
        debugToolkitStore.saveState(debugToolkit)
        session?.setDebugDropChoice(choice)
    }

    func turnOffDebugMode() {
        activeSheet = nil
        if session?.isDebugSession == true {
            session = nil
        }
    }

    func returnToMenu(clearSnapshot: Bool = false) {
        if clearSnapshot {
            persistence.clearSnapshot()
        } else {
            saveActiveSnapshot()
        }
        activeSheet = nil
        session = nil
    }

    func returnToMenuFromCurrentSession() {
        if session?.isDebugSession == true {
            activeSheet = nil
            session = nil
        } else {
            returnToMenu(clearSnapshot: session?.isGameOver == true)
        }
    }

    func returnToMenuAfterGameOver() {
        if session?.isDebugSession == true {
            activeSheet = nil
            session = nil
        } else {
            returnToMenu(clearSnapshot: true)
        }
    }

    func showLeaderboards() {
        gameCenter.showLeaderboards()
    }

    func showAchievements() {
        gameCenter.showAchievements()
    }

    func useWildSquash() {
        if session?.isDebugSession == true {
            guard session?.enableWildSquash() == true else { return }
            audioManager.playEffect(.tap)
            hapticsManager.playPowerup()
            return
        }

        guard progress.availableSquashes > 0 else { return }
        guard session?.enableWildSquash() == true else { return }

        progress.availableSquashes -= 1
        persistence.saveProgress(progress)
        audioManager.playEffect(.tap)
        hapticsManager.playPowerup()
    }

    func triggerShakeUp() {
        guard session?.triggerShakeUp() == true else { return }
        audioManager.playEffect(.tap)
    }

    func handleScenePhase(_ phase: ScenePhase) {
        session?.handleScenePhase(phase)

        switch phase {
        case .inactive, .background:
            saveActiveSnapshot()
        case .active:
            audioManager.playMusic(for: settings.theme)
        @unknown default:
            break
        }
    }

    private func beginSession(snapshot: GameSnapshot?, debugConfiguration: DebugRunConfiguration?) {
        let controller = GameSessionController(
            settings: settings,
            snapshot: snapshot,
            debugConfiguration: debugConfiguration
        )

        controller.onSquashCreated = { [weak self] in
            self?.awardSquash()
        }

        controller.onGameOver = { [weak self] score, runSquashes, usedWildSquash in
            self?.completeRun(score: score, runSquashes: runSquashes, usedWildSquash: usedWildSquash)
        }

        session = controller
    }

    private func awardSquash() {
        guard session?.isDebugSession != true else { return }

        progress.totalSquashes += 1
        progress.availableSquashes += 1
        persistence.saveProgress(progress)

        gameCenter.reportProgress(
            totalSquashes: progress.totalSquashes,
            highScore: max(progress.highScore, session?.score ?? 0),
            usedWildSquash: session?.usedWildSquash ?? false
        )
    }

    private func completeRun(score: Int, runSquashes: Int, usedWildSquash: Bool) {
        guard session?.isDebugSession != true else { return }

        progress.record(score: score, squashes: runSquashes)
        persistence.saveProgress(progress)
        persistence.clearSnapshot()

        gameCenter.reportProgress(
            totalSquashes: progress.totalSquashes,
            highScore: progress.highScore,
            usedWildSquash: usedWildSquash
        )
    }

    private func saveActiveSnapshot() {
        guard let session, session.isDebugSession == false else { return }
        guard let snapshot = session.makeSnapshot(), session.isGameOver == false else { return }
        persistence.saveSnapshot(snapshot)
    }

    private func registerHiddenDebugTap(for theme: ThemeStyle) {
        guard theme == .ocean else {
            oceanThemeTapTimestamps.removeAll()
            return
        }

        let now = Date()
        oceanThemeTapTimestamps.append(now)
        oceanThemeTapTimestamps.removeAll {
            now.timeIntervalSince($0) > DebugUnlock.rapidWindow
        }

        guard oceanThemeTapTimestamps.count >= DebugUnlock.requiredTapCount else { return }
        oceanThemeTapTimestamps.removeAll()

        activeSheet = debugToolkit.isUnlocked ? .debugLab : .debugUnlock
    }
}

@MainActor
final class GameSessionController: ObservableObject {
    @Published var score = 0
    @Published var runSquashes = 0
    @Published var currentVegitableSpritesKind: VegitableSpritesKind = .tier0
    @Published var didUseShakeUp = false
    @Published var elapsedTime: TimeInterval = 0
    @Published var isGameOver = false
    @Published private(set) var debugDropChoice: DebugDropChoice = .random

    let scene: VegitableSpritesGameScene
    let isDebugSession: Bool
    private var settings: GameSettings

    var usedWildSquash = false

    var onSquashCreated: (() -> Void)?
    var onGameOver: ((Int, Int, Bool) -> Void)?

    init(settings: GameSettings, snapshot: GameSnapshot?, debugConfiguration: DebugRunConfiguration?) {
        self.settings = settings
        isDebugSession = debugConfiguration != nil
        debugDropChoice = debugConfiguration?.preferredDropChoice ?? .random
        score = snapshot?.score ?? 0
        runSquashes = snapshot?.runSquashes ?? 0
        currentVegitableSpritesKind = snapshot?.currentVegitableSprites ?? .tier0
        didUseShakeUp = snapshot?.didUseShakeUp ?? false
        elapsedTime = snapshot?.elapsedTime ?? 0
        usedWildSquash = snapshot?.usedWildSquash ?? false
        scene = VegitableSpritesGameScene(theme: snapshot?.theme ?? settings.theme)
        scene.isHapticsEnabled = settings.hapticsEnabled
        scene.configureDebugMode(debugConfiguration)
        HapticsManager.shared.apply(settings: settings)

        scene.onScoreChanged = { [weak self] newScore in
            self?.score = newScore
        }

        scene.onSquashCountChanged = { [weak self] count in
            guard let self else { return }
            let delta = max(0, count - self.runSquashes)
            self.runSquashes = count
            guard delta > 0 else { return }
            for _ in 0 ..< delta {
                self.onSquashCreated?()
            }
        }

        scene.onCurrentVegitableSpritesChanged = { [weak self] vegitableSprites in
            self?.currentVegitableSpritesKind = vegitableSprites
        }

        scene.onElapsedTimeChanged = { [weak self] elapsed in
            self?.elapsedTime = elapsed
        }

        scene.onGameOver = { [weak self] finalScore, squashes in
            guard let self else { return }
            self.isGameOver = true
            self.onGameOver?(finalScore, squashes, self.usedWildSquash)
        }

        scene.load(snapshot: snapshot)
    }

    func updateTheme(_ theme: ThemeStyle) {
        settings.theme = theme
        scene.applyTheme(theme)
    }

    func updateSettings(_ settings: GameSettings) {
        self.settings = settings
        scene.isHapticsEnabled = settings.hapticsEnabled
        HapticsManager.shared.apply(settings: settings)
    }

    func enableWildSquash() -> Bool {
        let success = scene.enableWildSquash()
        if success {
            usedWildSquash = true
        }
        return success
    }

    func triggerShakeUp() -> Bool {
        guard !didUseShakeUp else { return false }
        guard scene.triggerShakeUp() else { return false }
        didUseShakeUp = true
        return true
    }

    func setDebugDropChoice(_ choice: DebugDropChoice) {
        guard isDebugSession else { return }
        debugDropChoice = choice
        scene.setDebugDropChoice(choice)
    }

    func handleScenePhase(_ phase: ScenePhase) {
        _ = phase
    }

    func makeSnapshot() -> GameSnapshot? {
        guard var snapshot = scene.makeSnapshot() else { return nil }
        snapshot.usedWildSquash = usedWildSquash
        snapshot.didUseShakeUp = didUseShakeUp
        return snapshot
    }
}

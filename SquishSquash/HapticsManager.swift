import UIKit

@MainActor
final class HapticsManager {
    static let shared = HapticsManager()

    private var isEnabled = true
    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let softImpact = UIImpactFeedbackGenerator(style: .soft)
    private let rigidImpact = UIImpactFeedbackGenerator(style: .rigid)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let notification = UINotificationFeedbackGenerator()
    private let selection = UISelectionFeedbackGenerator()

    private init() {}

    func apply(settings: GameSettings) {
        isEnabled = settings.hapticsEnabled
        guard isEnabled else { return }
        prepareGenerators()
    }

    func playSelection() {
        guard isEnabled else { return }
        selection.selectionChanged()
        selection.prepare()
    }

    func playTap() {
        guard isEnabled else { return }
        lightImpact.impactOccurred(intensity: 0.72)
        lightImpact.prepare()
    }

    func playMerge(isSquash: Bool) {
        guard isEnabled else { return }

        if isSquash {
            rigidImpact.impactOccurred(intensity: 1.0)
            rigidImpact.prepare()
        } else {
            softImpact.impactOccurred(intensity: 0.92)
            softImpact.prepare()
        }
    }

    func playShake() {
        guard isEnabled else { return }
        mediumImpact.impactOccurred(intensity: 1.0)
        mediumImpact.prepare()
    }

    func playGameOver() {
        guard isEnabled else { return }
        notification.notificationOccurred(.warning)
        notification.prepare()
    }

    func playPowerup() {
        guard isEnabled else { return }
        notification.notificationOccurred(.success)
        notification.prepare()
    }

    private func prepareGenerators() {
        lightImpact.prepare()
        softImpact.prepare()
        rigidImpact.prepare()
        mediumImpact.prepare()
        notification.prepare()
        selection.prepare()
    }
}

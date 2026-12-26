import Combine
import GameKit
import UIKit

@MainActor
final class GameCenterManager: NSObject, ObservableObject, GKGameCenterControllerDelegate {
    static let shared = GameCenterManager()

    @Published private(set) var isAuthenticated = false

    private let isGameCenterAvailable: Bool
    private var hasConfiguredAuthentication = false

    private let squashAchievements: [(threshold: Int, id: String)] = [
        (1, "squash_1"),
        (10, "squash_10"),
        (50, "squash_50"),
        (100, "squash_100"),
        (500, "squash_500"),
        (1_000, "squash_1k"),
        (2_000, "squash_2k"),
        (5_000, "squash_5k"),
        (10_000, "squash_10k")
    ]

    private let scoreAchievements: [(threshold: Int, id: String)] = [
        (100, "score_100"),
        (500, "score_500"),
        (1_000, "score_1k"),
        (5_000, "score_5k"),
        (10_000, "score_10k"),
        (100_000, "score_100k"),
        (500_000, "score_500k"),
        (1_000_000, "score_1m")
    ]

    private override init() {
        #if targetEnvironment(simulator)
            isGameCenterAvailable = false
        #else
            isGameCenterAvailable = true
        #endif

        super.init()

        refreshAuthenticationState()
    }

    func authenticateIfNeeded() {
        guard isGameCenterAvailable else {
            refreshAuthenticationState()
            return
        }

        guard !hasConfiguredAuthentication else {
            refreshAuthenticationState()
            return
        }

        hasConfiguredAuthentication = true
        GKLocalPlayer.local.authenticateHandler = { [weak self] controller, _ in
            if let controller, let topController = Self.topViewController() {
                topController.present(controller, animated: true)
            }

            Task { @MainActor in
                self?.refreshAuthenticationState()
            }
        }
    }

    func showLeaderboards() {
        guard isGameCenterAvailable else { return }

        if GKLocalPlayer.local.isAuthenticated {
            presentGameCenter(state: .leaderboards)
        } else {
            authenticateIfNeeded()
        }
    }

    func showAchievements() {
        guard isGameCenterAvailable else { return }

        if GKLocalPlayer.local.isAuthenticated {
            presentGameCenter(state: .achievements)
        } else {
            authenticateIfNeeded()
        }
    }

    func reportProgress(totalSquashes: Int, highScore: Int, usedWildSquash: Bool) {
        guard isGameCenterAvailable, GKLocalPlayer.local.isAuthenticated else { return }

        var achievements: [GKAchievement] = []

        for achievement in squashAchievements where totalSquashes >= achievement.threshold {
            let item = GKAchievement(identifier: achievement.id)
            item.percentComplete = 100
            item.showsCompletionBanner = true
            achievements.append(item)
        }

        for achievement in scoreAchievements where highScore >= achievement.threshold {
            let item = GKAchievement(identifier: achievement.id)
            item.percentComplete = 100
            item.showsCompletionBanner = true
            achievements.append(item)
        }

        if usedWildSquash {
            let wildSquash = GKAchievement(identifier: "squish_wild_1")
            wildSquash.percentComplete = 100
            wildSquash.showsCompletionBanner = true
            achievements.append(wildSquash)
        }

        guard !achievements.isEmpty else { return }
        GKAchievement.report(achievements, withCompletionHandler: nil)
    }

    private func refreshAuthenticationState() {
        isAuthenticated = isGameCenterAvailable && GKLocalPlayer.local.isAuthenticated
        GKAccessPoint.shared.isActive = false
    }

    private func presentGameCenter(state: GKGameCenterViewControllerState) {
        guard let topController = Self.topViewController() else { return }

        let controller = GKGameCenterViewController(state: state)
        controller.gameCenterDelegate = self
        topController.present(controller, animated: true)
    }

    func gameCenterViewControllerDidFinish(_ gameCenterViewController: GKGameCenterViewController) {
        gameCenterViewController.dismiss(animated: true)
    }

    @MainActor
    private static func topViewController(from controller: UIViewController? = nil) -> UIViewController? {
        let rootController = controller ?? UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first(where: { $0.isKeyWindow })?
            .rootViewController

        if let navigationController = rootController as? UINavigationController {
            return topViewController(from: navigationController.visibleViewController)
        }

        if let tabController = rootController as? UITabBarController {
            return topViewController(from: tabController.selectedViewController)
        }

        if let presented = rootController?.presentedViewController {
            return topViewController(from: presented)
        }

        return rootController
    }
}

import SwiftUI

enum VegitableSpritesKind: String, CaseIterable, Codable, Identifiable {
    case tier0
    case tier1
    case tier2
    case tier3
    case tier4
    case tier5
    case tier6
    case tier7
    case tier8
    case tier9
    case tier10
    case tierWild

    // Keep the opener heavily biased toward smaller vegetables so advanced
    // pieces show up as occasional variance instead of frequent early drops.
    static let spawnPool: [VegitableSpritesKind] = [
        .tier0, .tier0, .tier0, .tier0, .tier0, .tier0, .tier0, .tier0, .tier0,
        .tier1, .tier1, .tier1, .tier1, .tier1, .tier1,
        .tier2, .tier2, .tier2,
        .tier3, .tier3,
        .tier4,
        
    ]

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .tier0: return "Mushroom"
        case .tier1: return "Broccoli"
        case .tier2: return "Cauliflower"
        case .tier3: return "Beet"
        case .tier4: return "Sweet Potato"
        case .tier5: return "Red Tomato"
        case .tier6: return "Pepper"
        case .tier7: return "Onion"
        case .tier8: return "Cabbage"
        case .tier9: return "Pumpkin"
        case .tier10: return "Squash"
        case .tierWild: return "Wild Squash"
        }
    }

    var resourceName: String {
        switch self {
        case .tier0: return "tier0.png"
        case .tier1: return "tier1.png"
        case .tier2: return "tier2.png"
        case .tier3: return "tier3.png"
        case .tier4: return "tier4.png"
        case .tier5: return "tier5.png"
        case .tier6: return "tier6.png"
        case .tier7: return "tier7.png"
        case .tier8: return "tier8.png"
        case .tier9: return "tier9.png"
        case .tier10: return "tier10.png"
        case .tierWild: return "wildsquash.png"
        }
    }

    var tierIndex: Int {
        switch self {
        case .tier0: return 0
        case .tier1: return 1
        case .tier2: return 2
        case .tier3: return 3
        case .tier4: return 4
        case .tier5: return 5
        case .tier6: return 6
        case .tier7: return 7
        case .tier8: return 8
        case .tier9: return 9
        case .tier10: return 10
        case .tierWild: return 4
        }
    }

    private var sizeRatio: CGFloat {
        switch self {
        case .tier0: return 0.052810  // 0.0507798104 × 1.04
        case .tier1: return 0.070497  // 0.067785443 × 1.04
        case .tier2: return 0.098628
        case .tier3: return 0.115440
        case .tier4: return 0.119026  // 0.114448554 × 1.04
        case .tier5: return 0.127656  // 0.122746613 × 1.04
        case .tier6: return 0.142159
        case .tier7: return 0.190532
        case .tier8: return 0.214068
        case .tier9: return 0.239846
        case .tier10: return 0.267866
        case .tierWild: return 0.124406
        }
    }

    func diameter(forSceneHeight sceneHeight: CGFloat) -> CGFloat {
        sceneHeight * sizeRatio
    }

    func radius(forSceneHeight sceneHeight: CGFloat) -> CGFloat {
        diameter(forSceneHeight: sceneHeight) / 2
    }

    var densityMultiplier: CGFloat {
        switch self {
        case .tier0: return 0.95
        case .tier1: return 1.0
        case .tier2: return 1.03
        case .tier3: return 1.05
        case .tier4: return 1.08
        case .tier5: return 1.12
        case .tier6: return 1.15
        case .tier7: return 1.18
        case .tier8: return 1.24
        case .tier9: return 1.30
        case .tier10: return 1.36
        case .tierWild: return 0.88
        }
    }

    var mergeScore: Int {
        switch self {
        case .tier0: return 4
        case .tier1: return 9
        case .tier2: return 15
        case .tier3: return 22
        case .tier4: return 30
        case .tier5: return 39
        case .tier6: return 49
        case .tier7: return 60
        case .tier8: return 72
        case .tier9: return 85
        case .tier10: return 99
        case .tierWild: return 0
        }
    }

    var mergeSuccessor: VegitableSpritesKind? {
        switch self {
        case .tier0: return .tier1
        case .tier1: return .tier2
        case .tier2: return .tier3
        case .tier3: return .tier4
        case .tier4: return .tier5
        case .tier5: return .tier6
        case .tier6: return .tier7
        case .tier7: return .tier8
        case .tier8: return .tier9
        case .tier9: return .tier10
        case .tier10, .tierWild: return nil
        }
    }

    var fallbackColor: Color {
        switch self {
        case .tier0: return Color(red: 0.82, green: 0.76, blue: 0.66)
        case .tier1: return Color(red: 0.29, green: 0.61, blue: 0.28)
        case .tier2: return Color(red: 0.89, green: 0.84, blue: 0.66)
        case .tier3: return Color(red: 0.56, green: 0.14, blue: 0.22)
        case .tier4: return Color(red: 0.73, green: 0.44, blue: 0.17)
        case .tier5: return Color(red: 0.84, green: 0.18, blue: 0.20)
        case .tier6: return Color(red: 0.90, green: 0.28, blue: 0.15)
        case .tier7: return Color(red: 0.86, green: 0.79, blue: 0.55)
        case .tier8: return Color(red: 0.48, green: 0.72, blue: 0.41)
        case .tier9: return Color(red: 0.88, green: 0.48, blue: 0.17)
        case .tier10: return Color(red: 0.82, green: 0.67, blue: 0.18)
        case .tierWild: return Color(red: 0.20, green: 0.74, blue: 0.58)
        }
    }
}

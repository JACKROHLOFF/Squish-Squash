import Foundation

enum DebugDropChoice: String, CaseIterable, Codable, Identifiable {
    case random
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

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .random:
            return "Random"
        case .tier0:
            return VegitableSpritesKind.tier0.displayName
        case .tier1:
            return VegitableSpritesKind.tier1.displayName
        case .tier2:
            return VegitableSpritesKind.tier2.displayName
        case .tier3:
            return VegitableSpritesKind.tier3.displayName
        case .tier4:
            return VegitableSpritesKind.tier4.displayName
        case .tier5:
            return VegitableSpritesKind.tier5.displayName
        case .tier6:
            return VegitableSpritesKind.tier6.displayName
        case .tier7:
            return VegitableSpritesKind.tier7.displayName
        case .tier8:
            return VegitableSpritesKind.tier8.displayName
        case .tier9:
            return VegitableSpritesKind.tier9.displayName
        case .tier10:
            return VegitableSpritesKind.tier10.displayName
        case .tierWild:
            return VegitableSpritesKind.tierWild.displayName
        }
    }

    var vegitableKind: VegitableSpritesKind? {
        switch self {
        case .random:
            return nil
        case .tier0:
            return .tier0
        case .tier1:
            return .tier1
        case .tier2:
            return .tier2
        case .tier3:
            return .tier3
        case .tier4:
            return .tier4
        case .tier5:
            return .tier5
        case .tier6:
            return .tier6
        case .tier7:
            return .tier7
        case .tier8:
            return .tier8
        case .tier9:
            return .tier9
        case .tier10:
            return .tier10
        case .tierWild:
            return .tierWild
        }
    }
}

struct DebugRunConfiguration {
    var preferredDropChoice: DebugDropChoice
}

#if DEBUG
struct DebugToolkitState: Codable {
    var isUnlocked = false
    var preferredDropChoice: DebugDropChoice = .random
}

final class DebugToolkitStore {
    static let shared = DebugToolkitStore()

    private let defaults = UserDefaults.standard
    private let key = "squish_squash.debug_toolkit"

    private init() {}

    func loadState() -> DebugToolkitState {
        guard let data = defaults.data(forKey: key) else { return DebugToolkitState() }
        return (try? JSONDecoder().decode(DebugToolkitState.self, from: data)) ?? DebugToolkitState()
    }

    func saveState(_ state: DebugToolkitState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        defaults.set(data, forKey: key)
    }
}
#endif

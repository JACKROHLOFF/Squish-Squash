import SpriteKit
import SwiftUI

enum ThemeStyle: String, CaseIterable, Codable, Identifiable {
    case nocturne
    case harvest
    case ocean

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .nocturne:
            return "Night Drift"
        case .harvest:
            return "Harvest"
        case .ocean:
            return "Ocean"
        }
    }

    var description: String {
        switch self {
        case .nocturne:
            return "A darker city-night look with cooler contrast and deeper shadows."
        case .harvest:
            return "Warm autumn tones with rich oranges and deep reds."
        case .ocean:
            return "Cool aquatic blues and teals with a deep-sea atmosphere."
        }
    }

    var previewResource: String {
        switch self {
        case .nocturne:
            return "theme_nocturne"
        case .harvest:
            return "theme_harvest"
        case .ocean:
            return "theme_ocean"
        }
    }

    var musicResource: String {
        switch self {
        case .nocturne:
            return "bgm_nocturne"
        case .harvest:
            return "bgm_classic"
        case .ocean:
            return "bgm_nocturne"
        }
    }

    var gameplayBackdropResource: String {
        switch self {
        case .nocturne:
            return "bg_gameplay_nocturne"
        case .harvest:
            return "bg_gameplay_harvest"
        case .ocean:
            return "bg_gameplay_ocean"
        }
    }

    var menuBackdropResource: String {
        switch self {
        case .nocturne:
            return "bg_menu_nocturne"
        case .harvest:
            return "bg_menu_harvest"
        case .ocean:
            return "bg_menu_ocean"
        }
    }

    // MARK: - Vibrant Colors

    var accent: Color {
        switch self {
        case .nocturne:
            return Color(red: 0.31, green: 0.58, blue: 0.96)
        case .harvest:
            return Color(red: 0.92, green: 0.42, blue: 0.14)
        case .ocean:
            return Color(red: 0.08, green: 0.78, blue: 0.72)
        }
    }

    var menuGradient: [Color] {
        switch self {
        case .nocturne:
            return [
                Color(red: 0.11, green: 0.17, blue: 0.34),
                Color(red: 0.36, green: 0.42, blue: 0.84)
            ]
        case .harvest:
            return [
                Color(red: 0.72, green: 0.28, blue: 0.08),
                Color(red: 0.45, green: 0.12, blue: 0.05)
            ]
        case .ocean:
            return [
                Color(red: 0.04, green: 0.22, blue: 0.42),
                Color(red: 0.06, green: 0.44, blue: 0.52)
            ]
        }
    }

    /// Nine palette stops for `MeshGradient` (3×3).
    var meshGradientColors: [Color] {
        switch self {
        case .nocturne:
            return [
                Color(red: 0.08, green: 0.12, blue: 0.28),
                Color(red: 0.14, green: 0.22, blue: 0.44),
                Color(red: 0.22, green: 0.30, blue: 0.62),
                Color(red: 0.12, green: 0.18, blue: 0.38),
                Color(red: 0.24, green: 0.32, blue: 0.72),
                Color(red: 0.32, green: 0.40, blue: 0.88),
                Color(red: 0.18, green: 0.24, blue: 0.52),
                Color(red: 0.28, green: 0.36, blue: 0.78),
                Color(red: 0.20, green: 0.28, blue: 0.68)
            ]
        case .harvest:
            return [
                Color(red: 0.62, green: 0.22, blue: 0.06),
                Color(red: 0.72, green: 0.30, blue: 0.10),
                Color(red: 0.55, green: 0.18, blue: 0.05),
                Color(red: 0.48, green: 0.14, blue: 0.05),
                Color(red: 0.68, green: 0.28, blue: 0.09),
                Color(red: 0.85, green: 0.38, blue: 0.12),
                Color(red: 0.40, green: 0.10, blue: 0.04),
                Color(red: 0.58, green: 0.20, blue: 0.07),
                Color(red: 0.50, green: 0.16, blue: 0.06)
            ]
        case .ocean:
            return [
                Color(red: 0.03, green: 0.16, blue: 0.34),
                Color(red: 0.05, green: 0.24, blue: 0.44),
                Color(red: 0.04, green: 0.20, blue: 0.40),
                Color(red: 0.04, green: 0.30, blue: 0.48),
                Color(red: 0.06, green: 0.42, blue: 0.54),
                Color(red: 0.10, green: 0.52, blue: 0.58),
                Color(red: 0.05, green: 0.36, blue: 0.50),
                Color(red: 0.08, green: 0.48, blue: 0.56),
                Color(red: 0.06, green: 0.40, blue: 0.52)
            ]
        }
    }

    /// Tint color overlaid on glass panels to give each theme its own color personality
    var glassTint: Color {
        switch self {
        case .nocturne:
            return Color(red: 0.40, green: 0.52, blue: 0.95)
        case .harvest:
            return Color(red: 0.88, green: 0.48, blue: 0.18)
        case .ocean:
            return Color(red: 0.12, green: 0.72, blue: 0.68)
        }
    }

    var modalButtonBackdrop: Color {
        Color.black.opacity(0.28)
    }

    var boardFillColor: SKColor {
        switch self {
        case .nocturne:
            return SKColor(red: 0.16, green: 0.18, blue: 0.32, alpha: 0.82)
        case .harvest:
            return SKColor(red: 0.44, green: 0.22, blue: 0.10, alpha: 1)
        case .ocean:
            return SKColor(red: 0.06, green: 0.18, blue: 0.28, alpha: 1)
        }
    }

    var boardStrokeColor: SKColor {
        switch self {
        case .nocturne:
            return SKColor(red: 0.64, green: 0.69, blue: 1.0, alpha: 0.25)
        case .harvest:
            return SKColor(red: 0.74, green: 0.36, blue: 0.12, alpha: 0.40)
        case .ocean:
            return SKColor(red: 0.14, green: 0.56, blue: 0.68, alpha: 0.30)
        }
    }

    var groundColor: SKColor {
        switch self {
        case .nocturne:
            return SKColor(red: 0.08, green: 0.09, blue: 0.14, alpha: 1)
        case .harvest:
            return SKColor(red: 0.32, green: 0.16, blue: 0.06, alpha: 1)
        case .ocean:
            return SKColor(red: 0.03, green: 0.10, blue: 0.18, alpha: 1)
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        switch raw {
        case "nocturne":
            self = .nocturne
        case "harvest":
            self = .harvest
        case "ocean":
            self = .ocean
        case "classic":
            self = .nocturne
        default:
            self = .nocturne
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

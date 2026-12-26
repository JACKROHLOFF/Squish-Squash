import SwiftUI

/// Subtle animated depth layer for menu/game SwiftUI surfaces so frosted UI reads clearly.
struct ThemeAnimatedMeshBackground: View {
    let theme: ThemeStyle

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: false)) { timeline in
            let t = CGFloat(timeline.date.timeIntervalSinceReferenceDate)
            mesh(for: theme, time: t)
        }
    }

    @ViewBuilder
    private func mesh(for theme: ThemeStyle, time: CGFloat) -> some View {
        let drift = sin(time * 0.35) * 0.04
        let drift2 = cos(time * 0.28) * 0.035
        // MeshGradient expects normalized positions; values outside 0...1 can produce white blow-out artifacts.
        let raw: [SIMD2<Float>] = [
            SIMD2(Float(0 + drift2), Float(0 + drift)),
            SIMD2(Float(0.5 + drift * 0.5), Float(-0.02 + drift2)),
            SIMD2(Float(1 - drift2), Float(0 - drift)),
            SIMD2(Float(-0.02 + drift), Float(0.5)),
            SIMD2(Float(0.5 + sin(time * 0.22) * 0.06), Float(0.5 + cos(time * 0.19) * 0.05)),
            SIMD2(Float(1.02 - drift), Float(0.48 - drift2)),
            SIMD2(Float(0 - drift2), Float(1)),
            SIMD2(Float(0.48 + drift2), Float(1.02 + drift * 0.3)),
            SIMD2(Float(1 + drift), Float(1 - drift2))
        ]
        let points = raw.map {
            SIMD2(
                min(1, max(0, $0.x)),
                min(1, max(0, $0.y))
            )
        }

        MeshGradient(width: 3, height: 3, points: points, colors: theme.meshGradientColors)
    }
}

struct ThemeRadialGlowOverlay: View {
    let theme: ThemeStyle

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 24, paused: false)) { timeline in
            let t = CGFloat(timeline.date.timeIntervalSinceReferenceDate)
            let ax = 0.2 + sin(t * 0.31) * 0.12
            let ay = 0.25 + cos(t * 0.27) * 0.1
            let bx = 0.78 + cos(t * 0.24) * 0.1
            let by = 0.72 + sin(t * 0.29) * 0.08

            ZStack {
                RadialGradient(
                    colors: [theme.accent.opacity(0.38), theme.accent.opacity(0.08), .clear],
                    center: UnitPoint(x: ax, y: ay),
                    startRadius: 20,
                    endRadius: 420
                )
                RadialGradient(
                    colors: [Color.white.opacity(0.22), Color.white.opacity(0.06), .clear],
                    center: UnitPoint(x: bx, y: by),
                    startRadius: 30,
                    endRadius: 380
                )
            }
        }
    }
}

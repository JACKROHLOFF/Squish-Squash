import SwiftUI

struct LiquidGlassModifier<S: Shape>: ViewModifier {
    var shape: S
    var material: Material = .ultraThinMaterial
    var lightDirection: UnitPoint = .topLeading
    var shadowRadius: CGFloat = 15
    var shadowColor: Color = .black.opacity(0.15)

    func body(content: Content) -> some View {
        content
            .background(material)
            .clipShape(shape)
            .overlay(
                shape.stroke(
                    LinearGradient(
                        colors: [.white.opacity(0.6), .clear, .white.opacity(0.2)],
                        startPoint: lightDirection,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.5
                )
            )
            .shadow(color: shadowColor, radius: shadowRadius, x: 0, y: 8)
    }
}

extension View {
    func liquidGlass<S: Shape>(
        shape: S,
        material: Material = .ultraThinMaterial
    ) -> some View {
        modifier(LiquidGlassModifier(shape: shape, material: material))
    }
}

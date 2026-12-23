import SwiftUI

/// Readable smoked iOS Liquid Glass background that NEVER blocks touches on buttons inside it.
struct SmokedLiquidGlass: ViewModifier {
    enum ShapeKind {
        case capsule
        case circle
        case roundedRect(CGFloat)
    }

    let shape: ShapeKind

    func body(content: Content) -> some View {
        content
            .environment(\.colorScheme, .dark)
            .background {
                glassBackground
                    .allowsHitTesting(false)
            }
    }

    @ViewBuilder
    private var glassBackground: some View {
        switch shape {
        case .capsule:
            if #available(iOS 26.0, *) {
                Capsule()
                    .fill(Color.black.opacity(0.46))
                    .glassEffect(.regular, in: .capsule)
            } else {
                Capsule()
                    .fill(.ultraThinMaterial)
                    .overlay(Capsule().fill(Color.black.opacity(0.42)))
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [.white.opacity(0.24), .clear],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 0.6
                            )
                    )
                    .shadow(color: .black.opacity(0.28), radius: 14, y: 6)
            }
        case .circle:
            if #available(iOS 26.0, *) {
                Circle()
                    .fill(Color.black.opacity(0.46))
                    .glassEffect(.regular, in: .circle)
            } else {
                Circle()
                    .fill(.ultraThinMaterial)
                    .overlay(Circle().fill(Color.black.opacity(0.42)))
                    .overlay(
                        Circle()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [.white.opacity(0.24), .clear],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 0.6
                            )
                    )
                    .shadow(color: .black.opacity(0.28), radius: 10, y: 4)
            }
        case .roundedRect(let r):
            if #available(iOS 26.0, *) {
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .fill(Color.black.opacity(0.56))
                    .glassEffect(.regular, in: .rect(cornerRadius: r))
            } else {
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(RoundedRectangle(cornerRadius: r, style: .continuous).fill(Color.black.opacity(0.50)))
                    .overlay(
                        RoundedRectangle(cornerRadius: r, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [.white.opacity(0.22), .clear],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 0.6
                            )
                    )
                    .shadow(color: .black.opacity(0.30), radius: 16, y: 6)
            }
        }
    }
}

extension View {
    func liquidGlassCapsule() -> some View {
        modifier(SmokedLiquidGlass(shape: .capsule))
    }

    func liquidGlassCircle() -> some View {
        modifier(SmokedLiquidGlass(shape: .circle))
    }

    func liquidGlassCard(cornerRadius: CGFloat = 22) -> some View {
        modifier(SmokedLiquidGlass(shape: .roundedRect(cornerRadius)))
    }
}

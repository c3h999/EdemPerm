import SwiftUI

struct TrueLiquidGlass: ViewModifier {
    var isCircle: Bool = false
    var cornerRadius: CGFloat? = nil
    var interactive: Bool = true

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            if isCircle {
                content.glassEffect(interactive ? .clear.interactive() : .clear, in: .circle)
            } else if let r = cornerRadius {
                content.glassEffect(interactive ? .clear.interactive() : .clear, in: .rect(cornerRadius: r))
            } else {
                content.glassEffect(interactive ? .clear.interactive() : .clear, in: .capsule)
            }
        } else {
            if isCircle {
                content
                    .background(.ultraThinMaterial, in: Circle())
                    .shadow(color: .black.opacity(0.14), radius: 8, y: 3)
            } else if let r = cornerRadius {
                content
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: r, style: .continuous))
                    .shadow(color: .black.opacity(0.16), radius: 12, y: 5)
            } else {
                content
                    .background(.ultraThinMaterial, in: Capsule())
                    .shadow(color: .black.opacity(0.14), radius: 10, y: 4)
            }
        }
    }
}

extension View {
    func liquidGlassCapsule(interactive: Bool = true) -> some View {
        modifier(TrueLiquidGlass(isCircle: false, cornerRadius: nil, interactive: interactive))
    }

    func liquidGlassCircle(interactive: Bool = true) -> some View {
        modifier(TrueLiquidGlass(isCircle: true, cornerRadius: nil, interactive: interactive))
    }

    func liquidGlassCard(cornerRadius: CGFloat = 22) -> some View {
        modifier(TrueLiquidGlass(isCircle: false, cornerRadius: cornerRadius, interactive: false))
    }
}

import SwiftUI

/// Readable smoked iOS 26 Liquid Glass background matching the reference (cool dark navy glass + crisp rim)
/// that NEVER blocks touches on controls inside it.
struct SmokedLiquidGlass: ViewModifier {
    enum ShapeKind {
        case capsule
        case circle
        case roundedRect(CGFloat)
    }

    let shape: ShapeKind

    private let coolNavyFill = Color(red: 0.08, green: 0.09, blue: 0.12).opacity(0.55)

    private var rimGradient: LinearGradient {
        LinearGradient(
            colors: [.white.opacity(0.26), .white.opacity(0.05)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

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
                    .fill(coolNavyFill)
                    .glassEffect(.regular, in: .capsule)
                    .overlay(Capsule().strokeBorder(rimGradient, lineWidth: 0.8))
                    .shadow(color: .black.opacity(0.30), radius: 14, y: 6)
            } else {
                Capsule()
                    .fill(.ultraThinMaterial)
                    .overlay(Capsule().fill(coolNavyFill))
                    .overlay(Capsule().strokeBorder(rimGradient, lineWidth: 0.8))
                    .shadow(color: .black.opacity(0.30), radius: 14, y: 6)
            }
        case .circle:
            if #available(iOS 26.0, *) {
                Circle()
                    .fill(coolNavyFill)
                    .glassEffect(.regular, in: .circle)
                    .overlay(Circle().strokeBorder(rimGradient, lineWidth: 0.8))
                    .shadow(color: .black.opacity(0.30), radius: 14, y: 6)
            } else {
                Circle()
                    .fill(.ultraThinMaterial)
                    .overlay(Circle().fill(coolNavyFill))
                    .overlay(Circle().strokeBorder(rimGradient, lineWidth: 0.8))
                    .shadow(color: .black.opacity(0.30), radius: 14, y: 6)
            }
        case .roundedRect(let r):
            if #available(iOS 26.0, *) {
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .fill(coolNavyFill)
                    .glassEffect(.regular, in: .rect(cornerRadius: r))
                    .overlay(RoundedRectangle(cornerRadius: r, style: .continuous).strokeBorder(rimGradient, lineWidth: 0.8))
                    .shadow(color: .black.opacity(0.30), radius: 14, y: 6)
            } else {
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(RoundedRectangle(cornerRadius: r, style: .continuous).fill(coolNavyFill))
                    .overlay(RoundedRectangle(cornerRadius: r, style: .continuous).strokeBorder(rimGradient, lineWidth: 0.8))
                    .shadow(color: .black.opacity(0.30), radius: 14, y: 6)
            }
        }
    }
}

/// Theme-adaptive glass panel for content cards (Schedule, etc.) that respects Light & Dark themes.
struct AdaptiveLiquidGlassPanel: ViewModifier {
    let cornerRadius: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    private var tintFill: Color {
        colorScheme == .dark ? Color.black.opacity(0.28) : Color.white.opacity(0.35)
    }

    private var rimGradient: LinearGradient {
        if colorScheme == .dark {
            LinearGradient(colors: [.white.opacity(0.22), .white.opacity(0.04)], startPoint: .top, endPoint: .bottom)
        } else {
            LinearGradient(colors: [.white.opacity(0.80), .white.opacity(0.20)], startPoint: .top, endPoint: .bottom)
        }
    }

    func body(content: Content) -> some View {
        content
            .background {
                panelBackground
                    .allowsHitTesting(false)
            }
    }

    @ViewBuilder
    private var panelBackground: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(iOS 26.0, *) {
            shape
                .fill(tintFill)
                .glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
                .overlay(shape.strokeBorder(rimGradient, lineWidth: 0.8))
                .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
        } else {
            shape
                .fill(.ultraThinMaterial)
                .overlay(shape.fill(tintFill))
                .overlay(shape.strokeBorder(rimGradient, lineWidth: 0.8))
                .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
        }
    }
}

/// Subtle, calm animated Perm-branded ambient glow behind Schedule and Settings.
struct AppGlassBackground: View {
    private let permRed = Color(red: 0.89, green: 0.118, blue: 0.141)
    private let permBlue = Color(red: 0.15, green: 0.39, blue: 0.92)

    @State private var drift = false

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground)

            Circle()
                .fill(permRed.opacity(0.20))
                .frame(width: 380, height: 380)
                .blur(radius: 100)
                .offset(
                    x: drift ? -75 : -155,
                    y: drift ? -190 : -270
                )

            Circle()
                .fill(permBlue.opacity(0.16))
                .frame(width: 360, height: 360)
                .blur(radius: 100)
                .offset(
                    x: drift ? 95 : 170,
                    y: drift ? 160 : 240
                )
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.easeInOut(duration: 14.0).repeatForever(autoreverses: true)) {
                drift = true
            }
        }
    }
}

/// Translucent row background for insetGrouped Settings List sections.
struct GlassRowBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Rectangle()
            .fill(.ultraThinMaterial)
            .overlay(
                Rectangle()
                    .fill(colorScheme == .dark ? Color.black.opacity(0.28) : Color.white.opacity(0.35))
            )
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

    func liquidGlassPanel(cornerRadius: CGFloat = 20) -> some View {
        modifier(AdaptiveLiquidGlassPanel(cornerRadius: cornerRadius))
    }
}

import SwiftUI

/// Compact 3D isometric Perm bus stop shelter (no road sign) — sized cleanly for the map.
struct PermBusStop3DView: View {
    let isSelected: Bool

    private let permRed = Color(red: 0.89, green: 0.118, blue: 0.141)

    var body: some View {
        let size: CGFloat = isSelected ? 30 : 22

        ZStack {
            // Subtle ground shadow
            Ellipse()
                .fill(Color.black.opacity(0.42))
                .frame(width: size * 0.96, height: size * 0.28)
                .offset(y: size * 0.36)

            Canvas { ctx, canvasSize in
                let w = canvasSize.width
                let h = canvasSize.height

                // Back glass wall (isometric)
                var glass = Path()
                glass.move(to: CGPoint(x: w * 0.16, y: h * 0.34))
                glass.addLine(to: CGPoint(x: w * 0.80, y: h * 0.20))
                glass.addLine(to: CGPoint(x: w * 0.80, y: h * 0.78))
                glass.addLine(to: CGPoint(x: w * 0.16, y: h * 0.90))
                glass.closeSubpath()

                ctx.fill(
                    glass,
                    with: .linearGradient(
                        Gradient(colors: [Color(red: 0.65, green: 0.85, blue: 1.0).opacity(0.75), Color(red: 0.35, green: 0.55, blue: 0.76).opacity(0.55)]),
                        startPoint: CGPoint(x: w * 0.16, y: h * 0.20),
                        endPoint: CGPoint(x: w * 0.80, y: h * 0.90)
                    )
                )
                ctx.stroke(glass, with: .color(Color(red: 0.18, green: 0.22, blue: 0.28)), lineWidth: 1.3)

                // Wooden bench inside shelter
                var bench = Path()
                bench.move(to: CGPoint(x: w * 0.24, y: h * 0.72))
                bench.addLine(to: CGPoint(x: w * 0.72, y: h * 0.62))
                bench.addLine(to: CGPoint(x: w * 0.77, y: h * 0.67))
                bench.addLine(to: CGPoint(x: w * 0.29, y: h * 0.77))
                bench.closeSubpath()
                ctx.fill(bench, with: .color(Color(red: 0.86, green: 0.56, blue: 0.28)))

                // Dark metallic pillars
                var pillars = Path()
                pillars.move(to: CGPoint(x: w * 0.16, y: h * 0.33))
                pillars.addLine(to: CGPoint(x: w * 0.16, y: h * 0.90))
                pillars.move(to: CGPoint(x: w * 0.48, y: h * 0.27))
                pillars.addLine(to: CGPoint(x: w * 0.48, y: h * 0.84))
                pillars.move(to: CGPoint(x: w * 0.80, y: h * 0.20))
                pillars.addLine(to: CGPoint(x: w * 0.80, y: h * 0.78))
                ctx.stroke(pillars, with: .color(Color(red: 0.16, green: 0.20, blue: 0.26)), lineWidth: 1.6)

                // 3D Charcoal roof top
                var roofTop = Path()
                roofTop.move(to: CGPoint(x: w * 0.06, y: h * 0.29))
                roofTop.addLine(to: CGPoint(x: w * 0.78, y: h * 0.12))
                roofTop.addLine(to: CGPoint(x: w * 0.94, y: h * 0.22))
                roofTop.addLine(to: CGPoint(x: w * 0.24, y: h * 0.39))
                roofTop.closeSubpath()
                ctx.fill(roofTop, with: .color(Color(red: 0.22, green: 0.26, blue: 0.32)))
                ctx.stroke(roofTop, with: .color(.white.opacity(0.65)), lineWidth: 0.8)

                // Signature Perm red front fascia under roof
                var fascia = Path()
                fascia.move(to: CGPoint(x: w * 0.24, y: h * 0.39))
                fascia.addLine(to: CGPoint(x: w * 0.94, y: h * 0.22))
                fascia.addLine(to: CGPoint(x: w * 0.94, y: h * 0.30))
                fascia.addLine(to: CGPoint(x: w * 0.24, y: h * 0.47))
                fascia.closeSubpath()
                ctx.fill(fascia, with: .color(permRed))
            }
            .frame(width: size, height: size)
            .shadow(color: isSelected ? permRed.opacity(0.65) : .black.opacity(0.30), radius: isSelected ? 4 : 1.8, y: 1)
        }
        .frame(width: 32, height: 32)
        .scaleEffect(isSelected ? 1.12 : 1.0)
        .animation(.spring(response: 0.24, dampingFraction: 0.72), value: isSelected)
    }
}

/// Sleek, compact minimalist standing person icon for the user's own GPS location.
struct MinimalUserPersonView: View {
    @State private var pulse = false

    private let accentBlue = Color(red: 0.11, green: 0.49, blue: 1.0)

    var body: some View {
        ZStack {
            // Subtle pulsing GPS halo on ground
            Circle()
                .fill(accentBlue.opacity(pulse ? 0.14 : 0.28))
                .frame(width: pulse ? 34 : 24, height: pulse ? 34 : 24)
                .overlay(
                    Circle()
                        .strokeBorder(accentBlue.opacity(0.55), lineWidth: 1)
                )
                .offset(y: 6)

            // Compact white-rimmed minimalist standing human figure
            ZStack {
                Image(systemName: "figure.stand")
                    .font(.system(size: 19, weight: .black))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.42), radius: 2.5, y: 1.5)

                Image(systemName: "figure.stand")
                    .font(.system(size: 15.5, weight: .bold))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color(red: 0.32, green: 0.68, blue: 1.0), accentBlue],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }
        }
        .frame(width: 36, height: 36)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}

import SwiftUI

/// Compact 3D isometric Perm bus stop shelter (no road sign) — sized cleanly for the map.
struct PermBusStop3DView: View {
    let isSelected: Bool

    private let permRed = Color(red: 0.89, green: 0.118, blue: 0.141)

    var body: some View {
        let size: CGFloat = isSelected ? 28 : 21

        ZStack {
            Ellipse()
                .fill(Color.black.opacity(0.40))
                .frame(width: size * 0.94, height: size * 0.26)
                .offset(y: size * 0.36)

            Canvas { ctx, canvasSize in
                let w = canvasSize.width
                let h = canvasSize.height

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
                ctx.stroke(glass, with: .color(Color(red: 0.18, green: 0.22, blue: 0.28)), lineWidth: 1.2)

                var bench = Path()
                bench.move(to: CGPoint(x: w * 0.24, y: h * 0.72))
                bench.addLine(to: CGPoint(x: w * 0.72, y: h * 0.62))
                bench.addLine(to: CGPoint(x: w * 0.77, y: h * 0.67))
                bench.addLine(to: CGPoint(x: w * 0.29, y: h * 0.77))
                bench.closeSubpath()
                ctx.fill(bench, with: .color(Color(red: 0.86, green: 0.56, blue: 0.28)))

                var pillars = Path()
                pillars.move(to: CGPoint(x: w * 0.16, y: h * 0.33))
                pillars.addLine(to: CGPoint(x: w * 0.16, y: h * 0.90))
                pillars.move(to: CGPoint(x: w * 0.48, y: h * 0.27))
                pillars.addLine(to: CGPoint(x: w * 0.48, y: h * 0.84))
                pillars.move(to: CGPoint(x: w * 0.80, y: h * 0.20))
                pillars.addLine(to: CGPoint(x: w * 0.80, y: h * 0.78))
                ctx.stroke(pillars, with: .color(Color(red: 0.16, green: 0.20, blue: 0.26)), lineWidth: 1.5)

                var roofTop = Path()
                roofTop.move(to: CGPoint(x: w * 0.06, y: h * 0.29))
                roofTop.addLine(to: CGPoint(x: w * 0.78, y: h * 0.12))
                roofTop.addLine(to: CGPoint(x: w * 0.94, y: h * 0.22))
                roofTop.addLine(to: CGPoint(x: w * 0.24, y: h * 0.39))
                roofTop.closeSubpath()
                ctx.fill(roofTop, with: .color(Color(red: 0.22, green: 0.26, blue: 0.32)))
                ctx.stroke(roofTop, with: .color(.white.opacity(0.65)), lineWidth: 0.8)

                var fascia = Path()
                fascia.move(to: CGPoint(x: w * 0.24, y: h * 0.39))
                fascia.addLine(to: CGPoint(x: w * 0.94, y: h * 0.22))
                fascia.addLine(to: CGPoint(x: w * 0.94, y: h * 0.30))
                fascia.addLine(to: CGPoint(x: w * 0.24, y: h * 0.47))
                fascia.closeSubpath()
                ctx.fill(fascia, with: .color(permRed))
            }
            .frame(width: size, height: size)
            .shadow(color: isSelected ? permRed.opacity(0.65) : .black.opacity(0.30), radius: isSelected ? 4 : 1.6, y: 1)
        }
        .frame(width: 30, height: 30)
        .scaleEffect(isSelected ? 1.12 : 1.0)
        .animation(.spring(response: 0.24, dampingFraction: 0.72), value: isSelected)
    }
}

/// Teardrop map pin shape for the Perm-styled user location marker.
private struct TeardropPinShape: Shape {
    func path(in rect: CGRect) -> Path {
        let r = rect.width * 0.46
        let cx = rect.midX
        let cy = rect.minY + r + rect.height * 0.03
        let tipY = rect.maxY - rect.height * 0.04

        let startDeg = 32.0
        let endDeg = 148.0
        let lx = cx + r * CGFloat(cos(endDeg * .pi / 180.0))
        let ly = cy + r * CGFloat(sin(endDeg * .pi / 180.0))

        var p = Path()
        p.addArc(
            center: CGPoint(x: cx, y: cy),
            radius: r,
            startAngle: .degrees(endDeg),
            endAngle: .degrees(startDeg + 360),
            clockwise: false
        )
        p.addCurve(
            to: CGPoint(x: cx, y: tipY),
            control1: CGPoint(x: cx + r * 0.56, y: cy + r * 1.05),
            control2: CGPoint(x: cx + r * 0.14, y: tipY - r * 0.12)
        )
        p.addCurve(
            to: CGPoint(x: lx, y: ly),
            control1: CGPoint(x: cx - r * 0.14, y: tipY - r * 0.12),
            control2: CGPoint(x: cx - r * 0.56, y: cy + r * 1.05)
        )
        p.closeSubpath()
        return p
    }
}

/// Compact Perm-red teardrop pin with white inner circle and minimalist person silhouette.
struct MinimalUserPersonView: View {
    @State private var pulse = false

    private let permRedBright = Color(red: 0.96, green: 0.17, blue: 0.21)
    private let permRedDeep = Color(red: 0.72, green: 0.06, blue: 0.10)

    var body: some View {
        ZStack {
            // Subtle pulsing GPS ring right under the pin tip
            Ellipse()
                .fill(permRedBright.opacity(pulse ? 0.14 : 0.30))
                .frame(width: pulse ? 24 : 16, height: pulse ? 10 : 7)
                .overlay(
                    Ellipse()
                        .strokeBorder(permRedBright.opacity(0.55), lineWidth: 0.8)
                )
                .offset(y: 13)

            // Compact Perm-red teardrop pin (22x28 pt — crisp and never oversized)
            ZStack {
                TeardropPinShape()
                    .fill(
                        LinearGradient(
                            colors: [permRedBright, permRedDeep],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        TeardropPinShape()
                            .stroke(.white, lineWidth: 1.8)
                    )
                    .shadow(color: .black.opacity(0.36), radius: 2.5, y: 1.5)

                // White inner circle + clipped Perm-red minimalist head & shoulders
                ZStack {
                    Circle()
                        .fill(.white)

                    VStack(spacing: 1.0) {
                        Circle()
                            .fill(permRedDeep)
                            .frame(width: 5.2, height: 5.2)
                            .padding(.top, 2.2)

                        Ellipse()
                            .fill(permRedDeep)
                            .frame(width: 11.0, height: 7.5)
                    }
                    .clipShape(Circle())
                }
                .frame(width: 13.5, height: 13.5)
                .offset(y: -3.2)
            }
            .frame(width: 22, height: 28)
        }
        .frame(width: 30, height: 36)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}

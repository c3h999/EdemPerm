import SwiftUI

struct BusMarkerView: View {
    let bus: BusVehicle
    let isSelected: Bool
    var mapHeading: Double = 0

    private let permRedBright = Color(red: 0.96, green: 0.17, blue: 0.21)
    private let permRed = Color(red: 0.87, green: 0.11, blue: 0.14)
    private let permRedDeep = Color(red: 0.62, green: 0.06, blue: 0.09)

    private var relativeCourse: Double {
        bus.course - mapHeading
    }

    var body: some View {
        ZStack {
            detailedTopDown3DBus
                .rotationEffect(.degrees(relativeCourse))

            // Always-upright crisp route pill
            Text(bus.route.number)
                .font(.system(size: isSelected ? 11.5 : 10, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, isSelected ? 7 : 6)
                .padding(.vertical, 1.8)
                .background(
                    Capsule()
                        .fill(bus.route.color)
                        .overlay(
                            Capsule()
                                .strokeBorder(.white.opacity(0.95), lineWidth: 1.2)
                        )
                )
                .shadow(color: .black.opacity(0.38), radius: 3, y: 1.5)
                .offset(y: isSelected ? 33 : 28)
        }
        .frame(width: isSelected ? 74 : 62, height: isSelected ? 86 : 74)
        .scaleEffect(isSelected ? 1.12 : 1.0)
        .animation(.spring(response: 0.25, dampingFraction: 0.72), value: isSelected)
    }

    private var detailedTopDown3DBus: some View {
        let w: CGFloat = isSelected ? 26 : 22
        let h: CGFloat = isSelected ? 58 : 48

        return ZStack {
            // Soft warm headlight cones when driving
            if bus.speed > 2 {
                HStack(spacing: w * 0.26) {
                    headlightCone(width: w * 0.34, height: h * 0.28)
                    headlightCone(width: w * 0.34, height: h * 0.28)
                }
                .offset(y: -h * 0.56)
            }

            // Grounded 3D ambient + directional drop shadow
            RoundedRectangle(cornerRadius: w * 0.34, style: .continuous)
                .fill(Color.black.opacity(0.45))
                .frame(width: w + 4, height: h + 4)
                .blur(radius: 2.6)
                .offset(x: 2.5, y: 3.5)

            // Side mirrors sticking out at front corners
            HStack {
                Capsule()
                    .fill(Color(red: 0.12, green: 0.14, blue: 0.18))
                    .frame(width: 4.5, height: 2.2)
                Spacer()
                Capsule()
                    .fill(Color(red: 0.12, green: 0.14, blue: 0.18))
                    .frame(width: 4.5, height: 2.2)
            }
            .frame(width: w + 6)
            .offset(y: -h * 0.34)

            // Outer metallic bumper / white Perm side-stripe chassis
            RoundedRectangle(cornerRadius: w * 0.32, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.white, Color(white: 0.85)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: w, height: h)

            // Sculpted 3D Perm red bus body
            RoundedRectangle(cornerRadius: w * 0.28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [permRedBright, permRed, permRedDeep],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(width: w - 2.0, height: h - 2.0)

            // Raised inner roof deck with subtle highlight border
            RoundedRectangle(cornerRadius: w * 0.20, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.94, green: 0.15, blue: 0.19), Color(red: 0.80, green: 0.09, blue: 0.12)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: w - 4.4, height: h - 6.0)
                .overlay(
                    RoundedRectangle(cornerRadius: w * 0.20, style: .continuous)
                        .strokeBorder(.white.opacity(0.28), lineWidth: 0.6)
                )

            // Roof details stack
            VStack(spacing: isSelected ? 3.2 : 2.6) {
                // Curved panoramic tinted front windshield + reflection + wipers
                ZStack {
                    RoundedRectangle(cornerRadius: w * 0.24, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(red: 0.07, green: 0.10, blue: 0.16), Color(red: 0.20, green: 0.30, blue: 0.44)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    // Subtle sky gloss reflection
                    RoundedRectangle(cornerRadius: w * 0.24, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(0.55), .white.opacity(0.08)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.8
                        )
                    // Amber LED destination strip behind top of glass
                    Capsule()
                        .fill(Color(red: 1.0, green: 0.78, blue: 0.18).opacity(0.85))
                        .frame(width: w * 0.42, height: 1.6)
                        .offset(y: -h * 0.055)
                }
                .frame(width: w - 5.2, height: h * 0.20)

                // Front emergency roof hatch
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(Color.white.opacity(0.24))
                    .frame(width: w * 0.44, height: h * 0.08)
                    .overlay(
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .strokeBorder(.black.opacity(0.18), lineWidth: 0.5)
                    )

                // Sculpted 3D white/silver roof AC pod with dual fan vents
                ZStack {
                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [.white, Color(white: 0.82)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .shadow(color: .black.opacity(0.32), radius: 1.4, x: 0.6, y: 1.2)

                    VStack(spacing: 2.2) {
                        Capsule()
                            .fill(Color(white: 0.28))
                            .frame(width: w * 0.34, height: 2.0)
                        Capsule()
                            .fill(Color(white: 0.28))
                            .frame(width: w * 0.34, height: 2.0)
                        Capsule()
                            .fill(Color(white: 0.28))
                            .frame(width: w * 0.34, height: 2.0)
                    }
                }
                .frame(width: w * 0.58, height: h * 0.26)

                // Rear roof hatch
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(Color.white.opacity(0.22))
                    .frame(width: w * 0.44, height: h * 0.08)

                // Rear dark window
                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                    .fill(Color(red: 0.10, green: 0.12, blue: 0.16))
                    .frame(width: w - 6.8, height: h * 0.07)
            }
            .padding(.vertical, 2.5)

            // Front LED headlights
            HStack {
                Capsule()
                    .fill(Color(red: 1.0, green: 0.98, blue: 0.82))
                    .frame(width: 4.2, height: 2.2)
                Spacer()
                Capsule()
                    .fill(Color(red: 1.0, green: 0.98, blue: 0.82))
                    .frame(width: 4.2, height: 2.2)
            }
            .frame(width: w - 5.2)
            .offset(y: -h * 0.455)

            // Rear glowing red tail/brake lights
            HStack {
                Capsule()
                    .fill(Color(red: 1.0, green: 0.22, blue: 0.22))
                    .frame(width: 4.0, height: 1.8)
                    .shadow(color: .red.opacity(0.8), radius: 2)
                Spacer()
                Capsule()
                    .fill(Color(red: 1.0, green: 0.22, blue: 0.22))
                    .frame(width: 4.0, height: 1.8)
                    .shadow(color: .red.opacity(0.8), radius: 2)
            }
            .frame(width: w - 5.6)
            .offset(y: h * 0.46)
        }
    }

    private func headlightCone(width: CGFloat, height: CGFloat) -> some View {
        TriangleCone()
            .fill(
                LinearGradient(
                    colors: [Color(red: 1.0, green: 0.96, blue: 0.76).opacity(0.0), Color(red: 1.0, green: 0.96, blue: 0.76).opacity(0.58)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(width: width, height: height)
    }
}

private struct TriangleCone: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

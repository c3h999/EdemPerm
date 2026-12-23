import SwiftUI

struct BusMarkerView: View {
    let bus: BusVehicle
    let isSelected: Bool

    private let permRed = Color(red: 0.89, green: 0.118, blue: 0.141) // #E31E24

    var body: some View {
        VStack(spacing: 2) {
            ZStack {
                // Directional course pointer orbiting the Perm bus icon
                Image(systemName: "arrowtriangle.up.fill")
                    .font(.system(size: isSelected ? 11 : 9, weight: .bold))
                    .foregroundStyle(permRed)
                    .shadow(color: .white.opacity(0.95), radius: 1.5)
                    .offset(y: isSelected ? -25 : -21)
                    .rotationEffect(.degrees(bus.course))

                // Perm red bus front silhouette
                permBusIcon
                    .frame(width: isSelected ? 36 : 30, height: isSelected ? 36 : 30)
                    .shadow(color: .black.opacity(isSelected ? 0.42 : 0.28), radius: isSelected ? 6 : 3, y: 2)
            }

            // Route number pill underneath (color-coded for 530 / 175 / 153)
            Text(bus.route.number)
                .font(.system(size: isSelected ? 12 : 10.5, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, isSelected ? 7 : 6)
                .padding(.vertical, 2)
                .background(
                    Capsule()
                        .fill(bus.route.color)
                        .overlay(
                            Capsule()
                                .strokeBorder(.white.opacity(0.9), lineWidth: 1.2)
                        )
                )
                .shadow(color: .black.opacity(0.28), radius: 2.5, y: 1)
        }
        .scaleEffect(isSelected ? 1.12 : 1.0)
        .animation(.spring(response: 0.28, dampingFraction: 0.72), value: isSelected)
    }

    private var permBusIcon: some View {
        ZStack {
            // Outer white rim for crisp contrast on satellite & light maps
            RoundedRectangle(cornerRadius: isSelected ? 9 : 7.5, style: .continuous)
                .fill(.white)

            // Signature Perm red bus body
            RoundedRectangle(cornerRadius: isSelected ? 7.5 : 6.2, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.94, green: 0.15, blue: 0.18), permRed],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .padding(2)

            VStack(spacing: isSelected ? 2.5 : 2) {
                // Dark panoramic windshield
                RoundedRectangle(cornerRadius: isSelected ? 3.5 : 3, style: .continuous)
                    .fill(Color(red: 0.11, green: 0.14, blue: 0.20))
                    .frame(width: isSelected ? 24 : 20, height: isSelected ? 11 : 9)
                    .overlay(
                        // Subtle glass reflection
                        RoundedRectangle(cornerRadius: isSelected ? 3.5 : 3, style: .continuous)
                            .strokeBorder(.white.opacity(0.22), lineWidth: 0.6)
                    )

                // White Perm geometric ornament stripe across the front
                PermOrnamentStripe()
                    .fill(.white.opacity(0.92))
                    .frame(width: isSelected ? 24 : 20, height: isSelected ? 3.5 : 2.8)

                // LED headlights
                HStack {
                    Capsule()
                        .fill(Color(red: 1.0, green: 0.94, blue: 0.72))
                        .frame(width: isSelected ? 5.5 : 4.5, height: isSelected ? 2.8 : 2.2)
                    Spacer()
                    Capsule()
                        .fill(Color(red: 1.0, green: 0.94, blue: 0.72))
                        .frame(width: isSelected ? 5.5 : 4.5, height: isSelected ? 2.8 : 2.2)
                }
                .frame(width: isSelected ? 22 : 18)
            }
            .padding(.top, 1)
        }
    }
}

private struct PermOrnamentStripe: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let midY = rect.midY
        let step = rect.width / 4
        path.move(to: CGPoint(x: 0, y: rect.maxY))
        for i in 0..<4 {
            let x0 = CGFloat(i) * step
            path.addLine(to: CGPoint(x: x0 + step * 0.5, y: rect.minY))
            path.addLine(to: CGPoint(x: x0 + step, y: rect.maxY))
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: midY + rect.height * 0.45))
        path.addLine(to: CGPoint(x: 0, y: midY + rect.height * 0.45))
        path.closeSubpath()
        return path
    }
}

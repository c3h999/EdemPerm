import SwiftUI

struct BusMarkerView: View {
    let bus: BusVehicle
    let isSelected: Bool

    var body: some View {
        ZStack {
            // Directional pointer triangle orbiting the badge
            Image(systemName: "arrowtriangle.up.fill")
                .font(.system(size: isSelected ? 12 : 10, weight: .bold))
                .foregroundStyle(bus.route.color)
                .shadow(color: .white.opacity(0.95), radius: 1.5)
                .offset(y: isSelected ? -26 : -22)
                .rotationEffect(.degrees(bus.course))

            // Route badge circle
            VStack(spacing: 0) {
                Text(bus.route.number)
                    .font(.system(size: isSelected ? 14 : 12, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(width: isSelected ? 40 : 34, height: isSelected ? 40 : 34)
            .background(
                Circle()
                    .fill(bus.route.color)
            )
            .overlay(
                Circle()
                    .strokeBorder(.white, lineWidth: isSelected ? 3 : 2.2)
            )
            .shadow(color: .black.opacity(isSelected ? 0.35 : 0.22), radius: isSelected ? 6 : 3, y: 2)
        }
        .scaleEffect(isSelected ? 1.12 : 1.0)
        .animation(.spring(response: 0.28, dampingFraction: 0.72), value: isSelected)
    }
}

import SwiftUI

struct BusDetailCard: View {
    let bus: BusVehicle
    let onZoom: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                Text(bus.route.number)
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(bus.route.color))

                VStack(alignment: .leading, spacing: 2) {
                    Text(bus.route.title)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(bus.routeName)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.75))
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.white.opacity(0.70))
                        .contentShape(Circle())
                }
                .buttonStyle(SpringPressButtonStyle(scale: 0.85))
            }

            Divider()
                .overlay(Color.white.opacity(0.18))

            HStack(spacing: 10) {
                infoBadge(
                    icon: "car.rear.fill",
                    label: "Госномер",
                    value: bus.formattedStateNumber
                )
                infoBadge(
                    icon: "speedometer",
                    label: "Скорость",
                    value: bus.speed > 0 ? "\(bus.speed) км/ч" : "Стоит"
                )
                infoBadge(
                    icon: "safari.fill",
                    label: "Курс",
                    value: bus.compassDirection
                )
            }

            HStack {
                Label("Сигнал: \(bus.formattedUpdateAge())", systemImage: "antenna.radiowaves.left.and.right")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.78))

                Spacer()

                Button(action: onZoom) {
                    Label("Приблизить", systemImage: "scope")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(bus.route.color))
                        .foregroundStyle(.white)
                        .contentShape(Capsule())
                }
                .buttonStyle(SpringPressButtonStyle(scale: 0.92))
            }
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 22)
    }

    private func infoBadge(icon: String, label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Label(label, systemImage: icon)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.70))
                .lineLimit(1)
            Text(value)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

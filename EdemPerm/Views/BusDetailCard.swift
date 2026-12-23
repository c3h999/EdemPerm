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
                        .lineLimit(1)
                    Text(bus.routeName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            Divider()

            HStack(spacing: 12) {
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
                    .foregroundStyle(.secondary)

                Spacer()

                Button(action: onZoom) {
                    Label("Приблизить", systemImage: "scope")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(bus.route.color.opacity(0.15)))
                        .foregroundStyle(bus.route.color)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(.white.opacity(0.25), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
    }

    private func infoBadge(icon: String, label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Label(label, systemImage: icon)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

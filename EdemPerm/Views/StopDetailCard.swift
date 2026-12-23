import SwiftUI

struct StopDetailCard: View {
    let stop: BusStop
    let estimates: [StopArrivalEstimate]
    let onSelectBus: (BusVehicle) -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: "mappin.circle.fill")
                    .font(.title2)
                    .foregroundStyle(Color(red: 0.89, green: 0.118, blue: 0.141))

                VStack(alignment: .leading, spacing: 2) {
                    Text(stop.name)
                        .font(.headline)
                        .lineLimit(2)
                    HStack(spacing: 5) {
                        ForEach(stop.routes) { route in
                            Text(route.number)
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(route.color))
                        }
                    }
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

            if estimates.isEmpty {
                Text("Прямо сейчас в сторону этой остановки нет активных автобусов на линии.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 4)
            } else {
                VStack(spacing: 8) {
                    ForEach(estimates.prefix(3)) { est in
                        Button {
                            onSelectBus(est.bus)
                        } label: {
                            HStack(spacing: 10) {
                                Text(est.bus.route.number)
                                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(Capsule().fill(est.bus.route.color))

                                VStack(alignment: .leading, spacing: 1) {
                                    Text("Направление: \(est.directionLabel)")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Text("\(est.bus.formattedStateNumber) • \(formattedDistance(est.distanceMeters))")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                Text("~\(est.etaMinutes) мин")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(est.bus.route.color)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 22)
    }

    private func formattedDistance(_ meters: Double) -> String {
        if meters < 1000 {
            return "\(Int(meters)) м"
        }
        return String(format: "%.1f км", meters / 1000.0)
    }
}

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
                    .foregroundStyle(Color(red: 0.94, green: 0.22, blue: 0.24))

                VStack(alignment: .leading, spacing: 3) {
                    Text(stop.name)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .lineLimit(2)

                    HStack(spacing: 6) {
                        Text(stop.direction.title)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.78))

                        ForEach(stop.routes) { route in
                            Text(route.number)
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(route.color))
                        }
                    }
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

            if estimates.isEmpty {
                Text("Нет автобусов, которые сейчас едут к этой остановке в данном направлении.")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.78))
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
                                    Text("Едет \(est.directionLabel)")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.white)
                                    Text("\(est.bus.formattedStateNumber) • \(formattedDistance(est.distanceMeters))")
                                        .font(.caption2)
                                        .foregroundStyle(.white.opacity(0.75))
                                }

                                Spacer()

                                Text("~\(est.etaMinutes) мин")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(Capsule().fill(est.bus.route.color.opacity(0.85)))
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(SpringPressButtonStyle(scale: 0.96))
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

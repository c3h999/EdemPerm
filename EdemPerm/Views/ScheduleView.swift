import SwiftUI

struct ScheduledDeparture: Identifiable {
    let id = UUID()
    let hour: Int
    let minute: Int
    let route: TrackedRoute
    let note: String?

    var totalMinutes: Int { hour * 60 + minute }

    var formattedTime: String {
        String(format: "%02d:%02d", hour, minute)
    }

    init(_ time: String, route: TrackedRoute, note: String? = nil) {
        let parts = time.split(separator: ":")
        self.hour = Int(parts.first ?? "0") ?? 0
        self.minute = Int(parts.last ?? "0") ?? 0
        self.route = route
        self.note = note
    }
}

struct ScheduleSection: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let accentRoute: TrackedRoute
    let departures: [ScheduledDeparture]
}

enum ScheduleOrigin: String, CaseIterable, Identifiable {
    case polazna = "Из Полазны (АК)"
    case perm = "Из Перми (АВ)"

    var id: String { rawValue }
}

struct ScheduleView: View {
    @State private var selectedOrigin: ScheduleOrigin = .polazna
    @State private var now = Date()

    private let timer = Timer.publish(every: 30, on: .main, in: .common).autoconnect()
    private let permRed = Color(red: 0.89, green: 0.118, blue: 0.141)

    private var currentMinutes: Int {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: now)
        return (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
    }

    private var sections: [ScheduleSection] {
        switch selectedOrigin {
        case .polazna:
            return Self.polaznaSections
        case .perm:
            return Self.permSections
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Picker("Откуда", selection: $selectedOrigin) {
                        ForEach(ScheduleOrigin.allCases) { origin in
                            Text(origin.rawValue).tag(origin)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16)

                    ForEach(sections) { section in
                        scheduleCard(for: section)
                            .padding(.horizontal, 16)
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, 100)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Расписание")
        }
        .onReceive(timer) { date in
            now = date
        }
    }

    private func scheduleCard(for section: ScheduleSection) -> some View {
        let nextIndex = section.departures.firstIndex { $0.totalMinutes >= currentMinutes }
        let nextDeparture = nextIndex.map { section.departures[$0] }

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                Text(section.accentRoute.number)
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(section.accentRoute.color))

                VStack(alignment: .leading, spacing: 2) {
                    Text(section.title)
                        .font(.headline)
                    Text(section.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }

            // Next upcoming departure banner
            if let next = nextDeparture {
                let diff = next.totalMinutes - currentMinutes
                HStack(spacing: 8) {
                    Circle()
                        .fill(next.route.color)
                        .frame(width: 8, height: 8)
                    Text("Ближайший: \(next.formattedTime)")
                        .font(.subheadline.weight(.bold))
                    if next.route != section.accentRoute {
                        Text("№\(next.route.number)")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(next.route.color))
                    }
                    Spacer()
                    Text(countdownText(minutes: diff))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(next.route.color)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(next.route.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else {
                Text("На сегодня рейсы завершены")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.secondary.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            // Grid of departure times
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                ForEach(Array(section.departures.enumerated()), id: \.element.id) { idx, dep in
                    let isPast = dep.totalMinutes < currentMinutes
                    let isNext = idx == nextIndex

                    VStack(spacing: 1) {
                        Text(dep.formattedTime)
                            .font(.system(size: 14.5, weight: isNext ? .heavy : .semibold, design: .rounded))
                            .monospacedDigit()
                        if dep.note != nil {
                            Text("№\(dep.route.number)")
                                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                .foregroundStyle(isNext ? .white.opacity(0.9) : dep.route.color)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .foregroundStyle(isNext ? .white : (isPast ? .secondary.opacity(0.55) : .primary))
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(
                                isNext
                                ? dep.route.color
                                : (isPast ? Color.secondary.opacity(0.06) : Color.primary.opacity(0.06))
                            )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(
                                dep.note != nil && !isNext ? dep.route.color.opacity(0.45) : .clear,
                                lineWidth: 1
                            )
                    )
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 6, y: 2)
    }

    private func countdownText(minutes: Int) -> String {
        if minutes == 0 {
            return "сейчас"
        } else if minutes < 60 {
            return "через \(minutes) мин"
        } else {
            let h = minutes / 60
            let m = minutes % 60
            return m == 0 ? "через \(h) ч" : "через \(h) ч \(m) мин"
        }
    }

    // MARK: - Official Timetables

    private static let polaznaSections: [ScheduleSection] = [
        ScheduleSection(
            title: "Полазна → Пермь",
            subtitle: "От автокассы Полазны • №530 и №153 (Дивья — Пермь)",
            accentRoute: .r530,
            departures: [
                .init("05:44", route: .r530),
                .init("06:14", route: .r530),
                .init("06:27", route: .r153, note: "153"),
                .init("07:14", route: .r530),
                .init("08:04", route: .r530),
                .init("08:24", route: .r530),
                .init("09:04", route: .r530),
                .init("09:24", route: .r530),
                .init("10:14", route: .r530),
                .init("10:44", route: .r530),
                .init("11:04", route: .r530),
                .init("11:07", route: .r153, note: "153"),
                .init("11:44", route: .r530),
                .init("12:04", route: .r530),
                .init("12:44", route: .r530),
                .init("13:14", route: .r530),
                .init("14:24", route: .r530),
                .init("14:54", route: .r530),
                .init("15:24", route: .r530),
                .init("15:54", route: .r530),
                .init("16:34", route: .r530),
                .init("17:29", route: .r530),
                .init("17:44", route: .r530),
                .init("18:14", route: .r530),
                .init("18:47", route: .r153, note: "153"),
                .init("18:54", route: .r530),
                .init("19:14", route: .r530),
                .init("19:54", route: .r530),
                .init("20:14", route: .r530),
                .init("21:14", route: .r530),
                .init("21:59", route: .r530)
            ]
        ),
        ScheduleSection(
            title: "Полазна → Пермь (№175)",
            subtitle: "От автокассы Полазны • маршрут №175",
            accentRoute: .r175,
            departures: [
                .init("06:20", route: .r175),
                .init("09:15", route: .r175),
                .init("12:25", route: .r175),
                .init("17:15", route: .r175)
            ]
        ),
        ScheduleSection(
            title: "Полазна → Добрянка",
            subtitle: "От автокассы Полазны • маршрут №530",
            accentRoute: .r530,
            departures: [
                .init("06:37", route: .r530),
                .init("07:17", route: .r530),
                .init("07:37", route: .r530),
                .init("08:27", route: .r530),
                .init("08:57", route: .r530),
                .init("09:42", route: .r530),
                .init("10:12", route: .r530),
                .init("10:57", route: .r530),
                .init("11:27", route: .r530),
                .init("12:37", route: .r530),
                .init("13:07", route: .r530),
                .init("13:32", route: .r530),
                .init("14:07", route: .r530),
                .init("14:27", route: .r530),
                .init("15:17", route: .r530),
                .init("15:57", route: .r530),
                .init("16:22", route: .r530),
                .init("17:07", route: .r530),
                .init("17:27", route: .r530),
                .init("18:07", route: .r530),
                .init("18:27", route: .r530),
                .init("19:17", route: .r530),
                .init("19:27", route: .r530),
                .init("20:07", route: .r530),
                .init("20:27", route: .r530),
                .init("20:47", route: .r530),
                .init("21:27", route: .r530),
                .init("21:57", route: .r530)
            ]
        ),
        ScheduleSection(
            title: "Полазна → Дивья",
            subtitle: "От автокассы Полазны • маршрут №153",
            accentRoute: .r153,
            departures: [
                .init("10:15", route: .r153),
                .init("17:55", route: .r153),
                .init("22:55", route: .r153)
            ]
        )
    ]

    private static let permSections: [ScheduleSection] = [
        ScheduleSection(
            title: "Пермь (АВ) → Полазна / Добрянка",
            subtitle: "Автовокзал, Цирк, пл. Восстания, Машиностроитель, Лодочная станция, Левшино",
            accentRoute: .r530,
            departures: [
                .init("05:30", route: .r530),
                .init("06:10", route: .r530),
                .init("06:30", route: .r530),
                .init("07:20", route: .r530),
                .init("07:50", route: .r530),
                .init("08:35", route: .r530),
                .init("09:05", route: .r530),
                .init("09:50", route: .r530),
                .init("10:20", route: .r530),
                .init("11:30", route: .r530),
                .init("12:00", route: .r530),
                .init("12:25", route: .r530),
                .init("13:00", route: .r530),
                .init("13:20", route: .r530),
                .init("14:10", route: .r530),
                .init("14:50", route: .r530),
                .init("15:15", route: .r530),
                .init("16:00", route: .r530),
                .init("16:20", route: .r530),
                .init("17:00", route: .r530),
                .init("17:20", route: .r530),
                .init("18:10", route: .r530),
                .init("18:20", route: .r530),
                .init("19:00", route: .r530),
                .init("19:20", route: .r530),
                .init("19:40", route: .r530),
                .init("20:20", route: .r530),
                .init("20:50", route: .r530)
            ]
        )
    ]
}

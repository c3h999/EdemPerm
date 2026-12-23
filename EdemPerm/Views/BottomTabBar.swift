import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case map
    case routes
    case schedule
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .map: return "Карта"
        case .routes: return "Маршруты"
        case .schedule: return "Расписание"
        case .settings: return "Настройки"
        }
    }

    var icon: String {
        switch self {
        case .map: return "map.fill"
        case .routes: return "bus.fill"
        case .schedule: return "clock.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

struct BottomTabBar: View {
    @Binding var selectedTab: AppTab
    let activeBusCount: Int

    @Namespace private var tabAnimation

    private let permRed = Color(red: 0.89, green: 0.118, blue: 0.141)

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AppTab.allCases) { tab in
                tabButton(for: tab)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background {
            // Maximum-transparency iOS Liquid Glass look
            Capsule()
                .fill(.ultraThinMaterial)
                .opacity(0.88)
                .overlay(
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.18), Color.white.opacity(0.04)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                )
        }
        .overlay(
            Capsule()
                .strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.55), .white.opacity(0.14)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1.1
                )
        )
        .shadow(color: .black.opacity(0.18), radius: 18, y: 8)
    }

    private func tabButton(for tab: AppTab) -> some View {
        let isSelected = selectedTab == tab

        return Button {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                selectedTab = tab
            }
        } label: {
            VStack(spacing: 3) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: tab.icon)
                        .font(.system(size: 19, weight: .semibold))
                        .frame(height: 22)

                    if tab == .routes && activeBusCount > 0 {
                        Text("\(activeBusCount)")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(permRed))
                            .offset(x: 11, y: -5)
                    }
                }

                Text(tab.title)
                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundStyle(isSelected ? permRed : .primary.opacity(0.78))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background {
                if isSelected {
                    Capsule()
                        .fill(Color.primary.opacity(0.10))
                        .overlay(
                            Capsule()
                                .strokeBorder(.white.opacity(0.32), lineWidth: 0.8)
                        )
                        .matchedGeometryEffect(id: "ACTIVE_TAB_PILL", in: tabAnimation)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

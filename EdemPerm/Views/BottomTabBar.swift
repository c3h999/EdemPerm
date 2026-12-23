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
    @State private var tapCounts: [AppTab: Int] = [:]

    private let permRed = Color(red: 0.89, green: 0.118, blue: 0.141)

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AppTab.allCases) { tab in
                tabButton(for: tab)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity)
        .background {
            // Authentic iOS Liquid Glass surface with refraction highlight
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.26),
                                    Color.white.opacity(0.06),
                                    Color.white.opacity(0.12)
                                ],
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
                        colors: [
                            Color.white.opacity(0.75),
                            Color.white.opacity(0.16),
                            Color.white.opacity(0.35)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.0
                )
        )
        .shadow(color: .black.opacity(0.20), radius: 22, y: 10)
    }

    private func tabButton(for tab: AppTab) -> some View {
        let isSelected = selectedTab == tab
        let bounceCount = tapCounts[tab] ?? 0

        return Button {
            tapCounts[tab] = bounceCount + 1
            withAnimation(.spring(response: 0.30, dampingFraction: 0.74)) {
                selectedTab = tab
            }
        } label: {
            VStack(spacing: 2.5) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: tab.icon)
                        .font(.system(size: 19, weight: .semibold))
                        .frame(height: 22)
                        .symbolEffect(.bounce, value: bounceCount)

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
            .foregroundStyle(isSelected ? permRed : .primary.opacity(0.82))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background {
                if isSelected {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.28), Color.white.opacity(0.12)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(Color.white.opacity(0.45), lineWidth: 0.8)
                        )
                        .shadow(color: .black.opacity(0.08), radius: 4, y: 2)
                        .matchedGeometryEffect(id: "ACTIVE_TAB_PILL", in: tabAnimation)
                }
            }
        }
        .buttonStyle(SpringPressButtonStyle(scale: 0.90))
    }
}

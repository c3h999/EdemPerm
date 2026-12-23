import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case map
    case schedule
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .map: return "Карта"
        case .schedule: return "Расписание"
        case .settings: return "Настройки"
        }
    }

    var icon: String {
        switch self {
        case .map: return "map.fill"
        case .schedule: return "clock.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

struct BottomTabBar: View {
    @Binding var selectedTab: AppTab
    let visibleTabs: [AppTab]

    @Namespace private var tabAnimation
    @State private var tapCounts: [AppTab: Int] = [:]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(visibleTabs) { tab in
                tabButton(for: tab)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .frame(maxWidth: visibleTabs.count <= 2 ? 260 : .infinity)
        .liquidGlassCapsule()
        .animation(.spring(response: 0.34, dampingFraction: 0.80), value: visibleTabs)
    }

    private func tabButton(for tab: AppTab) -> some View {
        let isSelected = selectedTab == tab
        let bounceCount = tapCounts[tab] ?? 0

        return Button {
            tapCounts[tab] = bounceCount + 1
            withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                selectedTab = tab
            }
        } label: {
            VStack(spacing: 2.5) {
                Image(systemName: tab.icon)
                    .font(.system(size: 19, weight: .semibold))
                    .frame(height: 22)
                    .symbolEffect(.bounce, value: bounceCount)

                Text(tab.title)
                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundStyle(isSelected ? .white : .white.opacity(0.75))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background {
                if isSelected {
                    Capsule()
                        .fill(Color.black.opacity(0.38))
                        .matchedGeometryEffect(id: "ACTIVE_TAB_PILL", in: tabAnimation)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(SpringPressButtonStyle(scale: 0.92))
    }
}

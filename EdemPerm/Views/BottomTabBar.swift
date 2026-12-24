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
        case .map: return "map"
        case .schedule: return "clock"
        case .settings: return "gearshape"
        }
    }

    var filledIcon: String {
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
    var showLabels: Bool = true

    var body: some View {
        LiquidGlassPillBar(
            items: visibleTabs,
            selection: $selectedTab,
            height: showLabels ? 62 : 54
        ) { tab, isSelected in
            if showLabels {
                VStack(spacing: 2.5) {
                    Image(systemName: isSelected ? tab.filledIcon : tab.icon)
                        .font(.system(size: 20, weight: .semibold))
                        .frame(height: 24)
                        .symbolEffect(.bounce, value: isSelected)

                    Text(tab.title)
                        .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                .foregroundStyle(Color.white.opacity(isSelected ? 1.0 : 0.80))
            } else {
                Image(systemName: isSelected ? tab.filledIcon : tab.icon)
                    .font(.system(size: 22, weight: .semibold))
                    .symbolEffect(.bounce, value: isSelected)
                    .foregroundStyle(Color.white.opacity(isSelected ? 1.0 : 0.82))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: visibleTabs.count <= 2 ? 260 : .infinity)
        .animation(.spring(response: 0.34, dampingFraction: 0.80), value: visibleTabs)
        .animation(.spring(response: 0.34, dampingFraction: 0.80), value: showLabels)
    }
}

import SwiftUI
import MapKit

enum AppThemeOption: String, CaseIterable, Identifiable {
    case auto
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto: return "Авто"
        case .light: return "Светлая"
        case .dark: return "Тёмная"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .auto: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum MapStyleOption: String, CaseIterable, Identifiable {
    case light
    case dark
    case hybrid

    var id: String { rawValue }

    var title: String {
        switch self {
        case .light: return "Светлая"
        case .dark: return "Тёмная"
        case .hybrid: return "Гибрид"
        }
    }

    var mapConfiguration: MKMapConfiguration {
        switch self {
        case .light, .dark:
            let config = MKStandardMapConfiguration(elevationStyle: .flat)
            config.pointOfInterestFilter = .includingAll
            return config
        case .hybrid:
            let config = MKHybridMapConfiguration(elevationStyle: .flat)
            config.pointOfInterestFilter = .includingAll
            return config
        }
    }

    var mapInterfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .light: return .light
        case .dark, .hybrid: return .dark
        }
    }

    var minZoomDistance: CLLocationDistance {
        switch self {
        case .light, .dark: return 180
        case .hybrid: return 450
        }
    }

    static func resolved(from raw: String) -> MapStyleOption {
        if let exact = MapStyleOption(rawValue: raw) {
            return exact
        }
        switch raw {
        case "imagery": return .hybrid
        case "standard": return .light
        default: return .light
        }
    }
}

enum AppIconOption: String, CaseIterable, Identifiable {
    case primary = "AppIcon"
    case night = "AppIconNight"
    case kama = "AppIconKama"
    case newYearRed = "AppIconNewYearRed"
    case newYearWinter = "AppIconNewYearWinter"

    var id: String { rawValue }

    var alternateIconName: String? {
        self == .primary ? nil : rawValue
    }

    var previewImageName: String {
        "\(rawValue)Preview"
    }

    var title: String {
        switch self {
        case .primary: return "Пермский красный"
        case .night: return "Ночная Пермь"
        case .kama: return "Белая Пермь"
        case .newYearRed: return "Новогодняя Красная"
        case .newYearWinter: return "Новогодняя Ночь"
        }
    }

    var badge: String? {
        switch self {
        case .newYearRed, .newYearWinter: return "❄️ Новый год"
        default: return nil
        }
    }
}

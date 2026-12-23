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
    case standard
    case hybrid
    case imagery

    var id: String { rawValue }

    var title: String {
        switch self {
        case .standard: return "Apple Схема"
        case .hybrid: return "Apple Гибрид"
        case .imagery: return "Apple Спутник"
        }
    }

    var mkMapType: MKMapType {
        switch self {
        case .standard: return .standard
        case .hybrid: return .hybridFlyover
        case .imagery: return .satelliteFlyover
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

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
    case openStreetMap
    case cartoDark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .standard: return "Apple Схема"
        case .hybrid: return "Apple Гибрид"
        case .imagery: return "Apple Спутник"
        case .openStreetMap: return "OpenStreetMap"
        case .cartoDark: return "Carto Dark (Тёмная)"
        }
    }

    var isCustomTileMap: Bool {
        self == .openStreetMap || self == .cartoDark
    }

    var tileURLTemplate: String? {
        switch self {
        case .openStreetMap:
            return "https://tile.openstreetmap.org/{z}/{x}/{y}.png"
        case .cartoDark:
            return "https://a.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}@2x.png"
        default:
            return nil
        }
    }

    var tileSize: CGSize {
        switch self {
        case .cartoDark:
            return CGSize(width: 512, height: 512)
        default:
            return CGSize(width: 256, height: 256)
        }
    }

    var mapStyle: MapStyle {
        switch self {
        case .standard: return .standard(elevation: .realistic)
        case .hybrid: return .hybrid(elevation: .realistic)
        case .imagery: return .imagery(elevation: .realistic)
        default: return .standard(elevation: .realistic)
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

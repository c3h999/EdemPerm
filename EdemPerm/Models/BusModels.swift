import Foundation
import CoreLocation
import SwiftUI

enum TrackedRoute: String, CaseIterable, Identifiable, Hashable {
    case r530 = "530"
    case r175 = "175"
    case r153 = "153"

    var id: String { rawValue }

    var number: String { rawValue }

    var title: String {
        switch self {
        case .r530: return "Пермь — Добрянка"
        case .r175: return "Пермь — Полазна"
        case .r153: return "Пермь — Дивья"
        }
    }

    var knownUUID: String {
        switch self {
        case .r530: return "428a99ca-b1a1-11ed-8a51-02c7547b23d9"
        case .r175: return "a310925c-68cd-11ee-a29b-02c7542039f8"
        case .r153: return "d3a15864-b1dc-11ed-a92c-02c7547b23d9"
        }
    }

    var color: Color {
        switch self {
        case .r530: return Color(red: 0.145, green: 0.388, blue: 0.922) // #2563EB
        case .r175: return Color(red: 0.918, green: 0.345, blue: 0.047) // #EA580C
        case .r153: return Color(red: 0.086, green: 0.639, blue: 0.290) // #16A34A
        }
    }

    static func match(routeUUID: String?, routeNumber: String?, vehicleType: String?) -> TrackedRoute? {
        if let uuid = routeUUID?.lowercased() {
            if let found = TrackedRoute.allCases.first(where: { $0.knownUUID == uuid }) {
                return found
            }
        }
        let cleanedNumber = (routeNumber ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard let byNumber = TrackedRoute(rawValue: cleanedNumber) else {
            return nil
        }
        // Only accept buses when matching by number fallback
        if let type = vehicleType?.lowercased(), !type.isEmpty, type != "bus" {
            return nil
        }
        return byNumber
    }
}

struct BusVehicle: Identifiable, Equatable {
    let id: String
    let route: TrackedRoute
    let routeName: String
    let stateNumber: String
    let latitude: Double
    let longitude: Double
    let speed: Int
    let course: Double
    let deviceTime: Date

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var formattedStateNumber: String {
        stateNumber.isEmpty ? "Нет госномера" : stateNumber.uppercased()
    }

    func formattedUpdateAge(relativeTo now: Date = Date()) -> String {
        let diff = max(0, Int(now.timeIntervalSince(deviceTime)))
        if diff < 10 {
            return "только что"
        } else if diff < 60 {
            return "\(diff) сек назад"
        } else if diff < 3600 {
            return "\(diff / 60) мин назад"
        } else {
            return "более часа назад"
        }
    }

    var compassDirection: String {
        let normalized = ((course.truncatingRemainder(dividingBy: 360)) + 360).truncatingRemainder(dividingBy: 360)
        switch normalized {
        case 337.5..<360, 0..<22.5: return "Север ↑"
        case 22.5..<67.5: return "Северо-восток ↗"
        case 67.5..<112.5: return "Восток →"
        case 112.5..<157.5: return "Юго-восток ↘"
        case 157.5..<202.5: return "Юг ↓"
        case 202.5..<247.5: return "Юго-запад ↙"
        case 247.5..<292.5: return "Запад ←"
        default: return "Северо-запад ↖"
        }
    }
}

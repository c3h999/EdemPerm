import Foundation
import CoreLocation

struct BusStop: Identifiable, Equatable {
    let id: String
    let name: String
    let latitude: Double
    let longitude: Double
    let routes: [TrackedRoute]

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

struct DirectionalRoutePath {
    let toPerm: [CLLocationCoordinate2D]
    let fromPerm: [CLLocationCoordinate2D]
}

struct StopArrivalEstimate: Identifiable {
    let id: String
    let bus: BusVehicle
    let distanceMeters: Double
    let etaMinutes: Int
    let directionLabel: String
}

final class RoutePathsLoader {
    static let shared = RoutePathsLoader()

    private(set) var routes: [TrackedRoute: DirectionalRoutePath] = [:]
    private(set) var stops: [BusStop] = []

    private struct RawBundle: Decodable {
        let routes: [String: RawDirectional]
        let stops: [RawStop]

        struct RawDirectional: Decodable {
            let toPerm: [[Double]]
            let fromPerm: [[Double]]
        }

        struct RawStop: Decodable {
            let id: String
            let name: String
            let latitude: Double
            let longitude: Double
            let routes: [String]
        }
    }

    private init() {
        loadFromBundle()
    }

    func path(for route: TrackedRoute) -> DirectionalRoutePath? {
        routes[route]
    }

    func stops(for filter: TrackedRoute?) -> [BusStop] {
        guard let filter else { return stops }
        return stops.filter { $0.routes.contains(filter) }
    }

    func arrivalEstimates(for stop: BusStop, buses: [BusVehicle]) -> [StopArrivalEstimate] {
        let stopLoc = CLLocation(latitude: stop.latitude, longitude: stop.longitude)
        var results: [StopArrivalEstimate] = []

        for bus in buses where stop.routes.contains(bus.route) {
            let busLoc = CLLocation(latitude: bus.latitude, longitude: bus.longitude)
            let straightDist = busLoc.distance(from: stopLoc)

            // Check if bus is roughly heading towards this stop (dot product of course vector and bus->stop vector)
            let dLat = stop.latitude - bus.latitude
            let dLon = (stop.longitude - bus.longitude) * cos(bus.latitude * .pi / 180.0)
            let bearingToStop = (atan2(dLon, dLat) * 180.0 / .pi + 360.0).truncatingRemainder(dividingBy: 360.0)
            let angleDiff = abs(((bearingToStop - bus.course + 540.0).truncatingRemainder(dividingBy: 360.0)) - 180.0)

            // Include if very close (< 600m) or generally heading toward the stop (within 105 deg)
            guard straightDist < 600 || angleDiff < 105 else { continue }

            // Road distance is ~1.18x straight-line distance
            let roadDist = straightDist * 1.18
            let effectiveSpeedKmh = max(Double(bus.speed), 32.0) // fallback to 32 km/h if bus is at a stop
            let etaMinutes = max(1, Int((roadDist / (effectiveSpeedKmh * 1000.0 / 60.0)).rounded()))

            let dirLabel: String
            let normCourse = ((bus.course.truncatingRemainder(dividingBy: 360)) + 360).truncatingRemainder(dividingBy: 360)
            if normCourse > 120 && normCourse < 260 {
                dirLabel = "в Пермь"
            } else {
                dirLabel = bus.route == .r530 ? "в Добрянку" : (bus.route == .r153 ? "в Дивью" : "в Полазну")
            }

            results.append(
                StopArrivalEstimate(
                    id: bus.id,
                    bus: bus,
                    distanceMeters: roadDist,
                    etaMinutes: etaMinutes,
                    directionLabel: dirLabel
                )
            )
        }

        return results.sorted { $0.etaMinutes < $1.etaMinutes }
    }

    private func loadFromBundle() {
        guard let url = Bundle.main.url(forResource: "RoutePaths", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(RawBundle.self, from: data) else {
            return
        }

        for (key, dir) in decoded.routes {
            guard let route = TrackedRoute(rawValue: key) else { continue }
            let toP = dir.toPerm.compactMap { $0.count == 2 ? CLLocationCoordinate2D(latitude: $0[0], longitude: $0[1]) : nil }
            let fromP = dir.fromPerm.compactMap { $0.count == 2 ? CLLocationCoordinate2D(latitude: $0[0], longitude: $0[1]) : nil }
            routes[route] = DirectionalRoutePath(toPerm: toP, fromPerm: fromP)
        }

        stops = decoded.stops.map { raw in
            BusStop(
                id: raw.id,
                name: raw.name,
                latitude: raw.latitude,
                longitude: raw.longitude,
                routes: raw.routes.compactMap { TrackedRoute(rawValue: $0) }
            )
        }
    }
}

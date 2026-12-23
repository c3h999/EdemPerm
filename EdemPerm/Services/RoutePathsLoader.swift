import Foundation
import CoreLocation

enum StopDirection: String, Codable, Equatable {
    case toPerm
    case fromPerm

    var title: String {
        switch self {
        case .toPerm: return "В сторону Перми"
        case .fromPerm: return "Из Перми"
        }
    }
}

struct BusStop: Identifiable, Equatable {
    let id: String
    let name: String
    let latitude: Double
    let longitude: Double
    let direction: StopDirection
    let routes: [TrackedRoute]

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

struct DirectionalRoutePath {
    let toPerm: [CLLocationCoordinate2D]
    let fromPerm: [CLLocationCoordinate2D]

    func polyline(for direction: StopDirection) -> [CLLocationCoordinate2D] {
        direction == .toPerm ? toPerm : fromPerm
    }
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
            let direction: String?
            let routes: [String]
        }
    }

    private struct RouteProjection {
        let distanceFromLineMeters: Double
        let distanceAlongRouteMeters: Double
        let tangentBearingDegrees: Double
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

    /// Returns ONLY buses that are actually on this exact directional route,
    /// heading in this stop's direction, and have NOT yet passed this stop.
    func arrivalEstimates(for stop: BusStop, buses: [BusVehicle]) -> [StopArrivalEstimate] {
        var results: [StopArrivalEstimate] = []
        let now = Date()

        for bus in buses where stop.routes.contains(bus.route) {
            // Skip stale offline signals (> 5 minutes old)
            guard now.timeIntervalSince(bus.deviceTime) < 300 else { continue }
            guard let dirPath = routes[bus.route] else { continue }

            let targetLine = dirPath.polyline(for: stop.direction)
            let oppositeLine = dirPath.polyline(for: stop.direction == .toPerm ? .fromPerm : .toPerm)

            guard
                let stopProj = project(stop.coordinate, onto: targetLine),
                let busProj = project(bus.coordinate, onto: targetLine)
            else {
                continue
            }

            // 1. Bus must actually be on this directional route (within 250m of the road geometry)
            guard busProj.distanceFromLineMeters < 250 else { continue }

            // 2. Bus direction MUST match the stop's direction along the route
            let angleDiff = shortestAngleDifference(bus.course, busProj.tangentBearingDegrees)
            if bus.speed >= 3 {
                // Moving bus: heading must align with this direction's tangent (within 65 degrees)
                guard angleDiff < 65 else { continue }
            } else {
                // Stopped bus: ensure it's not clearly aligned with the opposite direction
                if let oppProj = project(bus.coordinate, onto: oppositeLine) {
                    let oppAngle = shortestAngleDifference(bus.course, oppProj.tangentBearingDegrees)
                    if oppProj.distanceFromLineMeters + 8 < busProj.distanceFromLineMeters && oppAngle < 65 {
                        continue
                    }
                }
                if bus.course > 0 && angleDiff > 105 {
                    continue
                }
            }

            // 3. Bus must be UPSTREAM of the stop (has not passed it yet)
            guard busProj.distanceAlongRouteMeters <= stopProj.distanceAlongRouteMeters + 60 else {
                continue
            }

            let remainingRoadMeters = max(0, stopProj.distanceAlongRouteMeters - busProj.distanceAlongRouteMeters)
            let effectiveSpeedKmh = max(Double(bus.speed), 34.0)
            let etaMinutes = max(1, Int((remainingRoadMeters / (effectiveSpeedKmh * 1000.0 / 60.0)).rounded()))

            let dirLabel: String
            if stop.direction == .toPerm {
                dirLabel = "в Пермь"
            } else {
                dirLabel = bus.route == .r530 ? "в Добрянку" : (bus.route == .r153 ? "в Дивью" : "в Полазну")
            }

            results.append(
                StopArrivalEstimate(
                    id: bus.id,
                    bus: bus,
                    distanceMeters: remainingRoadMeters,
                    etaMinutes: etaMinutes,
                    directionLabel: dirLabel
                )
            )
        }

        return results.sorted { $0.etaMinutes < $1.etaMinutes }
    }

    private func shortestAngleDifference(_ a: Double, _ b: Double) -> Double {
        abs(((a - b + 540.0).truncatingRemainder(dividingBy: 360.0)) - 180.0)
    }

    private func project(_ coord: CLLocationCoordinate2D, onto line: [CLLocationCoordinate2D]) -> RouteProjection? {
        guard line.count >= 2 else { return nil }

        let cosLat = cos(coord.latitude * .pi / 180.0)
        let metersPerDegLat = 111_132.0
        let metersPerDegLon = 111_320.0 * max(cosLat, 0.1)

        var bestDistSq = Double.greatestFiniteMagnitude
        var bestAlong = 0.0
        var bestBearing = 0.0
        var cumulative = 0.0

        for i in 0..<(line.count - 1) {
            let a = line[i]
            let b = line[i + 1]

            let ax = (a.longitude - coord.longitude) * metersPerDegLon
            let ay = (a.latitude - coord.latitude) * metersPerDegLat
            let bx = (b.longitude - coord.longitude) * metersPerDegLon
            let by = (b.latitude - coord.latitude) * metersPerDegLat

            let dx = bx - ax
            let dy = by - ay
            let segLenSq = dx * dx + dy * dy
            let segLen = sqrt(segLenSq)

            let t: Double
            if segLenSq > 1e-6 {
                t = min(max(-(ax * dx + ay * dy) / segLenSq, 0.0), 1.0)
            } else {
                t = 0.0
            }

            let px = ax + t * dx
            let py = ay + t * dy
            let distSq = px * px + py * py

            if distSq < bestDistSq {
                bestDistSq = distSq
                bestAlong = cumulative + t * segLen
                bestBearing = (atan2(dx, dy) * 180.0 / .pi + 360.0).truncatingRemainder(dividingBy: 360.0)
            }

            cumulative += segLen
        }

        return RouteProjection(
            distanceFromLineMeters: sqrt(bestDistSq),
            distanceAlongRouteMeters: bestAlong,
            tangentBearingDegrees: bestBearing
        )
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
                direction: StopDirection(rawValue: raw.direction ?? "toPerm") ?? .toPerm,
                routes: raw.routes.compactMap { TrackedRoute(rawValue: $0) }
            )
        }
    }
}

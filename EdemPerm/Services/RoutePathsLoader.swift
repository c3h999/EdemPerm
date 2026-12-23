import Foundation
import CoreLocation

final class RoutePathsLoader {
    static let shared = RoutePathsLoader()

    private var cachedPaths: [TrackedRoute: [CLLocationCoordinate2D]] = [:]

    private init() {
        loadFromBundle()
    }

    func coordinates(for route: TrackedRoute) -> [CLLocationCoordinate2D] {
        cachedPaths[route] ?? []
    }

    private func loadFromBundle() {
        guard let url = Bundle.main.url(forResource: "RoutePaths", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let raw = try? JSONDecoder().decode([String: [[Double]]].self, from: data) else {
            return
        }

        for (key, points) in raw {
            guard let route = TrackedRoute(rawValue: key) else { continue }
            cachedPaths[route] = points.compactMap { pair in
                guard pair.count == 2 else { return nil }
                return CLLocationCoordinate2D(latitude: pair[0], longitude: pair[1])
            }
        }
    }
}

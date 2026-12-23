import Foundation
import MapKit
import SwiftUI

@MainActor
final class BusMapViewModel: ObservableObject {
    private static let savedFilterKey = "savedActiveRouteFilter"

    @Published var allBuses: [BusVehicle] = []
    @Published var activeFilter: TrackedRoute? = nil {
        didSet {
            UserDefaults.standard.set(activeFilter?.rawValue ?? "all", forKey: Self.savedFilterKey)
        }
    }
    @Published var selectedBusID: String? = nil
    @Published var isLoading: Bool = false
    @Published var lastUpdated: Date? = nil
    @Published var errorMessage: String? = nil

    private var pollingTask: Task<Void, Never>?

    init() {
        if let saved = UserDefaults.standard.string(forKey: Self.savedFilterKey),
           saved != "all",
           let route = TrackedRoute(rawValue: saved) {
            self.activeFilter = route
        }
    }

    var filteredBuses: [BusVehicle] {
        guard let filter = activeFilter else {
            return allBuses
        }
        return allBuses.filter { $0.route == filter }
    }

    var selectedBus: BusVehicle? {
        guard let id = selectedBusID else { return nil }
        return allBuses.first(where: { $0.id == id })
    }

    func count(for route: TrackedRoute) -> Int {
        allBuses.filter { $0.route == route }.count
    }

    func startPolling() {
        stopPolling()
        // Smooth 120fps motion is handled inside AppleBusMapView via CADisplayLink;
        // here we fetch fresh GPS coordinates every 4 seconds.
        pollingTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                await self.refresh()
                try? await Task.sleep(for: .seconds(4))
            }
        }
    }

    func stopPolling() {
        pollingTask?.cancel()
        pollingTask = nil
    }

    func refresh() async {
        isLoading = true
        defer { isLoading = false }

        do {
            let fetched = try await BusTelemetryService.shared.fetchLiveBuses()
            self.allBuses = fetched
            self.lastUpdated = Date()
            self.errorMessage = nil

            if let id = selectedBusID, !fetched.contains(where: { $0.id == id }) {
                selectedBusID = nil
            }
        } catch {
            if !Task.isCancelled {
                self.errorMessage = "Нет связи с порталом транспорта"
            }
        }
    }

    func regionFitting(_ buses: [BusVehicle]) -> MKCoordinateRegion {
        guard !buses.isEmpty else {
            return Self.defaultRegion
        }
        if buses.count == 1, let bus = buses.first {
            return MKCoordinateRegion(
                center: bus.coordinate,
                span: MKCoordinateSpan(latitudeDelta: 0.06, longitudeDelta: 0.06)
            )
        }
        var minLat = Double.greatestFiniteMagnitude
        var maxLat = -Double.greatestFiniteMagnitude
        var minLon = Double.greatestFiniteMagnitude
        var maxLon = -Double.greatestFiniteMagnitude

        for bus in buses {
            minLat = min(minLat, bus.latitude)
            maxLat = max(maxLat, bus.latitude)
            minLon = min(minLon, bus.longitude)
            maxLon = max(maxLon, bus.longitude)
        }

        let center = CLLocationCoordinate2D(
            latitude: (minLat + maxLat) / 2,
            longitude: (minLon + maxLon) / 2
        )
        let latDelta = max((maxLat - minLat) * 1.35, 0.05)
        let lonDelta = max((maxLon - minLon) * 1.35, 0.05)
        return MKCoordinateRegion(
            center: center,
            span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta)
        )
    }

    static let defaultRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 58.22, longitude: 56.34),
        span: MKCoordinateSpan(latitudeDelta: 0.58, longitudeDelta: 0.58)
    )
}

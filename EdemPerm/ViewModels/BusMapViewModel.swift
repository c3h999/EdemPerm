import Foundation
import MapKit
import SwiftUI

@MainActor
final class BusMapViewModel: ObservableObject {
    @Published var allBuses: [BusVehicle] = []
    @Published var activeFilter: TrackedRoute? = nil // nil = Все (530, 175, 153)
    @Published var selectedBusID: String? = nil
    @Published var isLoading: Bool = false
    @Published var lastUpdated: Date? = nil
    @Published var errorMessage: String? = nil

    private var pollingTask: Task<Void, Never>?
    private var interpolationTask: Task<Void, Never>?
    private var rawBusesByID: [String: BusVehicle] = [:]
    private var lastFetchAtByID: [String: Date] = [:]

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

        // Fast 4-second telemetry polling
        pollingTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                await self.refresh()
                try? await Task.sleep(for: .seconds(4))
            }
        }

        // Smooth 1-second dead-reckoning interpolation along speed + course
        interpolationTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { break }
                self.advancePredictedPositions()
            }
        }
    }

    func stopPolling() {
        pollingTask?.cancel()
        pollingTask = nil
        interpolationTask?.cancel()
        interpolationTask = nil
    }

    func refresh() async {
        isLoading = true
        defer { isLoading = false }

        do {
            let fetched = try await BusTelemetryService.shared.fetchLiveBuses()
            let now = Date()

            var nextRaw: [String: BusVehicle] = [:]
            var nextFetchTimes: [String: Date] = [:]

            for bus in fetched {
                nextRaw[bus.id] = bus
                // Reset prediction anchor when coordinates actually changed or bus is new
                if let prev = rawBusesByID[bus.id],
                   abs(prev.latitude - bus.latitude) < 1e-6,
                   abs(prev.longitude - bus.longitude) < 1e-6 {
                    nextFetchTimes[bus.id] = lastFetchAtByID[bus.id] ?? now
                } else {
                    nextFetchTimes[bus.id] = now
                }
            }

            rawBusesByID = nextRaw
            lastFetchAtByID = nextFetchTimes

            withAnimation(.linear(duration: 0.9)) {
                self.allBuses = fetched
            }
            self.lastUpdated = now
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

    private func advancePredictedPositions() {
        guard !rawBusesByID.isEmpty else { return }
        let now = Date()
        let earthRadiusMeters = 6_371_000.0

        let predicted: [BusVehicle] = rawBusesByID.values.map { raw in
            // Only extrapolate moving buses with fresh GPS signals
            let signalAge = now.timeIntervalSince(raw.deviceTime)
            guard raw.speed >= 4, signalAge < 75 else {
                return raw
            }

            let anchor = lastFetchAtByID[raw.id] ?? now
            let elapsed = min(max(0, now.timeIntervalSince(anchor)), 12.0) // cap at 12s to avoid drift
            guard elapsed > 0.2 else { return raw }

            let speedMps = Double(raw.speed) / 3.6
            let distanceMeters = speedMps * elapsed

            let bearingRad = raw.course * .pi / 180.0
            let latRad = raw.latitude * .pi / 180.0

            let deltaLat = (distanceMeters * cos(bearingRad)) / earthRadiusMeters
            let deltaLon = (distanceMeters * sin(bearingRad)) / (earthRadiusMeters * max(cos(latRad), 0.1))

            let newLat = raw.latitude + (deltaLat * 180.0 / .pi)
            let newLon = raw.longitude + (deltaLon * 180.0 / .pi)

            return BusVehicle(
                id: raw.id,
                route: raw.route,
                routeName: raw.routeName,
                stateNumber: raw.stateNumber,
                latitude: newLat,
                longitude: newLon,
                speed: raw.speed,
                course: raw.course,
                deviceTime: raw.deviceTime
            )
        }
        .sorted {
            if $0.route.number != $1.route.number {
                return $0.route.number < $1.route.number
            }
            return $0.stateNumber < $1.stateNumber
        }

        withAnimation(.linear(duration: 0.95)) {
            self.allBuses = predicted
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

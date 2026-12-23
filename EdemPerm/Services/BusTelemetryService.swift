import Foundation

final class BusTelemetryService {
    static let shared = BusTelemetryService()

    private let endpoint = URL(string: "https://transport.permkrai.ru/ajax/request?com.rnis.grpc-proxy.action.telematics.get")!
    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 12
        config.timeoutIntervalForResource = 15
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.session = URLSession(configuration: config)
    }

    // Covers Perm (Автовокзал), Polazna, Divya, and Dobryanka while excluding unrelated western districts
    private struct RequestBody: Encodable {
        let headers: Headers
        let payload: EmptyObject

        struct Headers: Encodable {
            let meta: Meta
        }
        struct Meta: Encodable {
            let filters: Filters
        }
        struct Filters: Encodable {
            let BoundingBox: BBox
        }
        struct BBox: Encodable {
            let TopLeftLongitude: Double
            let TopLeftLatitude: Double
            let RightBottomLongitude: Double
            let RightBottomLatitude: Double
        }
        struct EmptyObject: Encodable {}
    }

    private struct TelematicsResponse: Decodable {
        let success: Bool?
        let payload: Payload?

        struct Payload: Decodable {
            let vehicles: [RawVehicle]?
        }

        struct RawVehicle: Decodable {
            let DeviceCode: String?
            let StateNumber: String?
            let Longitude: Double?
            let Latitude: Double?
            let Speed: Int?
            let Course: Double?
            let DeviceTime: Double?
            let VehicleType: String?
            let RouteName: String?
            let RouteNumber: String?
            let RouteUUID: String?
            let VehicleUUID: String?
        }
    }

    func fetchLiveBuses() async throws -> [BusVehicle] {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("https://transport.permkrai.ru", forHTTPHeaderField: "Origin")
        request.setValue("https://transport.permkrai.ru/map", forHTTPHeaderField: "Referer")

        let body = RequestBody(
            headers: .init(
                meta: .init(
                    filters: .init(
                        BoundingBox: .init(
                            TopLeftLongitude: 55.8,
                            TopLeftLatitude: 58.65,
                            RightBottomLongitude: 56.9,
                            RightBottomLatitude: 57.85
                        )
                    )
                )
            ),
            payload: .init()
        )
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }

        let decoded = try JSONDecoder().decode(TelematicsResponse.self, from: data)
        let rawVehicles = decoded.payload?.vehicles ?? []

        var uniqueByID: [String: BusVehicle] = [:]

        for raw in rawVehicles {
            guard
                let lat = raw.Latitude,
                let lon = raw.Longitude,
                lat != 0, lon != 0,
                let route = TrackedRoute.match(
                    routeUUID: raw.RouteUUID,
                    routeNumber: raw.RouteNumber,
                    vehicleType: raw.VehicleType
                )
            else {
                continue
            }

            let id = [raw.VehicleUUID, raw.DeviceCode, raw.StateNumber]
                .compactMap { $0 }
                .first(where: { !$0.isEmpty && $0 != "00000000-0000-0000-0000-000000000000" })
                ?? "\(route.number)-\(lat)-\(lon)"

            let deviceDate: Date
            if let ts = raw.DeviceTime, ts > 0 {
                deviceDate = Date(timeIntervalSince1970: ts)
            } else {
                deviceDate = Date()
            }

            let bus = BusVehicle(
                id: id,
                route: route,
                routeName: (raw.RouteName?.isEmpty == false ? raw.RouteName! : route.title),
                stateNumber: raw.StateNumber ?? "",
                latitude: lat,
                longitude: lon,
                speed: max(0, raw.Speed ?? 0),
                course: raw.Course ?? 0,
                deviceTime: deviceDate
            )

            if let existing = uniqueByID[id] {
                if bus.deviceTime >= existing.deviceTime {
                    uniqueByID[id] = bus
                }
            } else {
                uniqueByID[id] = bus
            }
        }

        return uniqueByID.values.sorted {
            if $0.route.number != $1.route.number {
                return $0.route.number < $1.route.number
            }
            return $0.stateNumber < $1.stateNumber
        }
    }
}

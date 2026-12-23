import SwiftUI
import MapKit

// Custom MKTileOverlay with explicit User-Agent so OSM & Carto tiles load reliably
private final class CustomTileOverlay: MKTileOverlay {
    private let session: URLSession

    override init(urlTemplate URLTemplate: String?) {
        let config = URLSessionConfiguration.default
        config.httpAdditionalHeaders = [
            "User-Agent": "EdemPerm-iOS/0.2 (https://github.com/c3h999/EdemPerm)"
        ]
        config.requestCachePolicy = .returnCacheDataElseLoad
        self.session = URLSession(configuration: config)
        super.init(urlTemplate: URLTemplate)
        self.canReplaceMapContent = true
    }

    override func loadTile(at path: MKTileOverlayPath, result: @escaping (Data?, Error?) -> Void) {
        let url = self.url(forTilePath: path)
        let task = session.dataTask(with: url) { data, _, error in
            result(data, error)
        }
        task.resume()
    }
}

private final class RoutePolyline: MKPolyline {
    var route: TrackedRoute = .r530
    var isHighlighted: Bool = false
}

private final class BusPointAnnotation: NSObject, MKAnnotation {
    let busID: String
    dynamic var coordinate: CLLocationCoordinate2D
    var bus: BusVehicle

    init(bus: BusVehicle) {
        self.busID = bus.id
        self.coordinate = bus.coordinate
        self.bus = bus
        super.init()
    }
}

private final class PermBusAnnotationView: MKAnnotationView {
    private var hostingController: UIHostingController<BusMarkerView>?

    func configure(bus: BusVehicle, isSelected: Bool) {
        let rootView = BusMarkerView(bus: bus, isSelected: isSelected)
        if let host = hostingController {
            host.rootView = rootView
        } else {
            let host = UIHostingController(rootView: rootView)
            host.view.backgroundColor = .clear
            host.view.isUserInteractionEnabled = false
            addSubview(host.view)
            hostingController = host
        }

        if let host = hostingController {
            let size = host.sizeThatFits(in: CGSize(width: 90, height: 90))
            host.view.frame = CGRect(origin: .zero, size: size)
            self.frame = CGRect(origin: .zero, size: size)
            self.centerOffset = CGPoint(x: 0, y: 0)
        }
        self.backgroundColor = .clear
        self.canShowCallout = false
    }
}

struct TileMapView: UIViewRepresentable {
    let styleOption: MapStyleOption
    let buses: [BusVehicle]
    let visibleRoutes: [TrackedRoute]
    let isSingleRouteFiltered: Bool
    @Binding var selectedBusID: String?
    @Binding var region: MKCoordinateRegion
    let regionVersion: Int

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView()
        mapView.delegate = context.coordinator
        mapView.showsUserLocation = true
        mapView.showsCompass = false
        mapView.showsScale = false
        mapView.isRotateEnabled = true
        mapView.setRegion(region, animated: false)
        context.coordinator.applyTileOverlay(to: mapView, style: styleOption)
        return mapView
    }

    func updateUIView(_ mapView: MKMapView, context: Context) {
        context.coordinator.parent = self

        // 1. Swap tile overlay if style changed
        if context.coordinator.currentStyle != styleOption {
            context.coordinator.applyTileOverlay(to: mapView, style: styleOption)
        }

        // 2. Programmatic camera change (zoom +/-, fit all, user location)
        if context.coordinator.lastRegionVersion != regionVersion {
            context.coordinator.lastRegionVersion = regionVersion
            mapView.setRegion(region, animated: true)
        }

        // 3. Update route polylines
        context.coordinator.updateRoutePolylines(
            on: mapView,
            routes: visibleRoutes,
            isHighlighted: isSingleRouteFiltered
        )

        // 4. Update bus annotations smoothly
        context.coordinator.updateBusAnnotations(
            on: mapView,
            buses: buses,
            selectedBusID: selectedBusID
        )
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var parent: TileMapView
        var currentStyle: MapStyleOption?
        var lastRegionVersion: Int = -1
        private var currentTileOverlay: MKTileOverlay?
        private var currentRouteKeys: [String] = []
        private var currentHighlightState: Bool = false
        private var annotationsByID: [String: BusPointAnnotation] = [:]

        init(_ parent: TileMapView) {
            self.parent = parent
        }

        func applyTileOverlay(to mapView: MKMapView, style: MapStyleOption) {
            if let existing = currentTileOverlay {
                mapView.removeOverlay(existing)
                currentTileOverlay = nil
            }
            guard let template = style.tileURLTemplate else { return }
            let overlay = CustomTileOverlay(urlTemplate: template)
            overlay.tileSize = style.tileSize
            overlay.maximumZ = 19
            mapView.addOverlay(overlay, level: .aboveLabels)
            currentTileOverlay = overlay
            currentStyle = style
        }

        func updateRoutePolylines(on mapView: MKMapView, routes: [TrackedRoute], isHighlighted: Bool) {
            let keys = routes.map(\.rawValue)
            guard keys != currentRouteKeys || isHighlighted != currentHighlightState else { return }
            currentRouteKeys = keys
            currentHighlightState = isHighlighted

            let existingLines = mapView.overlays.compactMap { $0 as? RoutePolyline }
            mapView.removeOverlays(existingLines)

            for route in routes {
                let coords = RoutePathsLoader.shared.coordinates(for: route)
                guard !coords.isEmpty else { continue }
                let polyline = RoutePolyline(coordinates: coords, count: coords.count)
                polyline.route = route
                polyline.isHighlighted = isHighlighted
                mapView.addOverlay(polyline, level: .aboveLabels)
            }
        }

        func updateBusAnnotations(on mapView: MKMapView, buses: [BusVehicle], selectedBusID: String?) {
            let incomingIDs = Set(buses.map(\.id))

            // Remove vanished buses
            for (id, ann) in annotationsByID where !incomingIDs.contains(id) {
                mapView.removeAnnotation(ann)
                annotationsByID.removeValue(forKey: id)
            }

            // Add or smoothly animate existing buses
            for bus in buses {
                if let existing = annotationsByID[bus.id] {
                    existing.bus = bus
                    UIView.animate(withDuration: 0.9, delay: 0, options: [.curveLinear, .allowUserInteraction]) {
                        existing.coordinate = bus.coordinate
                    }
                    if let view = mapView.view(for: existing) as? PermBusAnnotationView {
                        view.configure(bus: bus, isSelected: bus.id == selectedBusID)
                    }
                } else {
                    let ann = BusPointAnnotation(bus: bus)
                    annotationsByID[bus.id] = ann
                    mapView.addAnnotation(ann)
                }
            }
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let tile = overlay as? MKTileOverlay {
                return MKTileOverlayRenderer(tileOverlay: tile)
            }
            if let line = overlay as? RoutePolyline {
                let renderer = MKPolylineRenderer(polyline: line)
                let uiColor: UIColor
                switch line.route {
                case .r530: uiColor = UIColor(red: 0.145, green: 0.388, blue: 0.922, alpha: line.isHighlighted ? 0.9 : 0.7)
                case .r175: uiColor = UIColor(red: 0.918, green: 0.345, blue: 0.047, alpha: line.isHighlighted ? 0.9 : 0.7)
                case .r153: uiColor = UIColor(red: 0.086, green: 0.639, blue: 0.290, alpha: line.isHighlighted ? 0.9 : 0.7)
                }
                renderer.strokeColor = uiColor
                renderer.lineWidth = line.isHighlighted ? 5.5 : 4.0
                renderer.lineCap = .round
                renderer.lineJoin = .round
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard let busAnn = annotation as? BusPointAnnotation else { return nil }
            let reuseID = "PermBusMarker"
            let view = (mapView.dequeueReusableAnnotationView(withIdentifier: reuseID) as? PermBusAnnotationView)
                ?? PermBusAnnotationView(annotation: busAnn, reuseIdentifier: reuseID)
            view.annotation = busAnn
            view.configure(bus: busAnn.bus, isSelected: busAnn.busID == parent.selectedBusID)
            return view
        }

        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            guard let busAnn = view.annotation as? BusPointAnnotation else { return }
            mapView.deselectAnnotation(busAnn, animated: false)
            DispatchQueue.main.async {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) {
                    self.parent.selectedBusID = busAnn.busID
                }
            }
        }

        func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
            DispatchQueue.main.async {
                self.parent.region = mapView.region
            }
        }
    }
}

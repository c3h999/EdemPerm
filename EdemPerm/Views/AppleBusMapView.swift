import SwiftUI
import MapKit

enum MapCameraCommand: Equatable {
    case zoomIn
    case zoomOut
    case setRegion(MKCoordinateRegion)
    case centerOn(CLLocationCoordinate2D, Double)

    static func == (lhs: MapCameraCommand, rhs: MapCameraCommand) -> Bool {
        switch (lhs, rhs) {
        case (.zoomIn, .zoomIn), (.zoomOut, .zoomOut):
            return true
        case let (.setRegion(a), .setRegion(b)):
            return a.center.latitude == b.center.latitude &&
                a.center.longitude == b.center.longitude &&
                a.span.latitudeDelta == b.span.latitudeDelta
        case let (.centerOn(a, da), .centerOn(b, db)):
            return a.latitude == b.latitude && a.longitude == b.longitude && da == db
        default:
            return false
        }
    }
}

private final class DirectionalRoutePolyline: MKPolyline {
    var route: TrackedRoute = .r530
    var isToPerm: Bool = true
    var isHighlighted: Bool = false
}

private final class BusPointAnnotation: NSObject, MKAnnotation {
    let busID: String
    dynamic var coordinate: CLLocationCoordinate2D
    var bus: BusVehicle

    init(bus: BusVehicle, laneCoordinate: CLLocationCoordinate2D) {
        self.busID = bus.id
        self.coordinate = laneCoordinate
        self.bus = bus
        super.init()
    }
}

private final class StopPointAnnotation: NSObject, MKAnnotation {
    let stop: BusStop
    var coordinate: CLLocationCoordinate2D { stop.coordinate }

    init(stop: BusStop) {
        self.stop = stop
        super.init()
    }
}

private struct SmoothedBusState {
    var currentLat: Double
    var currentLon: Double
    var currentCourse: Double
    var targetLat: Double
    var targetLon: Double
    var targetCourse: Double
    var speedMps: Double
    var lastRawLat: Double
    var lastRawLon: Double
    var anchorTime: CFTimeInterval
    var signalFresh: Bool
}

private final class PermBusAnnotationView: MKAnnotationView {
    private var hostingController: UIHostingController<BusMarkerView>?
    private var lastRenderedCourse: Double = -999
    private var lastRenderedSelected: Bool = false
    private var lastRenderedSpeedMoving: Bool = false

    func configure(bus: BusVehicle, smoothedCourse: Double, isSelected: Bool, mapHeading: Double, force: Bool = false) {
        let relCourse = smoothedCourse - mapHeading
        let isMoving = bus.speed > 2
        if !force &&
            abs(relCourse - lastRenderedCourse) < 0.8 &&
            isSelected == lastRenderedSelected &&
            isMoving == lastRenderedSpeedMoving {
            return
        }

        lastRenderedCourse = relCourse
        lastRenderedSelected = isSelected
        lastRenderedSpeedMoving = isMoving

        let busWithSmoothedCourse = BusVehicle(
            id: bus.id,
            route: bus.route,
            routeName: bus.routeName,
            stateNumber: bus.stateNumber,
            latitude: bus.latitude,
            longitude: bus.longitude,
            speed: bus.speed,
            course: smoothedCourse,
            deviceTime: bus.deviceTime
        )

        let rootView = BusMarkerView(bus: busWithSmoothedCourse, isSelected: isSelected, mapHeading: mapHeading)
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
            let size = CGSize(width: isSelected ? 74 : 62, height: isSelected ? 86 : 74)
            host.view.frame = CGRect(origin: .zero, size: size)
            self.frame = CGRect(origin: .zero, size: size)
            self.centerOffset = CGPoint(x: 0, y: 0)
        }
        self.backgroundColor = .clear
        self.canShowCallout = false
        self.displayPriority = .required
        self.zPriority = isSelected ? .max : .defaultSelected
    }
}

private final class BusStopAnnotationView: MKAnnotationView {
    private let dotView = UIView()
    private let innerView = UIView()

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        setup()
    }

    required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
        setup()
    }

    private func setup() {
        backgroundColor = .clear
        canShowCallout = false
        displayPriority = .defaultLow
        zPriority = .min

        dotView.backgroundColor = .white
        dotView.layer.shadowColor = UIColor.black.cgColor
        dotView.layer.shadowOpacity = 0.28
        dotView.layer.shadowRadius = 2
        dotView.layer.shadowOffset = CGSize(width: 0, height: 1)

        innerView.backgroundColor = UIColor(red: 0.89, green: 0.118, blue: 0.141, alpha: 1.0)
        dotView.addSubview(innerView)
        addSubview(dotView)
    }

    func configure(isSelected: Bool) {
        let outerSize: CGFloat = isSelected ? 20 : 14
        let innerSize: CGFloat = isSelected ? 12 : 8
        frame = CGRect(x: 0, y: 0, width: 28, height: 28)
        dotView.frame = CGRect(x: (28 - outerSize) / 2, y: (28 - outerSize) / 2, width: outerSize, height: outerSize)
        dotView.layer.cornerRadius = outerSize / 2
        innerView.frame = CGRect(x: (outerSize - innerSize) / 2, y: (outerSize - innerSize) / 2, width: innerSize, height: innerSize)
        innerView.layer.cornerRadius = innerSize / 2
        zPriority = isSelected ? .defaultSelected : .min
    }
}

struct AppleBusMapView: UIViewRepresentable {
    let styleOption: MapStyleOption
    let buses: [BusVehicle]
    let stops: [BusStop]
    let visibleRoutes: [TrackedRoute]
    let isSingleRouteFiltered: Bool
    @Binding var selectedBusID: String?
    @Binding var selectedStop: BusStop?
    let cameraCommand: MapCameraCommand?
    let commandID: Int

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView()
        mapView.delegate = context.coordinator
        mapView.mapType = styleOption.mkMapType
        mapView.showsUserLocation = true
        mapView.showsCompass = false
        mapView.showsScale = false
        mapView.isRotateEnabled = true
        mapView.isPitchEnabled = true
        mapView.setRegion(BusMapViewModel.defaultRegion, animated: false)
        context.coordinator.attach(mapView: mapView)
        context.coordinator.hideAttributionSubviews(in: mapView)
        return mapView
    }

    func updateUIView(_ mapView: MKMapView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.hideAttributionSubviews(in: mapView)

        if mapView.mapType != styleOption.mkMapType {
            mapView.mapType = styleOption.mkMapType
        }

        if context.coordinator.lastCommandID != commandID, let cmd = cameraCommand {
            context.coordinator.lastCommandID = commandID
            switch cmd {
            case .zoomIn:
                var region = mapView.region
                region.span.latitudeDelta = max(region.span.latitudeDelta * 0.5, 0.0025)
                region.span.longitudeDelta = max(region.span.longitudeDelta * 0.5, 0.0025)
                mapView.setRegion(region, animated: true)
            case .zoomOut:
                var region = mapView.region
                region.span.latitudeDelta = min(region.span.latitudeDelta * 2.0, 2.5)
                region.span.longitudeDelta = min(region.span.longitudeDelta * 2.0, 2.5)
                mapView.setRegion(region, animated: true)
            case .setRegion(let region):
                mapView.setRegion(region, animated: true)
            case .centerOn(let coord, let delta):
                let region = MKCoordinateRegion(
                    center: coord,
                    span: MKCoordinateSpan(latitudeDelta: delta, longitudeDelta: delta)
                )
                mapView.setRegion(region, animated: true)
            }
        }

        context.coordinator.updateRoutePolylines(
            on: mapView,
            routes: visibleRoutes,
            isHighlighted: isSingleRouteFiltered
        )

        context.coordinator.updateStopAnnotations(
            on: mapView,
            stops: stops,
            selectedStopID: selectedStop?.id
        )

        context.coordinator.syncBusTargets(
            on: mapView,
            buses: buses,
            selectedBusID: selectedBusID
        )
    }

    static func dismantleUIView(_ uiView: MKMapView, coordinator: Coordinator) {
        coordinator.stopDisplayLink()
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var parent: AppleBusMapView
        var lastCommandID: Int = -1
        private weak var mapView: MKMapView?
        private var displayLink: CADisplayLink?
        private var lastTickTime: CFTimeInterval = 0

        private var currentRouteKeys: [String] = []
        private var currentHighlightState: Bool = false
        private var busAnnotationsByID: [String: BusPointAnnotation] = [:]
        private var smoothedByID: [String: SmoothedBusState] = [:]
        private var stopAnnotationsByID: [String: StopPointAnnotation] = [:]
        private var currentMapHeading: Double = 0

        init(_ parent: AppleBusMapView) {
            self.parent = parent
        }

        deinit {
            stopDisplayLink()
        }

        func attach(mapView: MKMapView) {
            self.mapView = mapView
            startDisplayLink()
        }

        func hideAttributionSubviews(in mapView: MKMapView) {
            for subview in mapView.subviews {
                let name = String(describing: type(of: subview))
                if name.contains("Attribution") || name.contains("AppleLogo") || name.contains("Logo") {
                    subview.isHidden = true
                    subview.alpha = 0
                }
            }
        }

        func mapViewDidFinishRenderingMap(_ mapView: MKMapView, fullyRendered: Bool) {
            hideAttributionSubviews(in: mapView)
        }

        private func startDisplayLink() {
            stopDisplayLink()
            let link = CADisplayLink(target: self, selector: #selector(handleFrame(_:)))
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
            link.add(to: .main, forMode: .common)
            displayLink = link
            lastTickTime = CACurrentMediaTime()
        }

        func stopDisplayLink() {
            displayLink?.invalidate()
            displayLink = nil
        }

        // Offset bus ~5m to the right-hand lane along its heading so it drives on its lane
        private func rightLaneCoordinate(lat: Double, lon: Double, course: Double) -> CLLocationCoordinate2D {
            let meters = 5.0
            let earthRadius = 6_371_000.0
            let rightBearing = (course + 90.0) * .pi / 180.0
            let latRad = lat * .pi / 180.0
            let dLat = (meters * cos(rightBearing)) / earthRadius
            let dLon = (meters * sin(rightBearing)) / (earthRadius * max(cos(latRad), 0.1))
            return CLLocationCoordinate2D(
                latitude: lat + dLat * 180.0 / .pi,
                longitude: lon + dLon * 180.0 / .pi
            )
        }

        @objc private func handleFrame(_ link: CADisplayLink) {
            guard let mapView else { return }
            let now = CACurrentMediaTime()
            let dt = min(max(now - lastTickTime, 0.001), 0.1)
            lastTickTime = now

            let earthRadius = 6_371_000.0
            let posAlpha = 1.0 - exp(-dt * 2.4)
            let courseAlpha = 1.0 - exp(-dt * 5.0)
            let selectedID = parent.selectedBusID

            for (id, var state) in smoothedByID {
                guard let ann = busAnnotationsByID[id] else { continue }

                // Continuous smooth dead-reckoning along speed + course (capped at 10s so stopped buses never drift)
                let elapsedSincePing = now - state.anchorTime
                if state.signalFresh && state.speedMps > 0.9 && elapsedSincePing < 10.0 {
                    let dist = state.speedMps * dt
                    let rad = state.targetCourse * .pi / 180.0
                    let latRad = state.targetLat * .pi / 180.0
                    state.targetLat += (dist * cos(rad) / earthRadius) * (180.0 / .pi)
                    state.targetLon += (dist * sin(rad) / (earthRadius * max(cos(latRad), 0.1))) * (180.0 / .pi)
                }

                // Exponentially smooth current position & heading toward target every 120Hz frame
                state.currentLat += (state.targetLat - state.currentLat) * posAlpha
                state.currentLon += (state.targetLon - state.currentLon) * posAlpha

                let angleDelta = ((state.targetCourse - state.currentCourse + 540.0).truncatingRemainder(dividingBy: 360.0)) - 180.0
                state.currentCourse = (state.currentCourse + angleDelta * courseAlpha + 360.0).truncatingRemainder(dividingBy: 360.0)

                smoothedByID[id] = state

                let coord = rightLaneCoordinate(lat: state.currentLat, lon: state.currentLon, course: state.currentCourse)
                ann.coordinate = coord

                if let view = mapView.view(for: ann) as? PermBusAnnotationView {
                    view.configure(
                        bus: ann.bus,
                        smoothedCourse: state.currentCourse,
                        isSelected: id == selectedID,
                        mapHeading: currentMapHeading
                    )
                }
            }
        }

        func updateRoutePolylines(on mapView: MKMapView, routes: [TrackedRoute], isHighlighted: Bool) {
            let keys = routes.map(\.rawValue)
            guard keys != currentRouteKeys || isHighlighted != currentHighlightState else { return }
            currentRouteKeys = keys
            currentHighlightState = isHighlighted

            let existing = mapView.overlays.compactMap { $0 as? DirectionalRoutePolyline }
            mapView.removeOverlays(existing)

            for route in routes {
                guard let path = RoutePathsLoader.shared.path(for: route) else { continue }
                if !path.toPerm.isEmpty {
                    let line = DirectionalRoutePolyline(coordinates: path.toPerm, count: path.toPerm.count)
                    line.route = route
                    line.isToPerm = true
                    line.isHighlighted = isHighlighted
                    mapView.addOverlay(line, level: .aboveRoads)
                }
                if !path.fromPerm.isEmpty {
                    let line = DirectionalRoutePolyline(coordinates: path.fromPerm, count: path.fromPerm.count)
                    line.route = route
                    line.isToPerm = false
                    line.isHighlighted = isHighlighted
                    mapView.addOverlay(line, level: .aboveRoads)
                }
            }
        }

        func updateStopAnnotations(on mapView: MKMapView, stops: [BusStop], selectedStopID: String?) {
            let incomingIDs = Set(stops.map(\.id))

            for (id, ann) in stopAnnotationsByID where !incomingIDs.contains(id) {
                mapView.removeAnnotation(ann)
                stopAnnotationsByID.removeValue(forKey: id)
            }

            for stop in stops {
                if let existing = stopAnnotationsByID[stop.id] {
                    if let view = mapView.view(for: existing) as? BusStopAnnotationView {
                        view.configure(isSelected: stop.id == selectedStopID)
                    }
                } else {
                    let ann = StopPointAnnotation(stop: stop)
                    stopAnnotationsByID[stop.id] = ann
                    mapView.addAnnotation(ann)
                }
            }
        }

        func syncBusTargets(on mapView: MKMapView, buses: [BusVehicle], selectedBusID: String?) {
            let incomingIDs = Set(buses.map(\.id))
            let nowMono = CACurrentMediaTime()
            let nowDate = Date()

            for (id, ann) in busAnnotationsByID where !incomingIDs.contains(id) {
                mapView.removeAnnotation(ann)
                busAnnotationsByID.removeValue(forKey: id)
                smoothedByID.removeValue(forKey: id)
            }

            for bus in buses {
                let fresh = nowDate.timeIntervalSince(bus.deviceTime) < 75
                let speedMps = Double(bus.speed) / 3.6

                if let existingAnn = busAnnotationsByID[bus.id], var state = smoothedByID[bus.id] {
                    existingAnn.bus = bus
                    let moved = abs(state.lastRawLat - bus.latitude) > 1e-6 || abs(state.lastRawLon - bus.longitude) > 1e-6
                    if moved {
                        // Snap only if teleported > 1.5 km; otherwise glide smoothly
                        let distMeters = CLLocation(latitude: state.currentLat, longitude: state.currentLon)
                            .distance(from: CLLocation(latitude: bus.latitude, longitude: bus.longitude))
                        if distMeters > 1500 {
                            state.currentLat = bus.latitude
                            state.currentLon = bus.longitude
                            state.currentCourse = bus.course
                        }
                        state.targetLat = bus.latitude
                        state.targetLon = bus.longitude
                        state.lastRawLat = bus.latitude
                        state.lastRawLon = bus.longitude
                        state.anchorTime = nowMono
                    }
                    state.targetCourse = bus.course
                    state.speedMps = speedMps
                    state.signalFresh = fresh
                    smoothedByID[bus.id] = state

                    if let view = mapView.view(for: existingAnn) as? PermBusAnnotationView {
                        view.configure(
                            bus: bus,
                            smoothedCourse: state.currentCourse,
                            isSelected: bus.id == selectedBusID,
                            mapHeading: currentMapHeading,
                            force: true
                        )
                    }
                } else {
                    let laneCoord = rightLaneCoordinate(lat: bus.latitude, lon: bus.longitude, course: bus.course)
                    let ann = BusPointAnnotation(bus: bus, laneCoordinate: laneCoord)
                    busAnnotationsByID[bus.id] = ann
                    smoothedByID[bus.id] = SmoothedBusState(
                        currentLat: bus.latitude,
                        currentLon: bus.longitude,
                        currentCourse: bus.course,
                        targetLat: bus.latitude,
                        targetLon: bus.longitude,
                        targetCourse: bus.course,
                        speedMps: speedMps,
                        lastRawLat: bus.latitude,
                        lastRawLon: bus.longitude,
                        anchorTime: nowMono,
                        signalFresh: fresh
                    )
                    mapView.addAnnotation(ann)
                }
            }
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            guard let line = overlay as? DirectionalRoutePolyline else {
                return MKOverlayRenderer(overlay: overlay)
            }
            let renderer = MKPolylineRenderer(polyline: line)
            let alpha: CGFloat = line.isHighlighted ? 0.92 : 0.72
            let uiColor: UIColor

            switch (line.route, line.isToPerm) {
            case (.r530, true):
                uiColor = UIColor(red: 0.145, green: 0.388, blue: 0.922, alpha: alpha)
            case (.r530, false):
                uiColor = UIColor(red: 0.024, green: 0.714, blue: 0.831, alpha: alpha)
            case (.r175, true):
                uiColor = UIColor(red: 0.918, green: 0.345, blue: 0.047, alpha: alpha)
            case (.r175, false):
                uiColor = UIColor(red: 0.961, green: 0.620, blue: 0.043, alpha: alpha)
            case (.r153, true):
                uiColor = UIColor(red: 0.086, green: 0.639, blue: 0.290, alpha: alpha)
            case (.r153, false):
                uiColor = UIColor(red: 0.063, green: 0.725, blue: 0.506, alpha: alpha)
            }

            renderer.strokeColor = uiColor
            renderer.lineWidth = line.isHighlighted ? 4.2 : 3.2
            renderer.lineCap = .round
            renderer.lineJoin = .round
            return renderer
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if let busAnn = annotation as? BusPointAnnotation {
                let id = "Perm3DBusMarker"
                let view = (mapView.dequeueReusableAnnotationView(withIdentifier: id) as? PermBusAnnotationView)
                    ?? PermBusAnnotationView(annotation: busAnn, reuseIdentifier: id)
                view.annotation = busAnn
                let course = smoothedByID[busAnn.busID]?.currentCourse ?? busAnn.bus.course
                view.configure(bus: busAnn.bus, smoothedCourse: course, isSelected: busAnn.busID == parent.selectedBusID, mapHeading: currentMapHeading, force: true)
                return view
            }
            if let stopAnn = annotation as? StopPointAnnotation {
                let id = "PermStopMarker"
                let view = (mapView.dequeueReusableAnnotationView(withIdentifier: id) as? BusStopAnnotationView)
                    ?? BusStopAnnotationView(annotation: stopAnn, reuseIdentifier: id)
                view.annotation = stopAnn
                view.configure(isSelected: stopAnn.stop.id == parent.selectedStop?.id)
                return view
            }
            return nil
        }

        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            mapView.deselectAnnotation(view.annotation, animated: false)
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.impactOccurred()

            if let busAnn = view.annotation as? BusPointAnnotation {
                DispatchQueue.main.async {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                        self.parent.selectedStop = nil
                        self.parent.selectedBusID = busAnn.busID
                    }
                }
            } else if let stopAnn = view.annotation as? StopPointAnnotation {
                DispatchQueue.main.async {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                        self.parent.selectedBusID = nil
                        self.parent.selectedStop = stopAnn.stop
                    }
                }
            }
        }

        func mapViewDidChangeVisibleRegion(_ mapView: MKMapView) {
            let newHeading = mapView.camera.heading
            if abs(newHeading - currentMapHeading) > 1.0 {
                currentMapHeading = newHeading
                for (id, ann) in busAnnotationsByID {
                    if let view = mapView.view(for: ann) as? PermBusAnnotationView {
                        let course = smoothedByID[id]?.currentCourse ?? ann.bus.course
                        view.configure(bus: ann.bus, smoothedCourse: course, isSelected: id == parent.selectedBusID, mapHeading: newHeading)
                    }
                }
            }
        }
    }
}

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

/// Draws sleek Yandex-style bordered route ribbons offset perpendicular to travel direction
/// in screen space so opposite directions ALWAYS appear side-by-side without overlapping at ANY zoom!
private final class ParallelRoutePolylineRenderer: MKPolylineRenderer {
    let innerColor: UIColor
    let casingColor: UIColor
    let innerWidthPt: CGFloat
    let casingExtraPt: CGFloat
    let screenRightOffsetPt: CGFloat

    init(
        polyline: MKPolyline,
        innerColor: UIColor,
        casingColor: UIColor,
        innerWidthPt: CGFloat,
        casingExtraPt: CGFloat = 2.6,
        screenRightOffsetPt: CGFloat = 2.5
    ) {
        self.innerColor = innerColor
        self.casingColor = casingColor
        self.innerWidthPt = innerWidthPt
        self.casingExtraPt = casingExtraPt
        self.screenRightOffsetPt = screenRightOffsetPt
        super.init(polyline: polyline)
    }

    override func draw(_ mapRect: MKMapRect, zoomScale: MKZoomScale, in context: CGContext) {
        let count = polyline.pointCount
        guard count >= 2 else { return }

        let mapPoints = polyline.points()
        let offsetInRendererUnits = screenRightOffsetPt / zoomScale
        let casingWidth = (innerWidthPt + casingExtraPt) / zoomScale
        let innerWidth = innerWidthPt / zoomScale

        // Convert MKMapPoints to renderer CGPoints
        var pts = [CGPoint]()
        pts.reserveCapacity(count)
        for i in 0..<count {
            pts.append(point(for: mapPoints[i]))
        }

        // Offset each vertex perpendicularly to the RIGHT of travel direction so opposite lanes sit side-by-side
        let shiftedPath = CGMutablePath()
        for i in 0..<count {
            let pPrev = pts[max(0, i - 1)]
            let pNext = pts[min(count - 1, i + 1)]
            let dx = pNext.x - pPrev.x
            let dy = pNext.y - pPrev.y
            let len = hypot(dx, dy)

            let shifted: CGPoint
            if len > 1e-6 {
                // In CoreGraphics / MKMapPoint (x=East, y=South), right-hand normal of (dx, dy) is (-dy, dx)
                let nx = -dy / len
                let ny = dx / len
                shifted = CGPoint(
                    x: pts[i].x + nx * offsetInRendererUnits,
                    y: pts[i].y + ny * offsetInRendererUnits
                )
            } else {
                shifted = pts[i]
            }

            if i == 0 {
                shiftedPath.move(to: shifted)
            } else {
                shiftedPath.addLine(to: shifted)
            }
        }

        context.saveGState()
        context.setLineCap(.round)
        context.setLineJoin(.round)

        // 1. Dark outer casing
        context.addPath(shiftedPath)
        context.setStrokeColor(casingColor.cgColor)
        context.setLineWidth(casingWidth)
        context.strokePath()

        // 2. Vibrant inner route ribbon
        context.addPath(shiftedPath)
        context.setStrokeColor(innerColor.cgColor)
        context.setLineWidth(innerWidth)
        context.strokePath()

        context.restoreGState()
    }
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

private final class BusStop3DAnnotationView: MKAnnotationView {
    private var hostingController: UIHostingController<PermBusStop3DView>?
    private var lastSelected: Bool?

    func configure(isSelected: Bool) {
        if lastSelected == isSelected, hostingController != nil {
            return
        }
        lastSelected = isSelected

        let root = PermBusStop3DView(isSelected: isSelected)
        if let host = hostingController {
            host.rootView = root
        } else {
            let host = UIHostingController(rootView: root)
            host.view.backgroundColor = .clear
            host.view.isUserInteractionEnabled = false
            addSubview(host.view)
            hostingController = host
        }

        let size = CGSize(width: 32, height: 32)
        hostingController?.view.frame = CGRect(origin: .zero, size: size)
        self.frame = CGRect(origin: .zero, size: size)
        self.centerOffset = CGPoint(x: 0, y: -4)
        self.backgroundColor = .clear
        self.canShowCallout = false
        self.displayPriority = .defaultLow
        self.zPriority = isSelected ? .defaultSelected : .min
    }
}

private final class MinimalUserAnnotationView: MKAnnotationView {
    private var hostingController: UIHostingController<MinimalUserPersonView>?

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        setup()
    }

    required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
        setup()
    }

    private func setup() {
        let host = UIHostingController(rootView: MinimalUserPersonView())
        host.view.backgroundColor = .clear
        host.view.isUserInteractionEnabled = false
        let size = CGSize(width: 36, height: 36)
        host.view.frame = CGRect(origin: .zero, size: size)
        addSubview(host.view)
        hostingController = host

        self.frame = CGRect(origin: .zero, size: size)
        self.centerOffset = CGPoint(x: 0, y: -4)
        self.backgroundColor = .clear
        self.canShowCallout = false
        self.displayPriority = .required
        self.zPriority = .defaultSelected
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

                let elapsedSincePing = now - state.anchorTime
                if state.signalFresh && state.speedMps > 0.9 && elapsedSincePing < 10.0 {
                    let dist = state.speedMps * dt
                    let rad = state.targetCourse * .pi / 180.0
                    let latRad = state.targetLat * .pi / 180.0
                    state.targetLat += (dist * cos(rad) / earthRadius) * (180.0 / .pi)
                    state.targetLon += (dist * sin(rad) / (earthRadius * max(cos(latRad), 0.1))) * (180.0 / .pi)
                }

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
                    if let view = mapView.view(for: existing) as? BusStop3DAnnotationView {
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

            let alpha: CGFloat = line.isHighlighted ? 0.96 : 0.85
            let innerColor: UIColor
            let casingColor: UIColor

            switch (line.route, line.isToPerm) {
            case (.r530, true):
                // Yandex-style light icy blue (в Пермь) + deep royal casing
                innerColor = UIColor(red: 0.725, green: 0.835, blue: 1.000, alpha: alpha)
                casingColor = UIColor(red: 0.114, green: 0.306, blue: 0.847, alpha: alpha)
            case (.r530, false):
                // Yandex-style vivid royal blue (из Перми -> Добрянка) + dark navy casing
                innerColor = UIColor(red: 0.114, green: 0.388, blue: 1.000, alpha: alpha)
                casingColor = UIColor(red: 0.043, green: 0.165, blue: 0.478, alpha: alpha)
            case (.r175, true):
                innerColor = UIColor(red: 0.992, green: 0.729, blue: 0.455, alpha: alpha)
                casingColor = UIColor(red: 0.604, green: 0.204, blue: 0.071, alpha: alpha)
            case (.r175, false):
                innerColor = UIColor(red: 0.976, green: 0.451, blue: 0.086, alpha: alpha)
                casingColor = UIColor(red: 0.486, green: 0.176, blue: 0.071, alpha: alpha)
            case (.r153, true):
                innerColor = UIColor(red: 0.525, green: 0.937, blue: 0.675, alpha: alpha)
                casingColor = UIColor(red: 0.086, green: 0.396, blue: 0.204, alpha: alpha)
            case (.r153, false):
                innerColor = UIColor(red: 0.063, green: 0.725, blue: 0.506, alpha: alpha)
                casingColor = UIColor(red: 0.024, green: 0.373, blue: 0.275, alpha: alpha)
            }

            let innerWidth: CGFloat = line.isHighlighted ? 4.2 : 3.2
            let offsetPt: CGFloat = line.isHighlighted ? 3.2 : 2.5

            return ParallelRoutePolylineRenderer(
                polyline: line,
                innerColor: innerColor,
                casingColor: casingColor,
                innerWidthPt: innerWidth,
                casingExtraPt: 2.6,
                screenRightOffsetPt: offsetPt
            )
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if annotation is MKUserLocation {
                let id = "MinimalUserPerson"
                let view = (mapView.dequeueReusableAnnotationView(withIdentifier: id) as? MinimalUserAnnotationView)
                    ?? MinimalUserAnnotationView(annotation: annotation, reuseIdentifier: id)
                view.annotation = annotation
                return view
            }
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
                let id = "Perm3DStopMarker"
                let view = (mapView.dequeueReusableAnnotationView(withIdentifier: id) as? BusStop3DAnnotationView)
                    ?? BusStop3DAnnotationView(annotation: stopAnn, reuseIdentifier: id)
                view.annotation = stopAnn
                view.configure(isSelected: stopAnn.stop.id == parent.selectedStop?.id)
                return view
            }
            return nil
        }

        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            mapView.deselectAnnotation(view.annotation, animated: false)
            guard !(view.annotation is MKUserLocation) else { return }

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

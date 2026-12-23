import SwiftUI
import MapKit

/// Direct zero-lag 120Hz camera controller driving MKMapView.camera in log-distance space
/// via CADisplayLink so rapid +/- taps compound instantaneously with zero animation restart lag.
@MainActor
final class MapCameraController: NSObject, ObservableObject {
    weak var mapView: MKMapView?
    private var targetDistance: CLLocationDistance?
    private var zoomDisplayLink: CADisplayLink?
    private var lastFrameTime: CFTimeInterval = 0
    private let haptic = UIImpactFeedbackGenerator(style: .light)

    var minDistance: CLLocationDistance = 180
    private let maxDistance: CLLocationDistance = 320_000

    func zoomIn() {
        applyZoom(factor: 0.45)
    }

    func zoomOut() {
        applyZoom(factor: 2.22)
    }

    func cancelZoomAnimation() {
        targetDistance = nil
        zoomDisplayLink?.invalidate()
        zoomDisplayLink = nil
    }

    private func applyZoom(factor: Double) {
        guard let mapView else { return }
        haptic.impactOccurred(intensity: 0.6)

        let base = targetDistance ?? mapView.camera.centerCoordinateDistance
        let next = min(max(base * factor, minDistance), maxDistance)
        targetDistance = next

        if zoomDisplayLink == nil {
            lastFrameTime = CACurrentMediaTime()
            let link = CADisplayLink(target: self, selector: #selector(stepZoom(_:)))
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
            link.add(to: .main, forMode: .common)
            zoomDisplayLink = link
        }
    }

    @objc private func stepZoom(_ link: CADisplayLink) {
        guard let mapView, let target = targetDistance else {
            cancelZoomAnimation()
            return
        }

        let now = CACurrentMediaTime()
        let dt = min(max(now - lastFrameTime, 0.001), 0.05)
        lastFrameTime = now

        let current = max(mapView.camera.centerCoordinateDistance, 1.0)
        let currentLog = log(current)
        let targetLog = log(target)
        let diff = targetLog - currentLog

        let cam = mapView.camera.copy() as! MKMapCamera
        if abs(diff) < 0.003 {
            cam.centerCoordinateDistance = target
            mapView.camera = cam
            cancelZoomAnimation()
            return
        }

        // Snappy 120Hz exponential decay in log space — instant response on rapid taps
        let alpha = 1.0 - exp(-dt * 18.0)
        let nextDistance = exp(currentLog + diff * alpha)
        cam.centerCoordinateDistance = nextDistance
        mapView.camera = cam
    }

    func setRegion(_ region: MKCoordinateRegion) {
        cancelZoomAnimation()
        mapView?.setRegion(region, animated: true)
    }

    func center(on coordinate: CLLocationCoordinate2D, distance: CLLocationDistance = 2200) {
        guard let mapView else { return }
        cancelZoomAnimation()
        let cam = mapView.camera.copy() as! MKMapCamera
        cam.centerCoordinate = coordinate
        cam.centerCoordinateDistance = distance
        mapView.setCamera(cam, animated: true)
    }
}

private final class DirectionalRoutePolyline: MKPolyline {
    var route: TrackedRoute = .r530
    var isToPerm: Bool = true
    var isHighlighted: Bool = false
}

/// Draws sleek bordered route ribbons offset perpendicular to travel direction in screen space
/// so opposite directions ALWAYS appear side-by-side without overlapping at ANY zoom!
/// Inherits directly from MKOverlayRenderer (calling super.init(overlay:)) to avoid
/// MKPolylineRenderer's ObjC initWithPolyline -> initWithOverlay dynamic dispatch trap.
private final class ParallelRoutePolylineRenderer: MKOverlayRenderer {
    private let routePolyline: MKPolyline?
    private let innerCGColor: CGColor
    private let casingCGColor: CGColor
    private let innerWidthPt: CGFloat
    private let casingExtraPt: CGFloat
    private let screenRightOffsetPt: CGFloat

    override init(overlay: MKOverlay) {
        self.routePolyline = overlay as? MKPolyline
        self.innerCGColor = UIColor.systemBlue.cgColor
        self.casingCGColor = UIColor.black.cgColor
        self.innerWidthPt = 3.2
        self.casingExtraPt = 2.6
        self.screenRightOffsetPt = 2.5
        super.init(overlay: overlay)
    }

    init(
        polyline: MKPolyline,
        innerColor: UIColor,
        casingColor: UIColor,
        innerWidthPt: CGFloat,
        casingExtraPt: CGFloat = 2.6,
        screenRightOffsetPt: CGFloat = 2.5
    ) {
        self.routePolyline = polyline
        self.innerCGColor = innerColor.cgColor
        self.casingCGColor = casingColor.cgColor
        self.innerWidthPt = innerWidthPt
        self.casingExtraPt = casingExtraPt
        self.screenRightOffsetPt = screenRightOffsetPt
        super.init(overlay: polyline)
    }

    override func draw(_ mapRect: MKMapRect, zoomScale: MKZoomScale, in context: CGContext) {
        guard let routePolyline else { return }
        let count = routePolyline.pointCount
        guard count >= 2, zoomScale > 0 else { return }

        let mapPoints = routePolyline.points()
        let offsetInRendererUnits = screenRightOffsetPt / zoomScale
        let casingWidth = (innerWidthPt + casingExtraPt) / zoomScale
        let innerWidth = innerWidthPt / zoomScale

        var pts = [CGPoint]()
        pts.reserveCapacity(count)
        for i in 0..<count {
            pts.append(point(for: mapPoints[i]))
        }

        let shiftedPath = CGMutablePath()
        for i in 0..<count {
            let pPrev = pts[max(0, i - 1)]
            let pNext = pts[min(count - 1, i + 1)]
            let dx = pNext.x - pPrev.x
            let dy = pNext.y - pPrev.y
            let len = hypot(dx, dy)

            let shifted: CGPoint
            if len > 1e-6 {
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

        context.addPath(shiftedPath)
        context.setStrokeColor(casingCGColor)
        context.setLineWidth(casingWidth)
        context.strokePath()

        context.addPath(shiftedPath)
        context.setStrokeColor(innerCGColor)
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
    private static let normalImage: UIImage = renderShelterImage(size: 22, isSelected: false)
    private static let selectedImage: UIImage = renderShelterImage(size: 29, isSelected: true)

    private static func renderShelterImage(size: CGFloat, isSelected: Bool) -> UIImage {
        let canvasSide: CGFloat = 34
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3.0
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: canvasSide, height: canvasSide), format: format)

        return renderer.image { ctx in
            let cg = ctx.cgContext
            let offset = (canvasSide - size) / 2.0
            let w = size
            let h = size

            // Ground shadow
            cg.setFillColor(UIColor.black.withAlphaComponent(0.36).cgColor)
            cg.fillEllipse(in: CGRect(
                x: offset + w * 0.04,
                y: offset + h * 0.76,
                width: w * 0.92,
                height: h * 0.22
            ))

            if isSelected {
                cg.setShadow(offset: CGSize(width: 0, height: 1), blur: 3.5, color: UIColor(red: 0.89, green: 0.118, blue: 0.141, alpha: 0.70).cgColor)
            } else {
                cg.setShadow(offset: CGSize(width: 0, height: 1), blur: 1.5, color: UIColor.black.withAlphaComponent(0.30).cgColor)
            }

            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: offset + w * x, y: offset + h * y)
            }

            // Glass wall
            let glass = CGMutablePath()
            glass.move(to: pt(0.16, 0.34))
            glass.addLine(to: pt(0.80, 0.20))
            glass.addLine(to: pt(0.80, 0.78))
            glass.addLine(to: pt(0.16, 0.90))
            glass.closeSubpath()
            cg.addPath(glass)
            cg.setFillColor(UIColor(red: 0.52, green: 0.74, blue: 0.94, alpha: 0.78).cgColor)
            cg.fillPath()
            cg.addPath(glass)
            cg.setStrokeColor(UIColor(red: 0.18, green: 0.22, blue: 0.28, alpha: 1.0).cgColor)
            cg.setLineWidth(1.1)
            cg.strokePath()

            // Wooden bench
            let bench = CGMutablePath()
            bench.move(to: pt(0.24, 0.72))
            bench.addLine(to: pt(0.72, 0.62))
            bench.addLine(to: pt(0.77, 0.67))
            bench.addLine(to: pt(0.29, 0.77))
            bench.closeSubpath()
            cg.addPath(bench)
            cg.setFillColor(UIColor(red: 0.86, green: 0.56, blue: 0.28, alpha: 1.0).cgColor)
            cg.fillPath()

            // Metal pillars
            cg.setStrokeColor(UIColor(red: 0.16, green: 0.20, blue: 0.26, alpha: 1.0).cgColor)
            cg.setLineWidth(1.4)
            cg.move(to: pt(0.16, 0.33)); cg.addLine(to: pt(0.16, 0.90))
            cg.move(to: pt(0.48, 0.27)); cg.addLine(to: pt(0.48, 0.84))
            cg.move(to: pt(0.80, 0.20)); cg.addLine(to: pt(0.80, 0.78))
            cg.strokePath()

            // Charcoal 3D roof
            let roof = CGMutablePath()
            roof.move(to: pt(0.06, 0.29))
            roof.addLine(to: pt(0.78, 0.12))
            roof.addLine(to: pt(0.94, 0.22))
            roof.addLine(to: pt(0.24, 0.39))
            roof.closeSubpath()
            cg.addPath(roof)
            cg.setFillColor(UIColor(red: 0.22, green: 0.26, blue: 0.32, alpha: 1.0).cgColor)
            cg.fillPath()
            cg.addPath(roof)
            cg.setStrokeColor(UIColor.white.withAlphaComponent(0.65).cgColor)
            cg.setLineWidth(0.8)
            cg.strokePath()

            // Perm red front fascia
            let fascia = CGMutablePath()
            fascia.move(to: pt(0.24, 0.39))
            fascia.addLine(to: pt(0.94, 0.22))
            fascia.addLine(to: pt(0.94, 0.30))
            fascia.addLine(to: pt(0.24, 0.47))
            fascia.closeSubpath()
            cg.addPath(fascia)
            cg.setFillColor(UIColor(red: 0.89, green: 0.118, blue: 0.141, alpha: 1.0).cgColor)
            cg.fillPath()
        }
    }

    func configure(isSelected: Bool) {
        self.image = isSelected ? Self.selectedImage : Self.normalImage
        self.centerOffset = CGPoint(x: 0, y: -4)
        self.backgroundColor = .clear
        self.canShowCallout = false
        self.displayPriority = .defaultLow
        self.zPriority = isSelected ? .defaultSelected : .min
    }
}

private final class MinimalUserAnnotationView: MKAnnotationView {
    // Pure CoreGraphics @3x pin image so UIHostingController safe-area insets NEVER shift the GPS position on zoom!
    // Canvas: 32x34 pt; pin tip sits at EXACTLY (16, 30) -> centerOffset = (0, -(30 - 17)) = (0, -13).
    private static let pinTipY: CGFloat = 30.0
    private static let canvasSize = CGSize(width: 32, height: 34)
    private static let pinImage: UIImage = renderUserPinImage()

    private let pulseLayer = CAShapeLayer()

    private static func renderUserPinImage() -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3.0
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: canvasSize, format: format)

        return renderer.image { ctx in
            let cg = ctx.cgContext
            let cx = canvasSize.width / 2.0
            let pinW: CGFloat = 22.0
            let r: CGFloat = pinW * 0.46 // 10.12
            let cy: CGFloat = 12.2
            let tipY: CGFloat = pinTipY

            // Subtle ground dot shadow right at the exact GPS tip
            cg.setFillColor(UIColor.black.withAlphaComponent(0.32).cgColor)
            cg.fillEllipse(in: CGRect(x: cx - 5.5, y: tipY - 2.2, width: 11.0, height: 4.4))

            // Teardrop silhouette path with tip strictly at (cx, tipY)
            let startAngle = CGFloat(32.0 * .pi / 180.0)
            let endAngle = CGFloat(148.0 * .pi / 180.0)
            let lx = cx + r * cos(endAngle)
            let ly = cy + r * sin(endAngle)

            let teardrop = CGMutablePath()
            teardrop.addArc(
                center: CGPoint(x: cx, y: cy),
                radius: r,
                startAngle: endAngle,
                endAngle: startAngle,
                clockwise: false
            )
            teardrop.addCurve(
                to: CGPoint(x: cx, y: tipY),
                control1: CGPoint(x: cx + r * 0.56, y: cy + r * 1.05),
                control2: CGPoint(x: cx + r * 0.14, y: tipY - r * 0.14)
            )
            teardrop.addCurve(
                to: CGPoint(x: lx, y: ly),
                control1: CGPoint(x: cx - r * 0.14, y: tipY - r * 0.14),
                control2: CGPoint(x: cx - r * 0.56, y: cy + r * 1.05)
            )
            teardrop.closeSubpath()

            // Drop shadow + Perm red gradient fill
            cg.saveGState()
            cg.setShadow(offset: CGSize(width: 0, height: 1.5), blur: 2.5, color: UIColor.black.withAlphaComponent(0.35).cgColor)
            cg.addPath(teardrop)
            cg.setFillColor(UIColor(red: 0.89, green: 0.118, blue: 0.141, alpha: 1.0).cgColor)
            cg.fillPath()
            cg.restoreGState()

            cg.saveGState()
            cg.addPath(teardrop)
            cg.clip()
            let colors = [
                UIColor(red: 0.96, green: 0.17, blue: 0.21, alpha: 1.0).cgColor,
                UIColor(red: 0.72, green: 0.06, blue: 0.10, alpha: 1.0).cgColor
            ] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                cg.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: cx - r, y: cy - r),
                    end: CGPoint(x: cx + r, y: tipY),
                    options: []
                )
            }
            cg.restoreGState()

            // Crisp white outer stroke
            cg.addPath(teardrop)
            cg.setStrokeColor(UIColor.white.cgColor)
            cg.setLineWidth(1.7)
            cg.strokePath()

            // White inner circle
            let innerR: CGFloat = 6.7
            let innerRect = CGRect(x: cx - innerR, y: cy - innerR, width: innerR * 2, height: innerR * 2)
            cg.setFillColor(UIColor.white.cgColor)
            cg.fillEllipse(in: innerRect)

            // Minimalist Perm-red person silhouette clipped inside the white circle
            cg.saveGState()
            cg.addEllipse(in: innerRect)
            cg.clip()

            let deepRed = UIColor(red: 0.72, green: 0.06, blue: 0.10, alpha: 1.0).cgColor
            cg.setFillColor(deepRed)
            // Head
            let headR: CGFloat = 2.55
            cg.fillEllipse(in: CGRect(x: cx - headR, y: cy - 4.3, width: headR * 2, height: headR * 2))
            // Shoulders arc
            cg.fillEllipse(in: CGRect(x: cx - 5.4, y: cy + 1.4, width: 10.8, height: 7.4))
            cg.restoreGState()
        }
    }

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        setup()
    }

    required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
        setup()
    }

    private func setup() {
        self.image = Self.pinImage
        self.bounds = CGRect(origin: .zero, size: Self.canvasSize)
        // Pin tip is at y = 30.0 in a 34.0-tall view (center y = 17.0) => exact offset = -(30 - 17) = -13.0
        self.centerOffset = CGPoint(x: 0, y: -(Self.pinTipY - Self.canvasSize.height / 2.0))
        self.backgroundColor = .clear
        self.canShowCallout = false
        self.displayPriority = .required
        self.zPriority = .defaultSelected

        // Subtle GPS pulse ring centered STRICTLY at the pin tip (16, 30)
        let ringRect = CGRect(x: -9, y: -4.5, width: 18, height: 9)
        pulseLayer.path = UIBezierPath(ovalIn: ringRect).cgPath
        pulseLayer.position = CGPoint(x: Self.canvasSize.width / 2.0, y: Self.pinTipY)
        pulseLayer.fillColor = UIColor(red: 0.96, green: 0.17, blue: 0.21, alpha: 0.24).cgColor
        pulseLayer.strokeColor = UIColor(red: 0.96, green: 0.17, blue: 0.21, alpha: 0.60).cgColor
        pulseLayer.lineWidth = 0.9
        layer.insertSublayer(pulseLayer, at: 0)
        startPulse()
    }

    private func startPulse() {
        pulseLayer.removeAnimation(forKey: "gpsPulse")
        let scale = CABasicAnimation(keyPath: "transform.scale")
        scale.fromValue = 0.78
        scale.toValue = 1.35

        let opacity = CABasicAnimation(keyPath: "opacity")
        opacity.fromValue = 0.85
        opacity.toValue = 0.20

        let group = CAAnimationGroup()
        group.animations = [scale, opacity]
        group.duration = 1.8
        group.autoreverses = true
        group.repeatCount = .infinity
        group.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        group.isRemovedOnCompletion = false
        pulseLayer.add(group, forKey: "gpsPulse")
    }
}

struct AppleBusMapView: UIViewRepresentable {
    let styleOption: MapStyleOption
    let buses: [BusVehicle]
    let stops: [BusStop]
    let visibleRoutes: [TrackedRoute]
    let isSingleRouteFiltered: Bool
    let cameraController: MapCameraController
    @Binding var selectedBusID: String?
    @Binding var selectedStop: BusStop?

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView()
        mapView.delegate = context.coordinator
        applyStyle(styleOption, to: mapView, coordinator: context.coordinator)
        mapView.showsUserLocation = true
        mapView.showsCompass = false
        mapView.showsScale = false
        mapView.isRotateEnabled = true
        mapView.isPitchEnabled = false
        mapView.setRegion(BusMapViewModel.defaultRegion, animated: false)
        cameraController.mapView = mapView
        cameraController.minDistance = styleOption.minZoomDistance
        context.coordinator.attach(mapView: mapView)
        context.coordinator.hideAttributionSubviews(in: mapView)
        return mapView
    }

    func updateUIView(_ mapView: MKMapView, context: Context) {
        context.coordinator.parent = self
        if cameraController.mapView !== mapView {
            cameraController.mapView = mapView
        }
        cameraController.minDistance = styleOption.minZoomDistance
        context.coordinator.hideAttributionSubviews(in: mapView)

        if context.coordinator.appliedStyle != styleOption {
            applyStyle(styleOption, to: mapView, coordinator: context.coordinator)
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

    private func applyStyle(_ style: MapStyleOption, to mapView: MKMapView, coordinator: Coordinator) {
        coordinator.appliedStyle = style
        mapView.preferredConfiguration = style.mapConfiguration
        mapView.overrideUserInterfaceStyle = style.mapInterfaceStyle
        mapView.cameraZoomRange = MKMapView.CameraZoomRange(
            minCenterCoordinateDistance: style.minZoomDistance,
            maxCenterCoordinateDistance: 350_000
        )
        // If switching into Hybrid while zoomed closer than satellite tiles support, gently back out to crisp detail
        if style == .hybrid && mapView.camera.centerCoordinateDistance < style.minZoomDistance {
            let cam = mapView.camera.copy() as! MKMapCamera
            cam.centerCoordinateDistance = style.minZoomDistance
            mapView.setCamera(cam, animated: true)
        }
    }

    static func dismantleUIView(_ uiView: MKMapView, coordinator: Coordinator) {
        coordinator.stopDisplayLink()
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var parent: AppleBusMapView
        var appliedStyle: MapStyleOption?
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

            let alpha: CGFloat = line.isHighlighted ? 0.96 : 0.88
            let innerColor: UIColor
            let casingColor: UIColor

            if !line.isHighlighted {
                // In "Все" mode, all routes are rendered in Perm Red (paired light/rich red so opposite directions stay distinct)
                if line.isToPerm {
                    innerColor = UIColor(red: 1.000, green: 0.480, blue: 0.500, alpha: alpha)
                    casingColor = UIColor(red: 0.620, green: 0.060, blue: 0.090, alpha: alpha)
                } else {
                    innerColor = UIColor(red: 0.890, green: 0.118, blue: 0.141, alpha: alpha)
                    casingColor = UIColor(red: 0.430, green: 0.035, blue: 0.055, alpha: alpha)
                }
            } else {
                switch (line.route, line.isToPerm) {
                case (.r530, true):
                    innerColor = UIColor(red: 0.725, green: 0.835, blue: 1.000, alpha: alpha)
                    casingColor = UIColor(red: 0.114, green: 0.306, blue: 0.847, alpha: alpha)
                case (.r530, false):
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

        func mapView(_ mapView: MKMapView, regionWillChangeAnimated animated: Bool) {
            // If user starts pinching/panning manually, cancel programmatic +/- zoom immediately
            if let gestureRecognizers = mapView.subviews.first?.gestureRecognizers,
               gestureRecognizers.contains(where: { $0.state == .began || $0.state == .changed }) {
                Task { @MainActor in
                    self.parent.cameraController.cancelZoomAnimation()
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

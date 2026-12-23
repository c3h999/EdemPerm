import SwiftUI
import MapKit

struct ContentView: View {
    @StateObject private var viewModel = BusMapViewModel()
    @StateObject private var locationManager = LocationManager()
    @Environment(\.scenePhase) private var scenePhase

    @AppStorage("appTheme") private var appThemeRaw: String = AppThemeOption.auto.rawValue
    @AppStorage("mapStyle") private var mapStyleRaw: String = MapStyleOption.standard.rawValue
    @AppStorage("showRouteLines") private var showRouteLines: Bool = true

    @Namespace private var mapScope

    @State private var selectedTab: AppTab = .map
    @State private var cameraPosition: MapCameraPosition = .region(BusMapViewModel.defaultRegion)
    @State private var currentRegion: MKCoordinateRegion = BusMapViewModel.defaultRegion
    @State private var regionVersion: Int = 0
    @State private var weather: WeatherInfo? = nil
    @State private var showWeatherDetails: Bool = false

    private let permRed = Color(red: 0.89, green: 0.118, blue: 0.141)

    private var currentTheme: AppThemeOption {
        AppThemeOption(rawValue: appThemeRaw) ?? .auto
    }

    private var currentMapStyle: MapStyleOption {
        MapStyleOption(rawValue: mapStyleRaw) ?? .standard
    }

    private var visibleRoutesForLines: [TrackedRoute] {
        guard showRouteLines else { return [] }
        if let active = viewModel.activeFilter {
            return [active]
        }
        return TrackedRoute.allCases
    }

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch selectedTab {
                case .map:
                    mapTabView
                case .routes:
                    routesTabView
                case .schedule:
                    ScheduleView()
                case .settings:
                    SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            BottomTabBar(
                selectedTab: $selectedTab,
                activeBusCount: viewModel.allBuses.count
            )
            .padding(.horizontal, 12)
            .padding(.bottom, 6)
        }
        .preferredColorScheme(currentTheme.colorScheme)
        .onAppear {
            locationManager.requestPermissionAndStart()
            viewModel.startPolling()
            Task {
                weather = await WeatherService.shared.fetchPermWeather()
            }
        }
        .onDisappear {
            viewModel.stopPolling()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                viewModel.startPolling()
                Task {
                    weather = await WeatherService.shared.fetchPermWeather()
                }
            } else if newPhase == .background {
                viewModel.stopPolling()
            }
        }
    }

    // MARK: - Map Tab

    private var mapTabView: some View {
        ZStack {
            if currentMapStyle.isCustomTileMap {
                TileMapView(
                    styleOption: currentMapStyle,
                    buses: viewModel.filteredBuses,
                    visibleRoutes: visibleRoutesForLines,
                    isSingleRouteFiltered: viewModel.activeFilter != nil,
                    selectedBusID: $viewModel.selectedBusID,
                    region: $currentRegion,
                    regionVersion: regionVersion
                )
                .ignoresSafeArea()
            } else {
                Map(position: $cameraPosition, scope: mapScope) {
                    UserAnnotation()

                    // Route polylines (530, 175, 153)
                    ForEach(visibleRoutesForLines) { route in
                        let coords = RoutePathsLoader.shared.coordinates(for: route)
                        if !coords.isEmpty {
                            MapPolyline(coordinates: coords)
                                .stroke(
                                    route.color.opacity(viewModel.activeFilter == nil ? 0.65 : 0.88),
                                    style: StrokeStyle(lineWidth: viewModel.activeFilter == nil ? 4.0 : 5.5, lineCap: .round, lineJoin: .round)
                                )
                        }
                    }

                    // Live Perm bus annotations
                    ForEach(viewModel.filteredBuses) { bus in
                        Annotation(
                            "",
                            coordinate: bus.coordinate,
                            anchor: .center
                        ) {
                            BusMarkerView(
                                bus: bus,
                                isSelected: viewModel.selectedBusID == bus.id
                            )
                            .onTapGesture {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) {
                                    viewModel.selectedBusID = bus.id
                                }
                            }
                        }
                    }
                }
                .mapStyle(currentMapStyle.mapStyle)
                .mapControls {}
                .onMapCameraChange(frequency: .onEnd) { context in
                    currentRegion = context.region
                }
                .ignoresSafeArea()
            }

            // Safe-area HUD overlays
            VStack(spacing: 8) {
                topStatusBar
                    .padding(.horizontal, 14)
                    .padding(.top, 4)

                routeFilterBar
                    .padding(.horizontal, 14)

                // Weather + Scale on left, Compass on right — safely below header
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        if let weather {
                            weatherPill(weather)
                        }
                        if !currentMapStyle.isCustomTileMap {
                            MapScaleView(scope: mapScope)
                        }
                    }
                    Spacer()
                    if !currentMapStyle.isCustomTileMap {
                        MapCompass(scope: mapScope)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 2)

                if let error = viewModel.errorMessage {
                    HStack(spacing: 6) {
                        Image(systemName: "wifi.exclamationmark")
                        Text(error)
                            .font(.caption.weight(.medium))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Color.red.opacity(0.92)))
                }

                Spacer()

                HStack {
                    Spacer()
                    mapActionButtons
                }
                .padding(.horizontal, 14)
                .padding(.bottom, viewModel.selectedBus == nil ? 76 : 10)

                if let selected = viewModel.selectedBus {
                    BusDetailCard(
                        bus: selected,
                        onZoom: {
                            moveCamera(
                                to: MKCoordinateRegion(
                                    center: selected.coordinate,
                                    span: MKCoordinateSpan(latitudeDelta: 0.025, longitudeDelta: 0.025)
                                )
                            )
                        },
                        onClose: {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                viewModel.selectedBusID = nil
                            }
                        }
                    )
                    .padding(.horizontal, 14)
                    .padding(.bottom, 76)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .mapScope(mapScope)
    }

    private func weatherPill(_ weather: WeatherInfo) -> some View {
        Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                showWeatherDetails.toggle()
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: weather.symbolName)
                    .symbolRenderingMode(.multicolor)
                    .font(.system(size: 14, weight: .semibold))
                Text(weather.formattedTemp)
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                if showWeatherDetails {
                    Text("• \(weather.descriptionRu), \(weather.windKmh) км/ч")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(liquidGlassCapsule)
            .overlay(liquidGlassBorderCapsule)
            .shadow(color: .black.opacity(0.14), radius: 8, y: 3)
        }
        .buttonStyle(.plain)
    }

    private var topStatusBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 7) {
                Circle()
                    .fill(viewModel.errorMessage == nil ? Color.green : Color.red)
                    .frame(width: 9, height: 9)

                Text("Едем Пермь")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
            }

            Spacer()

            HStack(spacing: 6) {
                if viewModel.isLoading {
                    ProgressView()
                        .controlSize(.mini)
                }
                Text("На линии: \(viewModel.filteredBuses.count)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
                if let updated = viewModel.lastUpdated {
                    Text("• \(Self.timeFormatter.string(from: updated))")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(liquidGlassCapsule)
        .overlay(liquidGlassBorderCapsule)
        .shadow(color: .black.opacity(0.14), radius: 10, y: 4)
    }

    private var routeFilterBar: some View {
        HStack(spacing: 6) {
            filterChip(
                title: "Все",
                count: viewModel.allBuses.count,
                accentColor: permRed,
                isActive: viewModel.activeFilter == nil
            ) {
                selectFilter(nil)
            }

            ForEach(TrackedRoute.allCases) { route in
                filterChip(
                    title: route.number,
                    count: viewModel.count(for: route),
                    accentColor: route.color,
                    isActive: viewModel.activeFilter == route
                ) {
                    if viewModel.activeFilter == route {
                        selectFilter(nil)
                    } else {
                        selectFilter(route)
                    }
                }
            }
        }
        .padding(5)
        .background(liquidGlassCapsule)
        .overlay(liquidGlassBorderCapsule)
        .shadow(color: .black.opacity(0.14), radius: 10, y: 4)
    }

    private func filterChip(
        title: String,
        count: Int,
        accentColor: Color,
        isActive: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title)
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                Text("\(count)")
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 1.5)
                    .background(
                        Capsule()
                            .fill(isActive ? Color.white.opacity(0.28) : accentColor.opacity(0.88))
                    )
                    .foregroundStyle(.white)
            }
            .foregroundStyle(isActive ? .white : .primary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background(
                Capsule()
                    .fill(isActive ? accentColor : Color.primary.opacity(0.08))
            )
        }
        .buttonStyle(.plain)
    }

    private var mapActionButtons: some View {
        VStack(spacing: 10) {
            // Zoom + / - glass pill
            VStack(spacing: 0) {
                Button {
                    zoomMap(factor: 0.52)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.primary)
                        .frame(width: 44, height: 42)
                }
                .buttonStyle(.plain)

                Divider()
                    .frame(width: 26)
                    .overlay(Color.primary.opacity(0.18))

                Button {
                    zoomMap(factor: 1.85)
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.primary)
                        .frame(width: 44, height: 42)
                }
                .buttonStyle(.plain)
            }
            .background(liquidGlassCapsule)
            .overlay(liquidGlassBorderCapsule)
            .shadow(color: .black.opacity(0.16), radius: 8, y: 4)

            mapCircleButton(icon: "arrow.clockwise") {
                Task { await viewModel.refresh() }
            }

            mapCircleButton(icon: "arrow.up.left.and.arrow.down.right") {
                moveCamera(to: viewModel.regionFitting(viewModel.filteredBuses))
            }

            mapCircleButton(icon: "location.fill") {
                locationManager.requestPermissionAndStart()
                if let coord = locationManager.userLocation {
                    moveCamera(
                        to: MKCoordinateRegion(
                            center: coord,
                            span: MKCoordinateSpan(latitudeDelta: 0.04, longitudeDelta: 0.04)
                        )
                    )
                }
            }
        }
    }

    private func mapCircleButton(icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: 44, height: 44)
                .background {
                    Circle()
                        .fill(.ultraThinMaterial)
                        .opacity(0.88)
                        .overlay(
                            Circle()
                                .fill(Color.white.opacity(0.10))
                        )
                }
                .overlay(
                    Circle()
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(0.55), .white.opacity(0.14)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1.1
                        )
                )
                .shadow(color: .black.opacity(0.16), radius: 8, y: 4)
        }
        .buttonStyle(.plain)
    }

    private var liquidGlassCapsule: some View {
        Capsule()
            .fill(.ultraThinMaterial)
            .opacity(0.86)
            .overlay(
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.16), Color.white.opacity(0.03)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            )
    }

    private var liquidGlassBorderCapsule: some View {
        Capsule()
            .strokeBorder(
                LinearGradient(
                    colors: [.white.opacity(0.55), .white.opacity(0.14)],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: 1.1
            )
    }

    private func moveCamera(to region: MKCoordinateRegion) {
        currentRegion = region
        regionVersion += 1
        withAnimation(.easeInOut(duration: 0.35)) {
            cameraPosition = .region(region)
        }
    }

    private func zoomMap(factor: Double) {
        let newLatDelta = min(max(currentRegion.span.latitudeDelta * factor, 0.004), 3.0)
        let newLonDelta = min(max(currentRegion.span.longitudeDelta * factor, 0.004), 3.0)
        let nextRegion = MKCoordinateRegion(
            center: currentRegion.center,
            span: MKCoordinateSpan(latitudeDelta: newLatDelta, longitudeDelta: newLonDelta)
        )
        moveCamera(to: nextRegion)
    }

    private func selectFilter(_ route: TrackedRoute?) {
        withAnimation(.easeInOut(duration: 0.25)) {
            viewModel.activeFilter = route
            viewModel.selectedBusID = nil
        }
        let targetBuses = route == nil ? viewModel.allBuses : viewModel.allBuses.filter { $0.route == route }
        if !targetBuses.isEmpty {
            moveCamera(to: viewModel.regionFitting(targetBuses))
        }
    }

    // MARK: - Routes Tab

    private var routesTabView: some View {
        NavigationStack {
            List {
                ForEach(TrackedRoute.allCases) { route in
                    let busesOnRoute = viewModel.allBuses.filter { $0.route == route }
                    Section {
                        if busesOnRoute.isEmpty {
                            Text("Сейчас нет автобусов на линии")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(busesOnRoute) { bus in
                                Button {
                                    viewModel.activeFilter = route
                                    viewModel.selectedBusID = bus.id
                                    moveCamera(
                                        to: MKCoordinateRegion(
                                            center: bus.coordinate,
                                            span: MKCoordinateSpan(latitudeDelta: 0.03, longitudeDelta: 0.03)
                                        )
                                    )
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                        selectedTab = .map
                                    }
                                } label: {
                                    HStack(spacing: 12) {
                                        Text(route.number)
                                            .font(.system(size: 15, weight: .heavy, design: .rounded))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .background(Capsule().fill(route.color))

                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(bus.formattedStateNumber)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(.primary)
                                            Text("\(bus.speed > 0 ? "\(bus.speed) км/ч" : "Стоит") • \(bus.compassDirection)")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }

                                        Spacer()

                                        Text(bus.formattedUpdateAge())
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    } header: {
                        HStack {
                            Text("Маршрут \(route.number) — \(route.title)")
                            Spacer()
                            Text("\(busesOnRoute.count) на линии")
                                .foregroundStyle(route.color)
                        }
                    }
                }
            }
            .contentMargins(.bottom, 96, for: .scrollContent)
            .navigationTitle("Маршруты")
        }
    }
}

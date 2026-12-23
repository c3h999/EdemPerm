import SwiftUI
import MapKit

struct ContentView: View {
    @StateObject private var viewModel = BusMapViewModel()
    @StateObject private var locationManager = LocationManager()
    @StateObject private var cameraController = MapCameraController()
    @ObservedObject private var updateService = UpdateService.shared
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    @AppStorage("appTheme") private var appThemeRaw: String = AppThemeOption.auto.rawValue
    @AppStorage("mapStyle") private var mapStyleRaw: String = MapStyleOption.light.rawValue
    @AppStorage("showRouteLines") private var showRouteLines: Bool = true
    @AppStorage("showBusStops") private var showBusStops: Bool = true
    @AppStorage("showWeatherPill") private var showWeatherPill: Bool = true
    @AppStorage("showMapTab") private var showMapTab: Bool = true
    @AppStorage("showScheduleTab") private var showScheduleTab: Bool = true

    @State private var selectedTab: AppTab = .map
    @State private var selectedStop: BusStop? = nil
    @State private var weather: WeatherInfo? = nil
    @State private var showWeatherDetails: Bool = false
    @State private var refreshSpinAngle: Double = 0
    @State private var fitBounceCount: Int = 0
    @State private var locateBounceCount: Int = 0
    @State private var showUpdateSheet: Bool = false

    @Namespace private var routeFilterAnimation
    private let permRed = Color(red: 0.89, green: 0.118, blue: 0.141)

    private var currentTheme: AppThemeOption {
        AppThemeOption(rawValue: appThemeRaw) ?? .auto
    }

    private var currentMapStyle: MapStyleOption {
        MapStyleOption.resolved(from: mapStyleRaw)
    }

    private var visibleTabs: [AppTab] {
        var tabs: [AppTab] = []
        if showMapTab { tabs.append(.map) }
        if showScheduleTab { tabs.append(.schedule) }
        tabs.append(.settings)
        return tabs
    }

    private var visibleRoutesForLines: [TrackedRoute] {
        guard showRouteLines else { return [] }
        if let active = viewModel.activeFilter {
            return [active]
        }
        return TrackedRoute.allCases
    }

    private var visibleStops: [BusStop] {
        guard showBusStops else { return [] }
        return RoutePathsLoader.shared.stops(for: viewModel.activeFilter)
    }

    var body: some View {
        ZStack {
            // Keep Apple Maps permanently mounted so switching tabs NEVER resets camera position
            mapTabView
                .opacity(selectedTab == .map ? 1 : 0)
                .allowsHitTesting(selectedTab == .map)

            if selectedTab == .schedule {
                ScheduleView()
            } else if selectedTab == .settings {
                SettingsView()
            }

            // Adaptive floating Liquid Glass tab bar sitting right above the white Home Indicator
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                BottomTabBar(
                    selectedTab: $selectedTab,
                    visibleTabs: visibleTabs
                )
                .padding(.horizontal, 12)
                .padding(.bottom, 22)
            }
            .ignoresSafeArea(.container, edges: .bottom)
        }
        .preferredColorScheme(currentTheme.colorScheme)
        .onChange(of: visibleTabs) { _, newTabs in
            if !newTabs.contains(selectedTab), let fallback = newTabs.first {
                selectedTab = fallback
            }
        }
        .onAppear {
            if !visibleTabs.contains(selectedTab), let fallback = visibleTabs.first {
                selectedTab = fallback
            }
            locationManager.requestPermissionAndStart()
            viewModel.startPolling()
            Task {
                weather = await WeatherService.shared.fetchPermWeather()
            }
            Task {
                await updateService.checkOnLaunchIfNeeded()
                if updateService.availableUpdate != nil {
                    showUpdateSheet = true
                }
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
        .sheet(isPresented: $showUpdateSheet) {
            if let update = updateService.availableUpdate {
                NavigationStack {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack(spacing: 12) {
                                Image("AppIconPreview")
                                    .resizable()
                                    .frame(width: 56, height: 56)
                                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Доступно обновление")
                                        .font(.headline)
                                    Text("Версия \(update.version) • текущая \(updateService.currentVersion)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }

                            Divider()

                            Text(update.notes)
                                .font(.subheadline)
                                .foregroundStyle(.primary)

                            Button {
                                openURL(update.downloadURL)
                            } label: {
                                Label("Скачать EdemPerm v\(update.version) (.ipa)", systemImage: "arrow.down.circle.fill")
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 14)
                                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(permRed))
                                    .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(SpringPressButtonStyle(scale: 0.96))
                            .padding(.top, 6)

                            Text("После скачивания откройте .ipa в вашей подписывалке (ESign, Feather, Sideloadly, AltStore) и установите поверх — настройки сохранятся.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(18)
                    }
                    .navigationTitle("Обновление")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Позже") { showUpdateSheet = false }
                        }
                    }
                }
                .presentationDetents([.medium, .large])
            }
        }
    }

    // MARK: - Map Tab

    private var mapTabView: some View {
        ZStack {
            AppleBusMapView(
                styleOption: currentMapStyle,
                buses: viewModel.filteredBuses,
                stops: visibleStops,
                visibleRoutes: visibleRoutesForLines,
                isSingleRouteFiltered: viewModel.activeFilter != nil,
                cameraController: cameraController,
                selectedBusID: $viewModel.selectedBusID,
                selectedStop: $selectedStop
            )
            .ignoresSafeArea()

            // Unified HUD column so + / - zoom pill and bottom buttons NEVER collide when a stop/bus card opens
            VStack(spacing: 8) {
                routeFilterBar
                    .padding(.horizontal, 14)
                    .padding(.top, 4)

                HStack(alignment: .top) {
                    if showWeatherPill, let weather {
                        weatherPill(weather)
                    }
                    Spacer()
                }
                .padding(.horizontal, 14)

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

                // Right-edge controls: + / - stays cleanly centered in available space and glides up smoothly when a card opens
                HStack {
                    Spacer()
                    VStack(spacing: 12) {
                        Spacer(minLength: 4)
                        zoomControlPill
                        Spacer(minLength: 10)
                        bottomMapButtons
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, (viewModel.selectedBus == nil && selectedStop == nil) ? 64 : 10)
                .animation(.spring(response: 0.30, dampingFraction: 0.84), value: viewModel.selectedBus != nil || selectedStop != nil)

                if let selected = viewModel.selectedBus {
                    BusDetailCard(
                        bus: selected,
                        onZoom: {
                            cameraController.center(on: selected.coordinate, distance: 1800)
                        },
                        onClose: {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                viewModel.selectedBusID = nil
                            }
                        }
                    )
                    .padding(.horizontal, 14)
                    .padding(.bottom, 64)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                } else if let stop = selectedStop {
                    StopDetailCard(
                        stop: stop,
                        estimates: RoutePathsLoader.shared.arrivalEstimates(for: stop, buses: viewModel.allBuses),
                        onSelectBus: { bus in
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                                selectedStop = nil
                                viewModel.selectedBusID = bus.id
                            }
                            cameraController.center(on: bus.coordinate, distance: 2200)
                        },
                        onClose: {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                selectedStop = nil
                            }
                        }
                    )
                    .padding(.horizontal, 14)
                    .padding(.bottom, 64)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
    }

    private var zoomControlPill: some View {
        VStack(spacing: 0) {
            Button {
                cameraController.zoomIn()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(SpringPressButtonStyle(scale: 0.84))

            Divider()
                .frame(width: 24)
                .overlay(Color.white.opacity(0.22))

            Button {
                cameraController.zoomOut()
            } label: {
                Image(systemName: "minus")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(SpringPressButtonStyle(scale: 0.84))
        }
        .liquidGlassCapsule()
    }

    private func weatherPill(_ weather: WeatherInfo) -> some View {
        Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                showWeatherDetails.toggle()
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: weather.symbolName)
                    .symbolRenderingMode(.multicolor)
                    .font(.system(size: 14, weight: .semibold))
                Text(weather.formattedTemp)
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                if showWeatherDetails {
                    Text("• \(weather.descriptionRu), \(weather.windKmh) км/ч")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.white.opacity(0.82))
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .liquidGlassCapsule()
            .contentShape(Capsule())
        }
        .buttonStyle(SpringPressButtonStyle(scale: 0.92))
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
        .liquidGlassCapsule()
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
                            .fill(isActive ? Color.white.opacity(0.28) : accentColor)
                    )
                    .foregroundStyle(.white)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background {
                if isActive {
                    Capsule()
                        .fill(accentColor)
                        .matchedGeometryEffect(id: "ACTIVE_ROUTE_FILTER_PILL", in: routeFilterAnimation)
                } else {
                    Capsule()
                        .fill(Color.white.opacity(0.06))
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(SpringPressButtonStyle(scale: 0.92))
    }

    private var bottomMapButtons: some View {
        VStack(spacing: 10) {
            Button {
                withAnimation(.spring(response: 0.55, dampingFraction: 0.65)) {
                    refreshSpinAngle += 360
                }
                Task { await viewModel.refresh() }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .rotationEffect(.degrees(refreshSpinAngle))
                    .frame(width: 44, height: 44)
                    .liquidGlassCircle()
                    .contentShape(Circle())
            }
            .buttonStyle(SpringPressButtonStyle(scale: 0.85))

            Button {
                fitBounceCount += 1
                cameraController.setRegion(viewModel.regionFitting(viewModel.filteredBuses))
            } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .symbolEffect(.bounce, value: fitBounceCount)
                    .frame(width: 44, height: 44)
                    .liquidGlassCircle()
                    .contentShape(Circle())
            }
            .buttonStyle(SpringPressButtonStyle(scale: 0.85))

            Button {
                locateBounceCount += 1
                locationManager.requestPermissionAndStart()
                if let coord = locationManager.userLocation {
                    cameraController.center(on: coord, distance: 2500)
                }
            } label: {
                Image(systemName: "location.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .symbolEffect(.bounce, value: locateBounceCount)
                    .frame(width: 44, height: 44)
                    .liquidGlassCircle()
                    .contentShape(Circle())
            }
            .buttonStyle(SpringPressButtonStyle(scale: 0.85))
        }
    }

    private func selectFilter(_ route: TrackedRoute?) {
        withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
            viewModel.activeFilter = route
            viewModel.selectedBusID = nil
            selectedStop = nil
        }
        let targetBuses = route == nil ? viewModel.allBuses : viewModel.allBuses.filter { $0.route == route }
        if !targetBuses.isEmpty {
            cameraController.setRegion(viewModel.regionFitting(targetBuses))
        }
    }
}

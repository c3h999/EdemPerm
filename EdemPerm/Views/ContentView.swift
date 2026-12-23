import SwiftUI
import MapKit

struct ContentView: View {
    @StateObject private var viewModel = BusMapViewModel()
    @StateObject private var locationManager = LocationManager()
    @ObservedObject private var updateService = UpdateService.shared
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    @AppStorage("appTheme") private var appThemeRaw: String = AppThemeOption.auto.rawValue
    @AppStorage("mapStyle") private var mapStyleRaw: String = MapStyleOption.standard.rawValue
    @AppStorage("showRouteLines") private var showRouteLines: Bool = true
    @AppStorage("showBusStops") private var showBusStops: Bool = true

    @State private var selectedTab: AppTab = .map
    @State private var selectedStop: BusStop? = nil
    @State private var cameraCommand: MapCameraCommand? = nil
    @State private var commandID: Int = 0
    @State private var weather: WeatherInfo? = nil
    @State private var showWeatherDetails: Bool = false
    @State private var refreshSpinAngle: Double = 0
    @State private var fitBounceCount: Int = 0
    @State private var locateBounceCount: Int = 0
    @State private var showUpdateSheet: Bool = false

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

    private var visibleStops: [BusStop] {
        guard showBusStops else { return [] }
        return RoutePathsLoader.shared.stops(for: viewModel.activeFilter)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            // Keep Apple Maps permanently mounted so switching tabs NEVER resets camera position
            mapTabView
                .opacity(selectedTab == .map ? 1 : 0)
                .allowsHitTesting(selectedTab == .map)

            if selectedTab == .routes {
                routesTabView
                    .transition(.opacity)
            } else if selectedTab == .schedule {
                ScheduleView()
                    .transition(.opacity)
            } else if selectedTab == .settings {
                SettingsView()
                    .transition(.opacity)
            }

            // Lowered full-width Liquid Glass tab bar sitting right above the Home Indicator
            BottomTabBar(
                selectedTab: $selectedTab,
                activeBusCount: viewModel.allBuses.count
            )
            .padding(.horizontal, 12)
            .padding(.bottom, 14)
            .ignoresSafeArea(.container, edges: .bottom)
        }
        .preferredColorScheme(currentTheme.colorScheme)
        .onAppear {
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
            AppleBusMapView(
                styleOption: currentMapStyle,
                buses: viewModel.filteredBuses,
                stops: visibleStops,
                visibleRoutes: visibleRoutesForLines,
                isSingleRouteFiltered: viewModel.activeFilter != nil,
                selectedBusID: $viewModel.selectedBusID,
                selectedStop: $selectedStop,
                cameraCommand: cameraCommand,
                commandID: commandID
            )
            .ignoresSafeArea()

            // Safe-area Liquid Glass HUD overlays (clean top without "Едем Пермь" banner)
            VStack(spacing: 8) {
                routeFilterBar
                    .padding(.horizontal, 14)
                    .padding(.top, 4)

                // Weather pill neatly below route filter
                HStack(alignment: .top) {
                    if let weather {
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

                Spacer()

                HStack {
                    Spacer()
                    mapActionButtons
                }
                .padding(.horizontal, 14)
                .padding(.bottom, (viewModel.selectedBus == nil && selectedStop == nil) ? 56 : 10)

                if let selected = viewModel.selectedBus {
                    BusDetailCard(
                        bus: selected,
                        onZoom: {
                            sendMapCommand(.centerOn(selected.coordinate, 0.02))
                        },
                        onClose: {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                viewModel.selectedBusID = nil
                            }
                        }
                    )
                    .padding(.horizontal, 14)
                    .padding(.bottom, 56)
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
                            sendMapCommand(.centerOn(bus.coordinate, 0.025))
                        },
                        onClose: {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                selectedStop = nil
                            }
                        }
                    )
                    .padding(.horizontal, 14)
                    .padding(.bottom, 56)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
    }

    private func sendMapCommand(_ cmd: MapCameraCommand) {
        cameraCommand = cmd
        commandID += 1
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
            .shadow(color: .black.opacity(0.16), radius: 10, y: 4)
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
        .background(liquidGlassCapsule)
        .overlay(liquidGlassBorderCapsule)
        .shadow(color: .black.opacity(0.16), radius: 12, y: 4)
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
                            .fill(isActive ? Color.white.opacity(0.28) : accentColor.opacity(0.90))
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
        .buttonStyle(SpringPressButtonStyle(scale: 0.92))
    }

    private var mapActionButtons: some View {
        VStack(spacing: 10) {
            // Instant-response Zoom + / - glass pill with press bounce
            VStack(spacing: 0) {
                Button {
                    sendMapCommand(.zoomIn)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.primary)
                        .frame(width: 44, height: 42)
                }
                .buttonStyle(SpringPressButtonStyle(scale: 0.82))

                Divider()
                    .frame(width: 26)
                    .overlay(Color.primary.opacity(0.18))

                Button {
                    sendMapCommand(.zoomOut)
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.primary)
                        .frame(width: 44, height: 42)
                }
                .buttonStyle(SpringPressButtonStyle(scale: 0.82))
            }
            .background(liquidGlassCapsule)
            .overlay(liquidGlassBorderCapsule)
            .shadow(color: .black.opacity(0.18), radius: 10, y: 4)

            // Refresh button with smooth 360-degree spin animation
            Button {
                withAnimation(.spring(response: 0.55, dampingFraction: 0.65)) {
                    refreshSpinAngle += 360
                }
                Task { await viewModel.refresh() }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)
                    .rotationEffect(.degrees(refreshSpinAngle))
                    .frame(width: 44, height: 44)
                    .background(liquidGlassCircle)
                    .overlay(liquidGlassBorderCircle)
                    .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
            }
            .buttonStyle(SpringPressButtonStyle(scale: 0.85))

            // Fit all buses button with symbol bounce
            Button {
                fitBounceCount += 1
                sendMapCommand(.setRegion(viewModel.regionFitting(viewModel.filteredBuses)))
            } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)
                    .symbolEffect(.bounce, value: fitBounceCount)
                    .frame(width: 44, height: 44)
                    .background(liquidGlassCircle)
                    .overlay(liquidGlassBorderCircle)
                    .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
            }
            .buttonStyle(SpringPressButtonStyle(scale: 0.85))

            // User location button with symbol bounce
            Button {
                locateBounceCount += 1
                locationManager.requestPermissionAndStart()
                if let coord = locationManager.userLocation {
                    sendMapCommand(.centerOn(coord, 0.035))
                }
            } label: {
                Image(systemName: "location.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)
                    .symbolEffect(.bounce, value: locateBounceCount)
                    .frame(width: 44, height: 44)
                    .background(liquidGlassCircle)
                    .overlay(liquidGlassBorderCircle)
                    .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
            }
            .buttonStyle(SpringPressButtonStyle(scale: 0.85))
        }
    }

    private var liquidGlassCircle: some View {
        Circle()
            .fill(.ultraThinMaterial)
            .overlay(
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.24), Color.white.opacity(0.06)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            )
    }

    private var liquidGlassBorderCircle: some View {
        Circle()
            .strokeBorder(
                LinearGradient(
                    colors: [Color.white.opacity(0.75), Color.white.opacity(0.16), Color.white.opacity(0.35)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 1.0
            )
    }

    private var liquidGlassCapsule: some View {
        Capsule()
            .fill(.ultraThinMaterial)
            .overlay(
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.24), Color.white.opacity(0.05), Color.white.opacity(0.10)],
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
                    colors: [Color.white.opacity(0.75), Color.white.opacity(0.16), Color.white.opacity(0.35)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 1.0
            )
    }

    private func selectFilter(_ route: TrackedRoute?) {
        withAnimation(.easeInOut(duration: 0.25)) {
            viewModel.activeFilter = route
            viewModel.selectedBusID = nil
            selectedStop = nil
        }
        let targetBuses = route == nil ? viewModel.allBuses : viewModel.allBuses.filter { $0.route == route }
        if !targetBuses.isEmpty {
            sendMapCommand(.setRegion(viewModel.regionFitting(targetBuses)))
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
                                    selectedStop = nil
                                    sendMapCommand(.centerOn(bus.coordinate, 0.025))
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

import SwiftUI
import MapKit

struct ContentView: View {
    @StateObject private var viewModel = BusMapViewModel()
    @StateObject private var locationManager = LocationManager()
    @Environment(\.scenePhase) private var scenePhase

    @State private var cameraPosition: MapCameraPosition = .region(BusMapViewModel.defaultRegion)
    @State private var isHybridMap: Bool = false

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    var body: some View {
        ZStack {
            mapLayer
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topStatusBar
                    .padding(.horizontal, 14)
                    .padding(.top, 8)

                if let error = viewModel.errorMessage {
                    HStack(spacing: 6) {
                        Image(systemName: "wifi.exclamationmark")
                        Text(error)
                            .font(.caption.weight(.medium))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Color.red.opacity(0.9)))
                    .padding(.top, 8)
                }

                Spacer()

                HStack {
                    Spacer()
                    mapActionButtons
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 12)

                if let selected = viewModel.selectedBus {
                    BusDetailCard(
                        bus: selected,
                        onZoom: {
                            withAnimation(.easeInOut(duration: 0.4)) {
                                cameraPosition = .region(
                                    MKCoordinateRegion(
                                        center: selected.coordinate,
                                        span: MKCoordinateSpan(latitudeDelta: 0.025, longitudeDelta: 0.025)
                                    )
                                )
                            }
                        },
                        onClose: {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                viewModel.selectedBusID = nil
                            }
                        }
                    )
                    .padding(.horizontal, 14)
                    .padding(.bottom, 10)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                routeFilterDock
                    .padding(.horizontal, 14)
                    .padding(.bottom, 10)
            }
        }
        .onAppear {
            locationManager.requestPermissionAndStart()
            viewModel.startPolling()
        }
        .onDisappear {
            viewModel.stopPolling()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                viewModel.startPolling()
            } else if newPhase == .background {
                viewModel.stopPolling()
            }
        }
    }

    private var mapLayer: some View {
        Map(position: $cameraPosition) {
            UserAnnotation()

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
        .mapStyle(isHybridMap ? .hybrid(elevation: .realistic) : .standard(elevation: .realistic))
        .mapControls {
            MapCompass()
            MapScaleView()
        }
    }

    private var topStatusBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 7) {
                Circle()
                    .fill(viewModel.errorMessage == nil ? Color.green : Color.red)
                    .frame(width: 9, height: 9)

                Text("Едем Пермь")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
            }

            Spacer()

            HStack(spacing: 6) {
                if viewModel.isLoading {
                    ProgressView()
                        .controlSize(.mini)
                }
                Text("На линии: \(viewModel.filteredBuses.count)")
                    .font(.caption.weight(.semibold))
                if let updated = viewModel.lastUpdated {
                    Text("• \(Self.timeFormatter.string(from: updated))")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(.white.opacity(0.25), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
    }

    private var mapActionButtons: some View {
        VStack(spacing: 10) {
            mapCircleButton(icon: "arrow.clockwise") {
                Task { await viewModel.refresh() }
            }

            mapCircleButton(icon: "arrow.up.left.and.arrow.down.right") {
                withAnimation(.easeInOut(duration: 0.45)) {
                    cameraPosition = .region(viewModel.regionFitting(viewModel.filteredBuses))
                }
            }

            mapCircleButton(icon: isHybridMap ? "map.fill" : "globe.europe.africa.fill") {
                isHybridMap.toggle()
            }

            mapCircleButton(icon: "location.fill") {
                locationManager.requestPermissionAndStart()
                if let coord = locationManager.userLocation {
                    withAnimation(.easeInOut(duration: 0.4)) {
                        cameraPosition = .region(
                            MKCoordinateRegion(
                                center: coord,
                                span: MKCoordinateSpan(latitudeDelta: 0.04, longitudeDelta: 0.04)
                            )
                        )
                    }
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
                .background(.ultraThinMaterial, in: Circle())
                .overlay(
                    Circle()
                        .strokeBorder(.white.opacity(0.25), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.14), radius: 6, y: 3)
        }
        .buttonStyle(.plain)
    }

    private var routeFilterDock: some View {
        HStack(spacing: 8) {
            filterButton(
                title: "Все",
                count: viewModel.allBuses.count,
                color: .primary,
                isActive: viewModel.activeFilter == nil
            ) {
                selectFilter(nil)
            }

            ForEach(TrackedRoute.allCases) { route in
                filterButton(
                    title: route.number,
                    count: viewModel.count(for: route),
                    color: route.color,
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
        .padding(8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(.white.opacity(0.25), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.16), radius: 12, y: 4)
    }

    private func filterButton(
        title: String,
        count: Int,
        color: Color,
        isActive: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                Text("\(count)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        Capsule()
                            .fill(isActive ? Color.white.opacity(0.26) : color.opacity(0.15))
                    )
            }
            .foregroundStyle(isActive ? .white : color)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(isActive ? (title == "Все" ? Color.accentColor : color) : Color.clear)
            )
        }
        .buttonStyle(.plain)
    }

    private func selectFilter(_ route: TrackedRoute?) {
        withAnimation(.easeInOut(duration: 0.25)) {
            viewModel.activeFilter = route
            viewModel.selectedBusID = nil
        }
        let targetBuses = route == nil ? viewModel.allBuses : viewModel.allBuses.filter { $0.route == route }
        if !targetBuses.isEmpty {
            withAnimation(.easeInOut(duration: 0.45)) {
                cameraPosition = .region(viewModel.regionFitting(targetBuses))
            }
        }
    }
}

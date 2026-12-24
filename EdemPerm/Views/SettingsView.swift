import SwiftUI

struct SettingsView: View {
    @AppStorage("appTheme") private var appThemeRaw: String = AppThemeOption.auto.rawValue
    @AppStorage("mapStyle") private var mapStyleRaw: String = MapStyleOption.light.rawValue
    @AppStorage("showRouteLines") private var showRouteLines: Bool = true
    @AppStorage("showBusStops") private var showBusStops: Bool = true
    @AppStorage("showWeatherPill") private var showWeatherPill: Bool = true
    @AppStorage("showMapTab") private var showMapTab: Bool = true
    @AppStorage("showScheduleTab") private var showScheduleTab: Bool = true
    @AppStorage("showTabLabels") private var showTabLabels: Bool = true
    @AppStorage("selectedAppIcon") private var selectedIconRaw: String = AppIconOption.primary.rawValue

    @ObservedObject private var updateService = UpdateService.shared
    @Environment(\.openURL) private var openURL
    @State private var iconErrorMessage: String?

    private let permRed = Color(red: 0.89, green: 0.118, blue: 0.141)

    private var appVersionText: String {
        let ver = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.5.3"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "11"
        return "\(ver) (\(build))"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Theme section — pure floating glass pill, no grey container behind it
                    VStack(alignment: .leading, spacing: 8) {
                        sectionHeader("Оформление")

                        GlassSegmentedControl(
                            options: AppThemeOption.allCases.map(\.rawValue),
                            selection: $appThemeRaw,
                            title: { AppThemeOption(rawValue: $0)?.title ?? $0 }
                        )
                    }

                    // Bottom Tab Bar customization
                    VStack(alignment: .leading, spacing: 8) {
                        sectionHeader("Нижний таббар")

                        VStack(spacing: 0) {
                            glassToggleRow("Вкладка «Карта»", isOn: $showMapTab, disabled: !showScheduleTab)
                            glassDivider
                            glassToggleRow("Вкладка «Расписание»", isOn: $showScheduleTab, disabled: !showMapTab)
                            glassDivider
                            glassToggleRow("Показывать названия вкладок", isOn: $showTabLabels)
                        }
                        .liquidGlassPanel(cornerRadius: 20)

                        sectionFooter("Нижняя панель автоматически адаптируется под выбранные вкладки. Вкладка «Настройки» всегда остаётся доступной.")
                    }

                    // Apple Maps section — pure floating glass pill + glass toggles card
                    VStack(alignment: .leading, spacing: 10) {
                        sectionHeader("Apple Карты")

                        GlassSegmentedControl(
                            options: MapStyleOption.allCases.map(\.rawValue),
                            selection: $mapStyleRaw,
                            title: { MapStyleOption(rawValue: $0)?.title ?? $0 }
                        )
                        .onAppear {
                            let resolved = MapStyleOption.resolved(from: mapStyleRaw)
                            if mapStyleRaw != resolved.rawValue {
                                mapStyleRaw = resolved.rawValue
                            }
                        }

                        VStack(spacing: 0) {
                            glassToggleRow("Показывать линии маршрутов", isOn: $showRouteLines)
                            glassDivider
                            glassToggleRow("Показывать остановки", isOn: $showBusStops)
                            glassDivider
                            glassToggleRow("Показывать погоду на карте", isOn: $showWeatherPill)
                        }
                        .liquidGlassPanel(cornerRadius: 20)
                    }

                    // App Icon picker (5 Perm & New Year icons)
                    VStack(alignment: .leading, spacing: 8) {
                        sectionHeader("Иконка приложения")

                        VStack(spacing: 0) {
                            let icons = AppIconOption.allCases
                            ForEach(Array(icons.enumerated()), id: \.element.id) { idx, icon in
                                let isSelected = selectedIconRaw == icon.rawValue
                                Button {
                                    Haptics.soft(0.3)
                                    changeAppIcon(to: icon)
                                } label: {
                                    HStack(spacing: 14) {
                                        Image(icon.previewImageName)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(width: 50, height: 50)
                                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                    .strokeBorder(isSelected ? permRed : .secondary.opacity(0.22), lineWidth: isSelected ? 2.5 : 0.8)
                                            )

                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(icon.title)
                                                .font(.body.weight(.semibold))
                                                .foregroundStyle(.primary)
                                            if let badge = icon.badge {
                                                Text(badge)
                                                    .font(.caption.weight(.medium))
                                                    .foregroundStyle(permRed)
                                            }
                                        }

                                        Spacer()

                                        if isSelected {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.title3)
                                                .foregroundStyle(permRed)
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 10)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)

                                if idx < icons.count - 1 {
                                    glassDivider
                                }
                            }
                        }
                        .liquidGlassPanel(cornerRadius: 20)

                        if let err = iconErrorMessage {
                            Text(err)
                                .font(.caption)
                                .foregroundStyle(.red)
                                .padding(.horizontal, 6)
                        } else {
                            sectionFooter("Выберите пермскую или новогоднюю иконку для экрана «Домой».")
                        }
                    }

                    // About & Updates section
                    VStack(alignment: .leading, spacing: 8) {
                        sectionHeader("О приложении")

                        VStack(spacing: 0) {
                            glassInfoRow("Приложение", value: "Едем Пермь")
                            glassDivider
                            glassInfoRow("Маршруты", value: "530 • 175 • 153")
                            glassDivider
                            glassInfoRow("Источник ГЛОНАСС", value: "transport.permkrai.ru")
                            glassDivider
                            glassInfoRow("Версия", value: appVersionText)
                            glassDivider

                            if let update = updateService.availableUpdate {
                                Button {
                                    Haptics.soft(0.3)
                                    openURL(update.downloadURL)
                                } label: {
                                    HStack {
                                        Label("Скачать обновление v\(update.version)", systemImage: "arrow.down.circle.fill")
                                            .foregroundStyle(permRed)
                                            .fontWeight(.semibold)
                                        Spacer()
                                        Image(systemName: "arrow.up.right")
                                            .font(.caption)
                                            .foregroundStyle(permRed)
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 13)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            } else {
                                Button {
                                    Haptics.soft(0.3)
                                    Task { await updateService.checkForUpdates(silent: false) }
                                } label: {
                                    HStack {
                                        Label("Проверить обновления", systemImage: "arrow.triangle.2.circlepath")
                                            .foregroundStyle(.primary)
                                        Spacer()
                                        if updateService.isChecking {
                                            ProgressView()
                                                .controlSize(.small)
                                        } else if let msg = updateService.lastCheckMessage {
                                            Text(msg)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 13)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .disabled(updateService.isChecking)
                            }
                        }
                        .liquidGlassPanel(cornerRadius: 20)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 104)
            }
            .background(AppGlassBackground())
            .navigationTitle("Настройки")
            .toolbarBackground(.hidden, for: .navigationBar)
        }
    }

    private func sectionHeader(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
    }

    private func sectionFooter(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
    }

    private func glassToggleRow(_ title: String, isOn: Binding<Bool>, disabled: Bool = false) -> some View {
        Toggle(title, isOn: isOn)
            .tint(permRed)
            .disabled(disabled)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
    }

    private func glassInfoRow(_ title: String, value: String) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.primary)
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var glassDivider: some View {
        Divider()
            .opacity(0.45)
            .padding(.leading, 16)
    }

    private func changeAppIcon(to icon: AppIconOption) {
        guard UIApplication.shared.supportsAlternateIcons else {
            iconErrorMessage = "Смена иконки не поддерживается на этом устройстве."
            return
        }
        UIApplication.shared.setAlternateIconName(icon.alternateIconName) { error in
            DispatchQueue.main.async {
                if let error {
                    iconErrorMessage = "Не удалось сменить иконку: \(error.localizedDescription)"
                } else {
                    iconErrorMessage = nil
                    selectedIconRaw = icon.rawValue
                }
            }
        }
    }
}

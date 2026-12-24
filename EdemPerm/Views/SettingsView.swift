import SwiftUI

struct SettingsView: View {
    @AppStorage("appTheme") private var appThemeRaw: String = AppThemeOption.auto.rawValue
    @AppStorage("mapStyle") private var mapStyleRaw: String = MapStyleOption.light.rawValue
    @AppStorage("showRouteLines") private var showRouteLines: Bool = true
    @AppStorage("showBusStops") private var showBusStops: Bool = true
    @AppStorage("showWeatherPill") private var showWeatherPill: Bool = true
    @AppStorage("showMapTab") private var showMapTab: Bool = true
    @AppStorage("showScheduleTab") private var showScheduleTab: Bool = true
    @AppStorage("selectedAppIcon") private var selectedIconRaw: String = AppIconOption.primary.rawValue

    @ObservedObject private var updateService = UpdateService.shared
    @Environment(\.openURL) private var openURL
    @State private var iconErrorMessage: String?

    private let permRed = Color(red: 0.89, green: 0.118, blue: 0.141)

    private var appVersionText: String {
        let ver = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.5.1"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "9"
        return "\(ver) (\(build))"
    }

    var body: some View {
        NavigationStack {
            List {
                // Theme section
                Section("Оформление") {
                    GlassSegmentedControl(
                        options: AppThemeOption.allCases.map(\.rawValue),
                        selection: $appThemeRaw,
                        title: { AppThemeOption(rawValue: $0)?.title ?? $0 }
                    )
                    .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
                    .listRowBackground(GlassRowBackground())
                }

                // Bottom Tab Bar customization
                Section {
                    Toggle("Вкладка «Карта»", isOn: $showMapTab)
                        .tint(permRed)
                        .disabled(!showScheduleTab)
                        .listRowBackground(GlassRowBackground())

                    Toggle("Вкладка «Расписание»", isOn: $showScheduleTab)
                        .tint(permRed)
                        .disabled(!showMapTab)
                        .listRowBackground(GlassRowBackground())
                } header: {
                    Text("Нижний таббар")
                } footer: {
                    Text("Нижняя панель автоматически адаптируется под выбранные вкладки. Вкладка «Настройки» всегда остаётся доступной.")
                }

                // Apple Maps section
                Section("Apple Карты") {
                    GlassSegmentedControl(
                        options: MapStyleOption.allCases.map(\.rawValue),
                        selection: $mapStyleRaw,
                        title: { MapStyleOption(rawValue: $0)?.title ?? $0 }
                    )
                    .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
                    .listRowBackground(GlassRowBackground())
                    .onAppear {
                        let resolved = MapStyleOption.resolved(from: mapStyleRaw)
                        if mapStyleRaw != resolved.rawValue {
                            mapStyleRaw = resolved.rawValue
                        }
                    }

                    Toggle("Показывать линии маршрутов", isOn: $showRouteLines)
                        .tint(permRed)
                        .listRowBackground(GlassRowBackground())

                    Toggle("Показывать остановки", isOn: $showBusStops)
                        .tint(permRed)
                        .listRowBackground(GlassRowBackground())

                    Toggle("Показывать погоду на карте", isOn: $showWeatherPill)
                        .tint(permRed)
                        .listRowBackground(GlassRowBackground())
                }

                // App Icon picker (5 Perm & New Year icons)
                Section {
                    ForEach(AppIconOption.allCases) { icon in
                        let isSelected = selectedIconRaw == icon.rawValue
                        Button {
                            changeAppIcon(to: icon)
                        } label: {
                            HStack(spacing: 14) {
                                Image(icon.previewImageName)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 52, height: 52)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(isSelected ? permRed : .secondary.opacity(0.2), lineWidth: isSelected ? 2.5 : 0.8)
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
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(GlassRowBackground())
                    }
                } header: {
                    Text("Иконка приложения")
                } footer: {
                    if let err = iconErrorMessage {
                        Text(err)
                            .foregroundStyle(.red)
                    } else {
                        Text("Выберите пермскую или новогоднюю иконку для экрана «Домой».")
                    }
                }

                Section("О приложении") {
                    LabeledContent("Приложение", value: "Едем Пермь")
                        .listRowBackground(GlassRowBackground())
                    LabeledContent("Маршруты", value: "530 • 175 • 153")
                        .listRowBackground(GlassRowBackground())
                    LabeledContent("Источник ГЛОНАСС", value: "transport.permkrai.ru")
                        .listRowBackground(GlassRowBackground())
                    LabeledContent("Версия", value: appVersionText)
                        .listRowBackground(GlassRowBackground())

                    if let update = updateService.availableUpdate {
                        Button {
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
                        }
                        .listRowBackground(GlassRowBackground())
                    } else {
                        Button {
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
                        }
                        .disabled(updateService.isChecking)
                        .listRowBackground(GlassRowBackground())
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppGlassBackground())
            .contentMargins(.bottom, 96, for: .scrollContent)
            .navigationTitle("Настройки")
            .toolbarBackground(.hidden, for: .navigationBar)
        }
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

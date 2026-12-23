import SwiftUI

struct SettingsView: View {
    @AppStorage("appTheme") private var appThemeRaw: String = AppThemeOption.auto.rawValue
    @AppStorage("mapStyle") private var mapStyleRaw: String = MapStyleOption.standard.rawValue
    @AppStorage("showRouteLines") private var showRouteLines: Bool = true
    @AppStorage("selectedAppIcon") private var selectedIconRaw: String = AppIconOption.primary.rawValue

    @State private var iconErrorMessage: String?

    private let permRed = Color(red: 0.89, green: 0.118, blue: 0.141)

    var body: some View {
        NavigationStack {
            List {
                // Theme section
                Section("Оформление") {
                    Picker("Тема приложения", selection: $appThemeRaw) {
                        ForEach(AppThemeOption.allCases) { option in
                            Text(option.title).tag(option.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                // Map section
                Section("Карта") {
                    Picker("Стиль карты", selection: $mapStyleRaw) {
                        ForEach(MapStyleOption.allCases) { style in
                            Text(style.title).tag(style.rawValue)
                        }
                    }

                    Toggle("Показывать линии маршрутов", isOn: $showRouteLines)
                        .tint(permRed)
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
                    }
                } header: {
                    Text("Иконка приложения")
                } footer: {
                    if let err = iconErrorMessage {
                        Text(err)
                            .foregroundStyle(.red)
                    } else {
                        Text("Выберите классическую пермскую или новогоднюю иконку для экрана «Домой».")
                    }
                }

                Section("О приложении") {
                    LabeledContent("Приложение", value: "Едем Пермь")
                    LabeledContent("Маршруты", value: "530 • 175 • 153")
                    LabeledContent("Источник ГЛОНАСС", value: "transport.permkrai.ru")
                }
            }
            .contentMargins(.bottom, 96, for: .scrollContent)
            .navigationTitle("Настройки")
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

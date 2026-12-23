import Foundation

struct AppUpdateInfo: Identifiable, Equatable {
    let id: String
    let version: String
    let title: String
    let notes: String
    let downloadURL: URL
    let releasePageURL: URL
}

@MainActor
final class UpdateService: ObservableObject {
    static let shared = UpdateService()

    @Published var availableUpdate: AppUpdateInfo? = nil
    @Published var isChecking: Bool = false
    @Published var lastCheckMessage: String? = nil

    private let latestReleaseURL = URL(string: "https://api.github.com/repos/c3h999/EdemPerm/releases/latest")!
    private var hasCheckedOnLaunch = false

    var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.3.0"
    }

    private struct GitHubRelease: Decodable {
        let tag_name: String
        let name: String?
        let body: String?
        let html_url: String
        let assets: [Asset]

        struct Asset: Decodable {
            let name: String
            let browser_download_url: String
        }
    }

    func checkOnLaunchIfNeeded() async {
        guard !hasCheckedOnLaunch else { return }
        hasCheckedOnLaunch = true
        await checkForUpdates(silent: true)
    }

    func checkForUpdates(silent: Bool = false) async {
        isChecking = true
        if !silent {
            lastCheckMessage = nil
        }
        defer { isChecking = false }

        do {
            var req = URLRequest(url: latestReleaseURL)
            req.timeoutInterval = 10
            req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            req.setValue("EdemPerm-iOS/\(currentVersion)", forHTTPHeaderField: "User-Agent")

            let (data, response) = try await URLSession.shared.data(for: req)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                if !silent { lastCheckMessage = "Не удалось проверить обновления" }
                return
            }

            let release = try JSONDecoder().decode(GitHubRelease.self, from: data)
            let remoteVersion = release.tag_name.trimmingCharacters(in: CharacterSet(charactersIn: "vV "))

            if isVersion(remoteVersion, newerThan: currentVersion) {
                let ipaAsset = release.assets.first { $0.name.lowercased().hasSuffix(".ipa") }
                let downloadURL = URL(string: ipaAsset?.browser_download_url ?? release.html_url) ?? URL(string: release.html_url)!
                let releaseURL = URL(string: release.html_url) ?? downloadURL

                availableUpdate = AppUpdateInfo(
                    id: release.tag_name,
                    version: remoteVersion,
                    title: release.name ?? "Едем Пермь v\(remoteVersion)",
                    notes: release.body ?? "Вышла новая версия приложения.",
                    downloadURL: downloadURL,
                    releasePageURL: releaseURL
                )
                lastCheckMessage = "Доступна версия \(remoteVersion)"
            } else {
                availableUpdate = nil
                if !silent {
                    lastCheckMessage = "Установлена последняя версия (\(currentVersion))"
                }
            }
        } catch {
            if !silent {
                lastCheckMessage = "Нет связи с GitHub"
            }
        }
    }

    private func isVersion(_ lhs: String, newerThan rhs: String) -> Bool {
        let a = lhs.split(separator: ".").map { Int($0) ?? 0 }
        let b = rhs.split(separator: ".").map { Int($0) ?? 0 }
        let count = max(a.count, b.count)
        for i in 0..<count {
            let av = i < a.count ? a[i] : 0
            let bv = i < b.count ? b[i] : 0
            if av != bv {
                return av > bv
            }
        }
        return false
    }
}

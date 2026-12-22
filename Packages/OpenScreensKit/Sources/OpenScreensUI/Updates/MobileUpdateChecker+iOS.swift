#if os(iOS)
import Foundation
import Observation
import OpenScreensCore
import SwiftUI

@Observable
final class MobileUpdateChecker {
    private(set) var update: IOSReleaseFeed.Release?

    private let repository: String?
    private let originalBundleID: String?
    @ObservationIgnored private var isChecking = false
    @ObservationIgnored private var lastCheck: Date?

    init(isIsolated: Bool) {
        let info = Bundle.main.infoDictionary
        if !isIsolated, let configuredRepository = info?["OpenScreensUpdateRepository"] as? String,
           !configuredRepository.isEmpty {
            repository = configuredRepository
        } else {
            repository = nil
        }
        // A sideloading app can change CFBundleIdentifier during signing.
        originalBundleID = info?["OpenScreensUpdateBundleIdentifier"] as? String
    }

    var releasesURL: URL? {
        repository.flatMap { URL(string: "https://github.com/\($0)/releases") }
    }

    func checkIfNeeded() async {
        guard !isChecking,
              lastCheck.map({ Date().timeIntervalSince($0) >= 300 }) ?? true,
              let repository, let originalBundleID,
              let url = URL(string: "https://github.com/\(repository)/releases/latest/download/altstore.json"),
              let installedVersion = AppVersion.current,
              let buildString = Bundle.main.infoDictionary?["CFBundleVersion"] as? String,
              let installedBuild = AppVersion(buildString) else { return }

        isChecking = true
        defer { isChecking = false }
        let system = ProcessInfo.processInfo.operatingSystemVersion
        guard let systemVersion = AppVersion("\(system.majorVersion).\(system.minorVersion).\(system.patchVersion)") else {
            return
        }

        do {
            let request = URLRequest(url: url, timeoutInterval: 10)
            let (data, response) = try await URLSession.shared.data(for: request)
            try Task.checkCancellation()
            lastCheck = Date()
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return }
            let feed = try JSONDecoder().decode(IOSReleaseFeed.self, from: data)
            update = feed.update(
                in: repository, bundleID: originalBundleID, installedVersion: installedVersion,
                installedBuild: installedBuild, systemVersion: systemVersion)
        } catch {
            // Retry on a later foreground activation if the network is unavailable.
        }
    }
}

struct MobileUpdateBanner: View {
    @Environment(\.openURL) private var openURL
    let checker: MobileUpdateChecker

    var body: some View {
        if let update = checker.update {
            VStack(alignment: .leading, spacing: 8) {
                Label("OpenScreens \(update.version) is available", systemImage: "arrow.down.circle")
                    .font(.subheadline.weight(.semibold))
                Button("Update with SideStore") {
                    var link = URLComponents()
                    link.scheme = "sidestore"
                    link.host = "install"
                    link.queryItems = [URLQueryItem(name: "url", value: update.downloadURL.absoluteString)]
                    guard let url = link.url else { return }
                    openURL(url) { accepted in
                        if !accepted, let releasesURL = checker.releasesURL {
                            openURL(releasesURL)
                        }
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.bar)
        }
    }
}
#endif

import Foundation

/// Metadata for the iOS IPA that the fork publishes with its SideStore source.
public struct IOSReleaseFeed: Decodable, Sendable {
    private struct App: Decodable, Sendable {
        let bundleIdentifier: String
        let versions: [Release]
    }

    public struct Release: Decodable, Equatable, Sendable {
        public let version: String
        public let buildVersion: String
        public let downloadURL: URL
        private let minOSVersion: String

        fileprivate func canRun(on systemVersion: AppVersion) -> Bool {
            AppVersion(minOSVersion).map { $0 <= systemVersion } ?? false
        }
    }

    private let apps: [App]

    /// Accept only release assets from the repository embedded in the installed build.
    public func update(
        in repository: String,
        bundleID: String,
        installedVersion: AppVersion,
        installedBuild: AppVersion,
        systemVersion: AppVersion
    ) -> Release? {
        guard let app = apps.first(where: { $0.bundleIdentifier == bundleID }) else { return nil }
        return app.versions.first { release in
            guard let version = AppVersion(release.version),
                  let build = AppVersion(release.buildVersion),
                  version > installedVersion || (version == installedVersion && build > installedBuild),
                  release.canRun(on: systemVersion) else { return false }
            let expected = URL(string: "https://github.com/\(repository)/releases/download/ios-v\(release.version)/OpenScreens-unsigned.ipa")
            return release.downloadURL == expected
        }
    }
}

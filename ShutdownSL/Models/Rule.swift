import Foundation
import AppKit

struct Rule: Identifiable, Codable, Hashable {
    let id: UUID
    var wifiSSID: String
    var appBundleIdentifiers: [String]
    var isEnabled: Bool

    init(id: UUID = UUID(), wifiSSID: String = "", appBundleIdentifiers: [String] = [], isEnabled: Bool = true) {
        self.id = id
        self.wifiSSID = wifiSSID
        self.appBundleIdentifiers = appBundleIdentifiers
        self.isEnabled = isEnabled
    }
}

struct AppInfo: Identifiable, Equatable {
    let id: String // bundleIdentifier
    let name: String
    let icon: NSImage?

    var bundleIdentifier: String { id }

    static func == (lhs: AppInfo, rhs: AppInfo) -> Bool {
        lhs.id == rhs.id
    }
}

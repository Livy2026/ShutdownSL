import Foundation
import AppKit

enum KillResult {
    case success
    case notRunning
    case failed(appName: String)
}

final class AppKiller {
    private let gracefulTimeout: TimeInterval = 3.0

    func killApp(bundleIdentifier: String) async -> KillResult {
        let runningApps = NSWorkspace.shared.runningApplications
        guard let app = runningApps.first(where: { $0.bundleIdentifier == bundleIdentifier }) else {
            // App not found via NSWorkspace, try pkill directly by bundle ID
            let pkillResult = killWithPkill(bundleIdentifier: bundleIdentifier)
            return pkillResult ? .success : .notRunning
        }

        let appName = app.localizedName ?? bundleIdentifier
        let appPath = app.bundleURL?.path

        // Try graceful termination first
        if app.terminate() {
            let closed = await waitForTermination(app: app, timeout: gracefulTimeout)
            if closed {
                return .success
            }
        }

        // Try force termination via NSRunningApplication
        if app.forceTerminate() {
            let closed = await waitForTermination(app: app, timeout: 1.0)
            if closed {
                return .success
            }
        }

        // Try pkill with app name
        if killWithPkill(appName: appName) {
            try? await Task.sleep(nanoseconds: 500_000_000)
            if app.isTerminated {
                return .success
            }
        }

        // Try pkill with bundle path
        if let path = appPath {
            if killWithPkillPath(appPath: path) {
                try? await Task.sleep(nanoseconds: 500_000_000)
                if app.isTerminated {
                    return .success
                }
            }
        }

        // Try killall as last resort
        if killWithKillall(appName: appName) {
            try? await Task.sleep(nanoseconds: 500_000_000)
            if app.isTerminated {
                return .success
            }
        }

        return .failed(appName: appName)
    }

    private func killWithPkill(bundleIdentifier: String) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pkill")
        process.arguments = ["-f", bundleIdentifier]
        try? process.run()
        process.waitUntilExit()
        return process.terminationStatus == 0
    }

    private func killWithPkill(appName: String) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pkill")
        process.arguments = ["-f", appName]
        try? process.run()
        process.waitUntilExit()
        return process.terminationStatus == 0
    }

    private func killWithPkillPath(appPath: String) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pkill")
        process.arguments = ["-f", appPath]
        try? process.run()
        process.waitUntilExit()
        return process.terminationStatus == 0
    }

    private func killWithKillall(appName: String) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
        process.arguments = [appName]
        try? process.run()
        process.waitUntilExit()
        return process.terminationStatus == 0
    }

    func killApps(bundleIdentifiers: [String]) async -> [KillResult] {
        var results: [KillResult] = []
        for bundleId in bundleIdentifiers {
            let result = await killApp(bundleIdentifier: bundleId)
            results.append(result)
        }
        return results
    }

    private func waitForTermination(app: NSRunningApplication, timeout: TimeInterval) async -> Bool {
        let startTime = Date()
        while Date().timeIntervalSince(startTime) < timeout {
            if app.isTerminated {
                return true
            }
            try? await Task.sleep(nanoseconds: 100_000_000) // 0.1 second
        }
        return app.isTerminated
    }

    // Get all installed applications (recursively searches subdirectories)
    func getInstalledApps() -> [AppInfo] {
        var apps: [AppInfo] = []
        var seenBundleIds = Set<String>()
        let fileManager = FileManager.default

        let appDirectories = [
            "/Applications",
            "/System/Applications",
            NSHomeDirectory() + "/Applications"
        ]

        for directory in appDirectories {
            findApps(in: directory, fileManager: fileManager, apps: &apps, seenBundleIds: &seenBundleIds)
        }

        return apps.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func findApps(in directory: String, fileManager: FileManager, apps: inout [AppInfo], seenBundleIds: inout Set<String>) {
        guard let contents = try? fileManager.contentsOfDirectory(atPath: directory) else { return }

        for item in contents {
            let fullPath = (directory as NSString).appendingPathComponent(item)
            var isDirectory: ObjCBool = false

            guard fileManager.fileExists(atPath: fullPath, isDirectory: &isDirectory) else { continue }

            if item.hasSuffix(".app") {
                // Found an app
                if let bundle = Bundle(path: fullPath),
                   let bundleId = bundle.bundleIdentifier,
                   !seenBundleIds.contains(bundleId) {
                    seenBundleIds.insert(bundleId)

                    let name = bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
                        ?? bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
                        ?? (item as NSString).deletingPathExtension

                    let icon = NSWorkspace.shared.icon(forFile: fullPath)
                    apps.append(AppInfo(id: bundleId, name: name, icon: icon))
                }
            } else if isDirectory.boolValue {
                // Recurse into subdirectory (but not too deep)
                let depth = fullPath.components(separatedBy: "/").count
                if depth < 6 { // Limit recursion depth
                    findApps(in: fullPath, fileManager: fileManager, apps: &apps, seenBundleIds: &seenBundleIds)
                }
            }
        }
    }

    // Get currently running applications
    func getRunningApps() -> [AppInfo] {
        return NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap { app -> AppInfo? in
                guard let bundleId = app.bundleIdentifier else { return nil }
                let name = app.localizedName ?? bundleId
                return AppInfo(id: bundleId, name: name, icon: app.icon)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}

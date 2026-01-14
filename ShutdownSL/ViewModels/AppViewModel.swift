import Foundation
import Combine
import SwiftUI

@MainActor
final class AppViewModel: ObservableObject {
    @Published var rules: [Rule] = []
    @Published var isMonitoringEnabled: Bool = true {
        didSet {
            if isMonitoringEnabled {
                wifiMonitor.startMonitoring()
            } else {
                wifiMonitor.stopMonitoring()
            }
            saveSettings()
        }
    }
    @Published var currentSSID: String?
    @Published var installedApps: [AppInfo] = []

    private let wifiMonitor = WiFiMonitor()
    private let appKiller = AppKiller()
    private var cancellables = Set<AnyCancellable>()

    private let rulesKey = "savedRules"
    private let monitoringEnabledKey = "monitoringEnabled"

    init() {
        loadSettings()
        setupBindings()
        loadInstalledApps()
        requestNotificationPermission()

        if isMonitoringEnabled {
            wifiMonitor.startMonitoring()
            // Check current WiFi on startup after a delay (system_profiler needs time)
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
                self?.refreshWiFiAndTrigger()
            }
        }
    }

    private func checkCurrentWiFiAndTrigger() {
        print("[ShutdownSL] checkCurrentWiFiAndTrigger called")
        print("[ShutdownSL] isMonitoringEnabled: \(isMonitoringEnabled)")
        print("[ShutdownSL] wifiMonitor.currentSSID: \(wifiMonitor.currentSSID ?? "nil")")
        print("[ShutdownSL] rules count: \(rules.count)")

        guard isMonitoringEnabled else {
            print("[ShutdownSL] Monitoring disabled, skipping")
            return
        }
        if let ssid = wifiMonitor.currentSSID {
            print("[ShutdownSL] Found SSID: \(ssid), triggering rules")
            currentSSID = ssid
            handleWiFiChange(to: ssid)
        } else {
            print("[ShutdownSL] No SSID found yet")
        }
    }

    private func setupBindings() {
        // Update UI when WiFi changes
        wifiMonitor.$currentSSID
            .receive(on: DispatchQueue.main)
            .sink { [weak self] ssid in
                self?.currentSSID = ssid
            }
            .store(in: &cancellables)

        // Check and kill apps on EVERY WiFi check (not just on change)
        // This ensures apps opened after connecting to target WiFi are also killed
        wifiMonitor.onSSIDChecked = { [weak self] ssid in
            guard let self = self, let ssid = ssid else { return }
            self.handleWiFiCheck(ssid: ssid)
        }
    }

    // Called every time WiFi is checked (not just on change)
    private func handleWiFiCheck(ssid: String) {
        guard isMonitoringEnabled else { return }

        let matchingRules = rules.filter { $0.isEnabled && $0.wifiSSID == ssid }

        for rule in matchingRules {
            Task {
                await killAppsForRule(rule)
            }
        }
    }

    private func handleWiFiChange(to ssid: String) {
        print("[ShutdownSL] handleWiFiChange called with SSID: \(ssid)")
        guard isMonitoringEnabled else {
            print("[ShutdownSL] Monitoring disabled")
            return
        }

        print("[ShutdownSL] Checking \(rules.count) rules")
        for rule in rules {
            print("[ShutdownSL] Rule: WiFi='\(rule.wifiSSID)', enabled=\(rule.isEnabled), apps=\(rule.appBundleIdentifiers)")
        }

        let matchingRules = rules.filter { $0.isEnabled && $0.wifiSSID == ssid }
        print("[ShutdownSL] Found \(matchingRules.count) matching rules")

        for rule in matchingRules {
            print("[ShutdownSL] Executing rule for WiFi '\(rule.wifiSSID)', killing apps: \(rule.appBundleIdentifiers)")
            Task {
                await killAppsForRule(rule)
            }
        }
    }

    private func killAppsForRule(_ rule: Rule) async {
        for bundleId in rule.appBundleIdentifiers {
            let result = await appKiller.killApp(bundleIdentifier: bundleId)
            switch result {
            case .success:
                let appName = installedApps.first { $0.bundleIdentifier == bundleId }?.name ?? bundleId
                NotificationService.shared.sendAppKilledNotification(appName: appName, wifiSSID: rule.wifiSSID)
            case .failed(let appName):
                NotificationService.shared.sendFailedToKillNotification(appName: appName, wifiSSID: rule.wifiSSID)
            case .notRunning:
                break
            }
        }
    }

    func addRule() {
        let newRule = Rule()
        rules.append(newRule)
        saveSettings()
    }

    func deleteRule(_ rule: Rule) {
        rules.removeAll { $0.id == rule.id }
        saveSettings()
    }

    func updateRule(_ rule: Rule) {
        if let index = rules.firstIndex(where: { $0.id == rule.id }) {
            rules[index] = rule
            saveSettings()
        }
    }

    func loadInstalledApps() {
        installedApps = appKiller.getInstalledApps()
    }

    func saveRules() {
        saveSettings()
    }

    // Test function to manually trigger all enabled rules
    func testKillRules() {
        print("Testing kill rules...")
        print("Current SSID: \(currentSSID ?? "nil")")
        print("Rules count: \(rules.count)")

        for rule in rules where rule.isEnabled {
            print("Processing rule: WiFi=\(rule.wifiSSID), Apps=\(rule.appBundleIdentifiers)")
            Task {
                await killAppsForRule(rule)
            }
        }
    }

    // Refresh WiFi detection and trigger rules if matched
    func refreshWiFiAndTrigger() {
        // Force refresh WiFi SSID
        wifiMonitor.stopMonitoring()
        wifiMonitor.startMonitoring()

        // Wait a moment for WiFi detection, then trigger
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            self?.checkCurrentWiFiAndTrigger()
        }
    }

    private func requestNotificationPermission() {
        Task {
            _ = await NotificationService.shared.requestAuthorization()
        }
    }

    // MARK: - Persistence

    private func loadSettings() {
        if let data = UserDefaults.standard.data(forKey: rulesKey),
           let decoded = try? JSONDecoder().decode([Rule].self, from: data) {
            rules = decoded
        }

        isMonitoringEnabled = UserDefaults.standard.object(forKey: monitoringEnabledKey) as? Bool ?? true
    }

    private func saveSettings() {
        if let encoded = try? JSONEncoder().encode(rules) {
            UserDefaults.standard.set(encoded, forKey: rulesKey)
        }
        UserDefaults.standard.set(isMonitoringEnabled, forKey: monitoringEnabledKey)
    }
}

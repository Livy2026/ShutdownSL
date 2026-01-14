import Foundation
import CoreWLAN
import CoreLocation
import Combine

final class WiFiMonitor: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var currentSSID: String?
    @Published private(set) var isMonitoring: Bool = false
    @Published private(set) var locationAuthorized: Bool = false

    private let client: CWWiFiClient
    private let locationManager: CLLocationManager
    private var timer: Timer?
    private let checkInterval: TimeInterval = 5.0

    var onSSIDChanged: ((String?) -> Void)?
    var onSSIDChecked: ((String?) -> Void)?  // Called on every check, not just on change

    override init() {
        self.client = CWWiFiClient.shared()
        self.locationManager = CLLocationManager()
        super.init()

        self.locationManager.delegate = self
        checkLocationAuthorization()
    }

    func requestLocationPermission() {
        locationManager.requestWhenInUseAuthorization()
    }

    private func checkLocationAuthorization() {
        let status = locationManager.authorizationStatus
        locationAuthorized = (status == .authorized || status == .authorizedAlways)

        if locationAuthorized {
            currentSSID = fetchCurrentSSID()
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        checkLocationAuthorization()
        if locationAuthorized {
            currentSSID = fetchCurrentSSID()
        }
    }

    func startMonitoring() {
        guard !isMonitoring else { return }

        // Request location permission if not authorized
        if !locationAuthorized {
            requestLocationPermission()
        }

        isMonitoring = true

        timer = Timer.scheduledTimer(withTimeInterval: checkInterval, repeats: true) { [weak self] _ in
            self?.checkWiFiStatus()
        }
        timer?.fire()
    }

    func stopMonitoring() {
        timer?.invalidate()
        timer = nil
        isMonitoring = false
    }

    private func checkWiFiStatus() {
        let newSSID = fetchCurrentSSID()

        // Always notify on every check (for continuous app monitoring)
        DispatchQueue.main.async {
            self.onSSIDChecked?(newSSID)
        }

        // Only update published property on change
        if newSSID != currentSSID {
            DispatchQueue.main.async {
                self.currentSSID = newSSID
                self.onSSIDChanged?(newSSID)
            }
        }
    }

    private func fetchCurrentSSID() -> String? {
        // Try CoreWLAN first (needs location permission)
        if locationAuthorized {
            if let ssid = client.interface()?.ssid() {
                print("Got SSID via CoreWLAN: \(ssid)")
                return ssid
            }
        }

        // Fallback: use system_profiler command
        if let ssid = getSSIDViaSystemProfiler() {
            print("Got SSID via system_profiler: \(ssid)")
            return ssid
        }

        // Fallback: use networksetup command
        if let ssid = getSSIDViaNetworkSetup() {
            print("Got SSID via networksetup: \(ssid)")
            return ssid
        }

        print("Could not get SSID")
        return nil
    }

    private func getSSIDViaSystemProfiler() -> String? {
        let process = Process()
        let pipe = Pipe()

        process.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
        process.arguments = ["SPAirPortDataType", "-json"]
        process.standardOutput = pipe

        do {
            try process.run()
            process.waitUntilExit()

            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let airportData = json["SPAirPortDataType"] as? [[String: Any]] {
                for item in airportData {
                    if let interfaces = item["spairport_airport_interfaces"] as? [[String: Any]] {
                        for interface in interfaces {
                            if let currentNetwork = interface["spairport_current_network_information"] as? [String: Any],
                               let ssid = currentNetwork["_name"] as? String {
                                return ssid
                            }
                        }
                    }
                }
            }
        } catch {
            print("system_profiler error: \(error)")
        }
        return nil
    }

    private func getSSIDViaNetworkSetup() -> String? {
        // Try common interface names
        for interface in ["en0", "en1", "en2"] {
            let process = Process()
            let pipe = Pipe()

            process.executableURL = URL(fileURLWithPath: "/usr/sbin/networksetup")
            process.arguments = ["-getairportnetwork", interface]
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice

            do {
                try process.run()
                process.waitUntilExit()

                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                if let output = String(data: data, encoding: .utf8) {
                    // Output format: "Current Wi-Fi Network: SSID_NAME"
                    if output.contains("Current Wi-Fi Network:") {
                        let parts = output.components(separatedBy: ":")
                        if parts.count >= 2 {
                            return parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
                        }
                    }
                }
            } catch {
                continue
            }
        }
        return nil
    }

    deinit {
        stopMonitoring()
    }
}

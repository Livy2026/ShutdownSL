import SwiftUI

@main
struct ShutdownSLApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var viewModel = AppViewModel()

    var body: some Scene {
        // Main settings window
        WindowGroup("ShutdownSL", id: "main") {
            SettingsView(viewModel: viewModel)
                .onAppear {
                    AppDelegate.shared = appDelegate
                    appDelegate.viewModel = viewModel
                }
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 700, height: 500)
        .commands {
            CommandGroup(replacing: .newItem) { }
        }

        // Menu bar icon
        MenuBarExtra {
            MenuBarContentView(viewModel: viewModel)
        } label: {
            if viewModel.isMonitoringEnabled {
                Image("MenuBarIcon")
            } else {
                Image(systemName: "wifi")
            }
        }
        .menuBarExtraStyle(.window)
    }
}

class AppDelegate: NSObject, NSApplicationDelegate, ObservableObject {
    static var shared: AppDelegate?
    var viewModel: AppViewModel?
    var mainWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Find and store reference to main window
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            self.findMainWindow()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return true
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        // Check if we have any visible content windows
        let hasContentWindow = NSApplication.shared.windows.contains {
            $0.isVisible && !$0.title.isEmpty && $0.title != "Item-0"
        }
        if !hasContentWindow {
            showMainWindow()
        }
    }

    private func findMainWindow() {
        for window in NSApplication.shared.windows {
            if window.title == "ShutdownSL" || window.contentView?.subviews.first != nil {
                if window.className.contains("AppKitWindow") {
                    mainWindow = window
                    break
                }
            }
        }
    }

    func showMainWindow() {
        // First try to show existing window
        for window in NSApplication.shared.windows {
            if window.title == "ShutdownSL" {
                window.makeKeyAndOrderFront(nil)
                NSApp.activate(ignoringOtherApps: true)
                return
            }
        }

        // Create new window if needed
        NSApp.activate(ignoringOtherApps: true)

        // Use a timer to ensure window appears
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            for window in NSApplication.shared.windows {
                if window.title == "ShutdownSL" || (window.contentViewController != nil && window.className.contains("AppKit")) {
                    window.makeKeyAndOrderFront(nil)
                    NSApp.activate(ignoringOtherApps: true)
                    return
                }
            }
        }
    }
}

struct MenuBarContentView: View {
    @ObservedObject var viewModel: AppViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Status section
            HStack {
                Circle()
                    .fill(viewModel.isMonitoringEnabled ? Color.green : Color.gray)
                    .frame(width: 8, height: 8)
                Text(viewModel.isMonitoringEnabled ? "Monitoring" : "Paused")
                    .font(.headline)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)

            Divider()

            // Current WiFi
            HStack {
                Image(systemName: "wifi")
                Text(viewModel.currentSSID ?? "Not connected")
                    .foregroundColor(viewModel.currentSSID == nil ? .secondary : .primary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)

            // Rules count
            HStack {
                Image(systemName: "list.bullet")
                Text("\(viewModel.rules.count) rule(s)")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)

            Divider()

            // Toggle monitoring
            Toggle(isOn: $viewModel.isMonitoringEnabled) {
                Text("Enable monitoring")
            }
            .toggleStyle(.switch)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)

            Divider()

            // Settings button
            MenuBarButton(title: "Settings...", icon: "gear") {
                AppDelegate.shared?.showMainWindow()
            }

            // Quit button
            MenuBarButton(title: "Quit", icon: "power") {
                NSApplication.shared.terminate(nil)
            }
        }
        .padding(.vertical, 8)
        .frame(width: 200)
    }
}

struct MenuBarButton: View {
    let title: String
    let icon: String
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack {
                Image(systemName: icon)
                Text(title)
                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isHovered ? Color.accentColor.opacity(0.8) : Color.clear)
            .foregroundColor(isHovered ? .white : .primary)
            .cornerRadius(4)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
        .padding(.horizontal, 4)
    }
}

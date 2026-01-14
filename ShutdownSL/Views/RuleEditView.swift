import SwiftUI

struct RuleEditView: View {
    @Binding var rule: Rule
    let installedApps: [AppInfo]
    var onUpdate: () -> Void = {}

    @State private var showingAppPicker = false

    var selectedApps: [AppInfo] {
        installedApps.filter { rule.appBundleIdentifiers.contains($0.bundleIdentifier) }
    }

    var body: some View {
        Form {
            Section {
                Toggle("Enable rule", isOn: $rule.isEnabled)
                    .onChange(of: rule.isEnabled) { _ in onUpdate() }
            }

            Section("WiFi Network") {
                TextField("WiFi name (SSID)", text: $rule.wifiSSID)
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: rule.wifiSSID) { _ in onUpdate() }
            }

            Section("Apps to close") {
                VStack(alignment: .leading, spacing: 8) {
                    // Selected apps list
                    if selectedApps.isEmpty {
                        Text("No apps selected")
                            .foregroundColor(.secondary)
                            .padding(.vertical, 8)
                    } else {
                        ForEach(selectedApps) { app in
                            HStack {
                                if let icon = app.icon {
                                    Image(nsImage: icon)
                                        .resizable()
                                        .frame(width: 24, height: 24)
                                }
                                Text(app.name)
                                Spacer()
                                Button {
                                    rule.appBundleIdentifiers.removeAll { $0 == app.bundleIdentifier }
                                    onUpdate()
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.vertical, 2)
                        }
                    }

                    Divider()

                    Button {
                        showingAppPicker = true
                    } label: {
                        Label("Add app", systemImage: "plus")
                    }
                }
            }
        }
        .formStyle(.grouped)
        .padding()
        .sheet(isPresented: $showingAppPicker) {
            AppPickerView(
                installedApps: installedApps,
                selectedBundleIds: rule.appBundleIdentifiers,
                onDone: { newSelection in
                    rule.appBundleIdentifiers = newSelection
                    onUpdate()
                }
            )
        }
    }
}

struct AppPickerView: View {
    let installedApps: [AppInfo]
    let selectedBundleIds: [String]
    let onDone: ([String]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    @State private var localSelection: Set<String> = []

    var filteredApps: [AppInfo] {
        if searchText.isEmpty {
            return installedApps
        }
        return installedApps.filter {
            $0.name.localizedCaseInsensitiveContains(searchText) ||
            $0.bundleIdentifier.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Search bar
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField("Search apps...", text: $searchText)
                    .textFieldStyle(.plain)
            }
            .padding()
            .background(Color(NSColor.controlBackgroundColor))

            Divider()

            // App list
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(filteredApps) { app in
                        Button {
                            toggleSelection(app.bundleIdentifier)
                        } label: {
                            HStack {
                                if let icon = app.icon {
                                    Image(nsImage: icon)
                                        .resizable()
                                        .frame(width: 32, height: 32)
                                }

                                VStack(alignment: .leading) {
                                    Text(app.name)
                                        .fontWeight(.medium)
                                        .foregroundColor(.primary)
                                    Text(app.bundleIdentifier)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }

                                Spacer()

                                if localSelection.contains(app.bundleIdentifier) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(.accentColor)
                                        .font(.title2)
                                } else {
                                    Image(systemName: "circle")
                                        .foregroundColor(.secondary)
                                        .font(.title2)
                                }
                            }
                            .padding(.horizontal)
                            .padding(.vertical, 10)
                            .background(localSelection.contains(app.bundleIdentifier) ? Color.accentColor.opacity(0.1) : Color.clear)
                        }
                        .buttonStyle(.plain)

                        Divider()
                            .padding(.leading, 56)
                    }
                }
            }

            Divider()

            // Bottom bar
            HStack {
                Text("\(localSelection.count) selected")
                    .foregroundColor(.secondary)
                Spacer()
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("Done") {
                    onDone(Array(localSelection))
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
            }
            .padding()
        }
        .frame(width: 450, height: 550)
        .onAppear {
            localSelection = Set(selectedBundleIds)
        }
    }

    private func toggleSelection(_ bundleId: String) {
        if localSelection.contains(bundleId) {
            localSelection.remove(bundleId)
        } else {
            localSelection.insert(bundleId)
        }
    }
}

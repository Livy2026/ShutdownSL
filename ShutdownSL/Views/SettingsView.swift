import SwiftUI

struct SettingsView: View {
    @ObservedObject var viewModel: AppViewModel
    @State private var selectedRuleId: UUID?
    @Environment(\.dismiss) private var dismiss

    var selectedRuleIndex: Int? {
        guard let id = selectedRuleId else { return nil }
        return viewModel.rules.firstIndex { $0.id == id }
    }

    var body: some View {
        HSplitView {
            // Left: Rule list
            VStack(alignment: .leading, spacing: 0) {
                List(selection: $selectedRuleId) {
                    ForEach(viewModel.rules) { rule in
                        RuleRowView(rule: rule)
                            .tag(rule.id)
                    }
                    .onDelete { indexSet in
                        for index in indexSet {
                            viewModel.deleteRule(viewModel.rules[index])
                        }
                    }
                }
                .listStyle(.sidebar)

                Divider()

                HStack {
                    Button {
                        viewModel.addRule()
                        selectedRuleId = viewModel.rules.last?.id
                    } label: {
                        Image(systemName: "plus")
                    }

                    Button {
                        if let index = selectedRuleIndex {
                            viewModel.deleteRule(viewModel.rules[index])
                            selectedRuleId = nil
                        }
                    } label: {
                        Image(systemName: "minus")
                    }
                    .disabled(selectedRuleId == nil)

                    Spacer()
                }
                .padding(8)
            }
            .frame(minWidth: 200, maxWidth: 300)

            // Right: Rule detail
            if let index = selectedRuleIndex {
                RuleEditView(
                    rule: $viewModel.rules[index],
                    installedApps: viewModel.installedApps,
                    onUpdate: { viewModel.saveRules() }
                )
            } else {
                VStack {
                    Spacer()
                    Text("Select or create a rule")
                        .foregroundColor(.secondary)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(minWidth: 600, minHeight: 400)
        .toolbar {
            ToolbarItem(placement: .automatic) {
                // Current WiFi indicator
                HStack(spacing: 4) {
                    Image(systemName: "wifi")
                    Text(viewModel.currentSSID ?? "Not connected")
                        .foregroundColor(viewModel.currentSSID == nil ? .secondary : .primary)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.secondary.opacity(0.1))
                .cornerRadius(6)
            }
        }
    }
}

struct RuleRowView: View {
    let rule: Rule

    var body: some View {
        HStack {
            Circle()
                .fill(rule.isEnabled ? Color.green : Color.gray)
                .frame(width: 8, height: 8)

            VStack(alignment: .leading) {
                Text(rule.wifiSSID.isEmpty ? "New rule" : rule.wifiSSID)
                    .fontWeight(.medium)
                Text("\(rule.appBundleIdentifiers.count) app(s)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

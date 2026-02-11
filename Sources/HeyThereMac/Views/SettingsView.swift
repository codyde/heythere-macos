import SwiftUI

struct SettingsView: View {
    @State private var settings: UserSettings?
    @State private var preferredModel = "claude-sonnet-4-5-20250929"
    @State private var soulMd = ""
    @State private var isLoading = true
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var profiles = ProfileStore.profiles
    @State private var activeProfileId = ProfileStore.activeId
    @State private var newProfileName = ""
    @State private var newProfileURL = ""
    @Environment(\.dismiss) private var dismiss

    private let availableModels = [
        ("claude-sonnet-4-5-20250929", "Claude Sonnet 4.5"),
        ("claude-opus-4-6", "Claude Opus 4"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Settings")
                    .font(.title2)
                    .fontWeight(.semibold)
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.escape)
            }
            .padding(20)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Model Selection
                    GroupBox("Model") {
                        Picker("Preferred Model", selection: $preferredModel) {
                            ForEach(availableModels, id: \.0) { model in
                                Text(model.1).tag(model.0)
                            }
                        }
                        .pickerStyle(.radioGroup)
                        .padding(8)
                    }

                    // Soul / System Prompt
                    GroupBox("Personality (Soul)") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(
                                "Customize the assistant's behavior with a system prompt."
                            )
                            .font(.caption)
                            .foregroundStyle(.secondary)

                            TextEditor(text: $soulMd)
                                .font(.system(.body, design: .monospaced))
                                .frame(minHeight: 100)
                                .scrollContentBackground(.hidden)
                                .padding(8)
                                .background(
                                    Color(nsColor: .controlBackgroundColor).opacity(
                                        0.3))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .padding(8)
                    }

                    // Connection Profiles
                    GroupBox("Connection Profiles") {
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(profiles) { profile in
                                HStack {
                                    Image(
                                        systemName: profile.id == activeProfileId
                                            ? "checkmark.circle.fill"
                                            : "circle"
                                    )
                                    .foregroundStyle(
                                        profile.id == activeProfileId
                                            ? .green : .secondary)
                                    .onTapGesture {
                                        ProfileStore.setActive(profile.id)
                                        activeProfileId = profile.id
                                    }

                                    VStack(alignment: .leading) {
                                        Text(profile.name)
                                            .font(.system(size: 13, weight: .medium))
                                        Text(profile.url)
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                    }

                                    Spacer()

                                    if profiles.count > 1 {
                                        Button(role: .destructive) {
                                            ProfileStore.remove(profile.id)
                                            profiles = ProfileStore.profiles
                                            activeProfileId = ProfileStore.activeId
                                        } label: {
                                            Image(systemName: "trash")
                                                .font(.caption)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }

                            Divider()

                            HStack {
                                TextField("Name", text: $newProfileName)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 120)
                                TextField("URL", text: $newProfileURL)
                                    .textFieldStyle(.roundedBorder)
                                Button("Add") {
                                    guard !newProfileName.isEmpty,
                                        !newProfileURL.isEmpty
                                    else { return }
                                    let profile = ConnectionProfile(
                                        name: newProfileName, url: newProfileURL)
                                    ProfileStore.add(profile)
                                    profiles = ProfileStore.profiles
                                    newProfileName = ""
                                    newProfileURL = ""
                                }
                                .disabled(
                                    newProfileName.isEmpty || newProfileURL.isEmpty)
                            }
                        }
                        .padding(8)
                    }

                    // Save button
                    HStack {
                        Spacer()
                        if isSaving {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Button("Save Settings") {
                                saveSettings()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Color(red: 0.45, green: 0.30, blue: 0.85))
                        }
                    }

                    if let error = errorMessage {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
                .padding(20)
            }
        }
        .onAppear { loadSettings() }
    }

    private func loadSettings() {
        Task {
            do {
                let s = try await APIClient.shared.getSettings()
                await MainActor.run {
                    self.preferredModel = s.preferredModel
                    self.soulMd = s.soulMd
                    self.isLoading = false
                }
            } catch {
                await MainActor.run {
                    self.isLoading = false
                }
            }
        }
    }

    private func saveSettings() {
        isSaving = true
        errorMessage = nil
        let newSettings = UserSettings(preferredModel: preferredModel, soulMd: soulMd)

        Task {
            do {
                _ = try await APIClient.shared.updateSettings(newSettings)
                await MainActor.run {
                    self.isSaving = false
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = error.localizedDescription
                    self.isSaving = false
                }
            }
        }
    }
}

import SwiftUI

struct ConnectionProfilesView: View {
    var onProfileSwitch: (() -> Void)?
    /// When false, tapping a profile switches immediately (used on the
    /// pre-auth screen where there is no active session to invalidate).
    var confirmBeforeSwitch: Bool = true
    @State private var profiles: [ConnectionProfile] = []
    @State private var activeId: String?
    @State private var editingProfile: ConnectionProfile?
    @State private var showAddSheet = false
    @State private var showSwitchConfirm = false
    @State private var pendingSwitchId: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            Section {
                ForEach(profiles) { profile in
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(profile.name)
                                .font(.body)
                                .fontWeight(profile.id == activeId ? .semibold : .regular)
                            Text(profile.url)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }

                        Spacer()

                        if profile.id == activeId {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if profile.id != activeId {
                            if confirmBeforeSwitch {
                                pendingSwitchId = profile.id
                                showSwitchConfirm = true
                            } else {
                                ProfileStore.setActive(profile.id)
                                reload()
                                onProfileSwitch?()
                            }
                        }
                    }
                    .contextMenu {
                        Button {
                            editingProfile = profile
                        } label: {
                            Label("Edit", systemImage: "pencil")
                        }
                        if profiles.count > 1 {
                            Button(role: .destructive) {
                                deleteProfile(profile)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            } header: {
                Text("Servers")
            } footer: {
                Text(confirmBeforeSwitch
                     ? "Tap a profile to connect. Switching servers requires re-authentication."
                     : "Tap a profile to select it, or add a new server.")
            }
        }
        .navigationTitle("Connections")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showAddSheet = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            ProfileFormView { profile in
                ProfileStore.add(profile)
                reload()
            }
        }
        .sheet(item: $editingProfile) { profile in
            ProfileFormView(existing: profile) { updated in
                ProfileStore.update(updated)
                reload()
            }
        }
        .confirmationDialog(
            "Switch Server",
            isPresented: $showSwitchConfirm,
            titleVisibility: .visible
        ) {
            Button("Switch") {
                guard let id = pendingSwitchId else { return }
                ProfileStore.setActive(id)
                onProfileSwitch?()
            }
            Button("Cancel", role: .cancel) {
                pendingSwitchId = nil
            }
        } message: {
            Text("Switching servers will sign you out of the current session. You'll need to authenticate with the new server.")
        }
        .onAppear { reload() }
    }

    private func reload() {
        profiles = ProfileStore.profiles
        activeId = ProfileStore.active?.id
    }

    private func deleteProfile(_ profile: ConnectionProfile) {
        let wasActive = profile.id == activeId
        ProfileStore.remove(profile.id)
        reload()
        if wasActive {
            onProfileSwitch?()
        }
    }
}

// MARK: - Add / Edit Form

struct ProfileFormView: View {
    var existing: ConnectionProfile?
    var onSave: (ConnectionProfile) -> Void

    @State private var name: String
    @State private var url: String
    @State private var testStatus: TestStatus = .idle
    @Environment(\.dismiss) private var dismiss

    enum TestStatus {
        case idle, testing, success, failed(String)
    }

    init(existing: ConnectionProfile? = nil, onSave: @escaping (ConnectionProfile) -> Void) {
        self.existing = existing
        self.onSave = onSave
        _name = State(initialValue: existing?.name ?? "")
        _url = State(initialValue: existing?.url ?? "https://")
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
            && !url.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Button("Cancel") { dismiss() }
                Spacer()
                Text(existing != nil ? "Edit Profile" : "New Profile")
                    .font(.headline)
                Spacer()
                Button("Save") { save() }
                    .disabled(!canSave)
            }
            .padding(16)

            Divider()

            Form {
                Section("Profile") {
                    TextField("Name", text: $name)
                    TextField("Server URL", text: $url)
                        .autocorrectionDisabled()
                }

                Section {
                    Button {
                        testConnection()
                    } label: {
                        HStack {
                            Text("Test Connection")
                            Spacer()
                            switch testStatus {
                            case .idle:
                                EmptyView()
                            case .testing:
                                ProgressView()
                                    .controlSize(.small)
                            case .success:
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                            case .failed:
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.red)
                            }
                        }
                    }

                    if case .failed(let msg) = testStatus {
                        Text(msg)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                } footer: {
                    Text("Verifies the server is reachable at the given URL.")
                }
            }
            .formStyle(.grouped)
        }
        .frame(width: 420, height: 340)
    }

    private func save() {
        var trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)

        if !trimmed.hasPrefix("http://") && !trimmed.hasPrefix("https://") {
            trimmed = "https://" + trimmed
        }

        if trimmed.hasSuffix("/") {
            trimmed = String(trimmed.dropLast())
        }

        if var existing {
            existing.name = name.trimmingCharacters(in: .whitespaces)
            existing.url = trimmed
            onSave(existing)
        } else {
            let profile = ConnectionProfile(
                name: name.trimmingCharacters(in: .whitespaces),
                url: trimmed
            )
            onSave(profile)
        }
        dismiss()
    }

    private func testConnection() {
        let trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)
        var base = trimmed
        if !base.hasPrefix("http://") && !base.hasPrefix("https://") {
            base = "https://" + base
        }
        if base.hasSuffix("/") { base = String(base.dropLast()) }

        guard let testURL = URL(string: base) else {
            testStatus = .failed("Invalid URL")
            return
        }

        testStatus = .testing
        Task {
            do {
                var request = URLRequest(url: testURL)
                request.timeoutInterval = 10
                let (_, response) = try await URLSession.shared.data(for: request)
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                await MainActor.run {
                    if (200...499).contains(status) {
                        testStatus = .success
                    } else {
                        testStatus = .failed("Server returned \(status)")
                    }
                }
            } catch {
                await MainActor.run {
                    testStatus = .failed(error.localizedDescription)
                }
            }
        }
    }
}

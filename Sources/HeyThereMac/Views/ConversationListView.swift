import SwiftUI

struct ConversationListView: View {
    @Bindable var viewModel: ConversationListViewModel
    @Binding var selectedSession: Session?
    let onSignOut: () -> Void

    @State private var renamingSession: Session?
    @State private var renameText = ""
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Threads")
                    .font(.headline)
                    .foregroundStyle(.primary)

                Spacer()

                Button(action: createNewChat) {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("New chat")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            Divider()

            // Session list
            if viewModel.isLoading && viewModel.sessions.isEmpty {
                Spacer()
                ProgressView()
                    .progressViewStyle(.circular)
                    .controlSize(.small)
                Spacer()
            } else if viewModel.sessions.isEmpty {
                Spacer()
                VStack(spacing: 8) {
                    Image(systemName: "bubble.left.and.bubble.right")
                        .font(.system(size: 32))
                        .foregroundStyle(.tertiary)
                    Text("No conversations yet")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            } else {
                List(selection: $selectedSession) {
                    ForEach(viewModel.sessions) { session in
                        sessionRow(session)
                            .tag(session)
                    }
                }
                .listStyle(.sidebar)
                .scrollContentBackground(.hidden)
            }

            Divider()

            // Bottom bar
            HStack {
                Button(action: { showSettings.toggle() }) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Settings")

                Spacer()

                Button(action: onSignOut) {
                    Image(systemName: "rectangle.portrait.and.arrow.right")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Sign out")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.5))
        .onAppear {
            viewModel.loadSessions()
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .frame(minWidth: 400, minHeight: 300)
        }
    }

    private func sessionRow(_ session: Session) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if renamingSession?.id == session.id {
                TextField("Title", text: $renameText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, weight: .medium))
                    .onSubmit {
                        viewModel.renameSession(session, to: renameText)
                        renamingSession = nil
                    }
                    .onExitCommand {
                        renamingSession = nil
                    }
            } else {
                Text(session.title)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            Text(formattedDate(session.updatedAt))
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 2)
        .contextMenu {
            Button("Rename") {
                renameText = session.title
                renamingSession = session
            }
            Divider()
            Button("Delete", role: .destructive) {
                if selectedSession?.id == session.id {
                    selectedSession = nil
                }
                viewModel.deleteSession(session)
            }
        }
    }

    private func createNewChat() {
        viewModel.createSession { session in
            selectedSession = session
        }
    }

    private func formattedDate(_ isoString: String) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = formatter.date(from: isoString)
            ?? ISO8601DateFormatter().date(from: isoString)
        else {
            return isoString
        }

        let relative = RelativeDateTimeFormatter()
        relative.unitsStyle = .abbreviated
        return relative.localizedString(for: date, relativeTo: Date())
    }
}

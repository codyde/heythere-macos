import SwiftUI

struct MainView: View {
    @State private var conversationVM = ConversationListViewModel()
    @State private var selectedSession: Session?
    let onSignOut: () -> Void

    var body: some View {
        NavigationSplitView {
            ConversationListView(
                viewModel: conversationVM,
                selectedSession: $selectedSession,
                onSignOut: onSignOut
            )
            .navigationSplitViewColumnWidth(min: 220, ideal: 260, max: 360)
        } detail: {
            if let session = selectedSession {
                ChatView(sessionId: session.id)
                    .id(session.id) // Force recreation when switching sessions
            } else {
                emptyState
            }
        }
        .navigationSplitViewStyle(.balanced)
        .onReceive(NotificationCenter.default.publisher(for: .quickChatSessionCreated)) { notification in
            if let session = notification.userInfo?["session"] as? Session {
                // Insert at top of sidebar if not already present
                if !conversationVM.sessions.contains(where: { $0.id == session.id }) {
                    conversationVM.sessions.insert(session, at: 0)
                }
                selectedSession = session
            }
        }
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Button {
                    conversationVM.createSession { session in
                        selectedSession = session
                    }
                } label: {
                    Image(systemName: "square.and.pencil")
                }
                .help("New chat")
                .keyboardShortcut("n", modifiers: .command)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 48))
                .foregroundStyle(
                    LinearGradient(
                        colors: [
                            Color(red: 0.45, green: 0.30, blue: 0.85).opacity(0.6),
                            Color(red: 0.30, green: 0.50, blue: 0.95).opacity(0.6),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Text("Select a conversation or start a new one")
                .font(.title3)
                .foregroundStyle(.secondary)

            Button("New Chat") {
                conversationVM.createSession { session in
                    selectedSession = session
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(Color(red: 0.45, green: 0.30, blue: 0.85))
            .controlSize(.large)

            Text("Cmd+N")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

import Foundation

@Observable
final class ConversationListViewModel {
    var sessions: [Session] = []
    var isLoading = false
    var errorMessage: String?

    func loadSessions() {
        isLoading = true
        errorMessage = nil

        Task {
            do {
                let result = try await APIClient.shared.getSessions()
                await MainActor.run {
                    self.sessions = result
                    self.isLoading = false
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = error.localizedDescription
                    self.isLoading = false
                }
            }
        }
    }

    func createSession(onCreated: ((Session) -> Void)? = nil) {
        Task {
            do {
                // Create session on server first
                let session = try await APIClient.shared.createSession(title: "New Chat")
                await MainActor.run {
                    // Only add to local state after server confirms
                    self.sessions.insert(session, at: 0)
                    onCreated?(session)
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = error.localizedDescription
                }
            }
        }
    }

    /// Refresh a specific session from server (useful after navigation to ensure fresh data)
    func refreshSession(_ sessionId: String) {
        Task {
            do {
                let updated = try await APIClient.shared.getSession(id: sessionId)
                await MainActor.run {
                    if let idx = self.sessions.firstIndex(where: { $0.id == sessionId }) {
                        self.sessions[idx] = updated
                    } else {
                        // Session not in list, add it
                        self.sessions.insert(updated, at: 0)
                    }
                }
            } catch {
                // Silently fail - session will be refreshed on next loadSessions
            }
        }
    }

    func deleteSession(_ session: Session) {
        Task {
            do {
                try await APIClient.shared.deleteSession(id: session.id)
                await MainActor.run {
                    self.sessions.removeAll { $0.id == session.id }
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = error.localizedDescription
                }
            }
        }
    }

    func renameSession(_ session: Session, to newTitle: String) {
        let trimmedTitle = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { return }

        Task {
            do {
                // Update on server first
                let updated = try await APIClient.shared.updateSessionTitle(
                    id: session.id, title: trimmedTitle)
                // Only update local state after server confirms
                await MainActor.run {
                    if let idx = self.sessions.firstIndex(where: { $0.id == session.id }) {
                        self.sessions[idx] = updated
                    }
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = error.localizedDescription
                }
            }
        }
    }
}

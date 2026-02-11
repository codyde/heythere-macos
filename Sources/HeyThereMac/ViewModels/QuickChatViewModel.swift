import Foundation

private struct ToolUsePayload: Decodable {
    let name: String
}

@Observable
final class QuickChatViewModel {
    var messages: [DisplayMessage] = []
    var isStreaming = false
    var isCreatingSession = false
    var errorMessage: String?
    var sessionTitle: String?

    private var currentSessionId: String?

    func reset() {
        messages = []
        isStreaming = false
        isCreatingSession = false
        errorMessage = nil
        sessionTitle = nil
        currentSessionId = nil
    }

    func sendMessage(_ content: String) {
        guard !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        guard !isStreaming else { return }

        // Add user message immediately
        let userMsg = DisplayMessage(id: UUID().uuidString, role: "user", content: content)
        messages.append(userMsg)

        isStreaming = true
        errorMessage = nil

        Task { @MainActor in
            do {
                // Create a new session if we don't have one yet
                let sessionId: String
                if let existing = currentSessionId {
                    sessionId = existing
                } else {
                    isCreatingSession = true
                    let session = try await APIClient.shared.createSession(title: "New Chat")
                    currentSessionId = session.id
                    sessionId = session.id
                    isCreatingSession = false

                    // Post notification so main window can pick up the new session
                    NotificationCenter.default.post(
                        name: .quickChatSessionCreated,
                        object: nil,
                        userInfo: ["session": session]
                    )
                }

                // Add placeholder assistant message
                var currentAssistantId = UUID().uuidString
                let assistantMsg = DisplayMessage(
                    id: currentAssistantId, role: "assistant", content: "", isThinking: true)
                messages.append(assistantMsg)

                // Stream the response
                let stream = await APIClient.shared.sendMessage(
                    sessionId: sessionId, content: content)

                for try await event in stream {
                    if event.type == "text_delta" {
                        if let idx = messages.lastIndex(where: { $0.id == currentAssistantId }) {
                            messages[idx].isThinking = false
                            messages[idx].activeToolCalls = []
                            messages[idx].content += event.content
                        }
                    } else if event.type == "new_turn" {
                        let newId = UUID().uuidString
                        if let idx = messages.lastIndex(where: { $0.id == currentAssistantId }) {
                            messages[idx].isThinking = false
                            messages[idx].activeToolCalls = []
                        }
                        let newMsg = DisplayMessage(
                            id: newId, role: "assistant", content: "", isThinking: false)
                        messages.append(newMsg)
                        currentAssistantId = newId
                    } else if event.type == "tool_use" {
                        if let idx = messages.lastIndex(where: { $0.id == currentAssistantId }),
                            let data = event.content.data(using: .utf8),
                            let toolInfo = try? JSONDecoder().decode(
                                ToolUsePayload.self, from: data)
                        {
                            messages[idx].activeToolCalls.append(
                                ToolCallInfo(name: toolInfo.name))
                        }
                    } else if event.type == "tool_result" {
                        if let idx = messages.lastIndex(where: { $0.id == currentAssistantId }),
                            let data = event.content.data(using: .utf8),
                            let resultInfo = try? JSONDecoder().decode(
                                ToolUsePayload.self, from: data)
                        {
                            messages[idx].activeToolCalls.removeAll {
                                $0.name == resultInfo.name
                            }
                            messages[idx].isThinking = true
                        }
                    } else if event.type == "error" {
                        errorMessage = event.content
                    }
                }

                // Finalize
                if let idx = messages.lastIndex(where: { $0.id == currentAssistantId }) {
                    messages[idx].isThinking = false
                    messages[idx].activeToolCalls = []
                }
                isStreaming = false

                // Summarize title in background
                if messages.filter({ $0.role == "user" }).count == 1 {
                    Task.detached { [weak self] in
                        guard let self, let sid = self.currentSessionId else { return }
                        if let title = try? await APIClient.shared.summarizeTitle(
                            sessionId: sid, text: content)
                        {
                            await MainActor.run {
                                self.sessionTitle = title
                            }
                        }
                    }
                }

            } catch {
                errorMessage = error.localizedDescription
                isStreaming = false
                isCreatingSession = false
            }
        }
    }
}

extension Notification.Name {
    static let quickChatSessionCreated = Notification.Name("quickChatSessionCreated")
}

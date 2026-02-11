import Foundation

private struct ToolUsePayload: Decodable {
    let name: String
}

@Observable
final class ChatViewModel {
    var messages: [DisplayMessage] = []
    var isLoading = false
    var isStreaming = false
    var errorMessage: String?
    var currentTitle: String?

    let sessionId: String
    private var messageCount = 0

    init(sessionId: String) {
        self.sessionId = sessionId
    }

    func loadMessages() {
        isLoading = true
        errorMessage = nil

        Task {
            do {
                async let messagesTask = APIClient.shared.getMessages(sessionId: sessionId)
                async let sessionTask = APIClient.shared.getSession(id: sessionId)

                let result = try await messagesTask
                let session = try? await sessionTask

                await MainActor.run {
                    self.messages = result.map { DisplayMessage.fromMessage($0) }
                    self.messageCount = result.filter { $0.role == "user" }.count
                    self.isLoading = false

                    // Always use server title if available
                    if let serverTitle = session?.title,
                        !serverTitle.isEmpty
                    {
                        self.currentTitle = serverTitle
                    }

                    // If the last message is from the user, the server is still generating.
                    // Show a thinking placeholder and poll for completion.
                    if let lastMsg = self.messages.last,
                       lastMsg.role == "user" {
                        let placeholderId = UUID().uuidString
                        self.messages.append(
                            DisplayMessage(id: placeholderId, role: "assistant", content: "", isThinking: true)
                        )
                        self.isStreaming = true
                        self.pollForCompletion(placeholderId: placeholderId)
                    }
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = error.localizedDescription
                    self.isLoading = false
                }
            }
        }
    }

    /// Poll the server until the assistant response is saved, then replace the placeholder
    private func pollForCompletion(placeholderId: String) {
        Task {
            var attempts = 0
            let maxAttempts = 120 // ~2 minutes at 1s intervals

            while attempts < maxAttempts {
                try? await Task.sleep(for: .seconds(1))
                attempts += 1

                // First check status endpoint for lightweight polling
                guard let status = try? await APIClient.shared.getSessionStatus(sessionId: sessionId) else {
                    continue
                }

                // If no longer has pending response, fetch full messages
                if !status.hasPendingResponse {
                    guard let result = try? await APIClient.shared.getMessages(sessionId: sessionId) else {
                        continue
                    }

                    await MainActor.run {
                        self.messages = result.map { DisplayMessage.fromMessage($0) }
                        self.messageCount = result.filter { $0.role == "user" }.count
                        self.isStreaming = false
                    }
                    return
                }
            }

            // Timed out — remove the placeholder
            await MainActor.run {
                self.messages.removeAll { $0.id == placeholderId }
                self.isStreaming = false
            }
        }
    }

    /// Reload messages when returning from background (in case stream was interrupted)
    func reloadIfNeeded() {
        guard !isStreaming else { return }
        loadMessages()
    }

    func sendMessage(_ content: String) {
        guard !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }

        // Add user message immediately
        let userMsg = DisplayMessage(id: UUID().uuidString, role: "user", content: content)
        messages.append(userMsg)

        // Add placeholder assistant message with thinking state
        var currentAssistantId = UUID().uuidString
        let assistantMsg = DisplayMessage(
            id: currentAssistantId, role: "assistant", content: "", isThinking: true)
        messages.append(assistantMsg)

        isStreaming = true
        errorMessage = nil

        let isFirstMessage = messageCount == 0

        // Run title summarizer in parallel on first message
        if isFirstMessage {
            Task.detached { [weak self] in
                guard let self else { return }
                await self.animateTitleSummary(text: content)
            }
        }

        Task.detached { [weak self] in
            guard let self else { return }
            do {
                let stream = await APIClient.shared.sendMessage(
                    sessionId: self.sessionId, content: content)
                for try await event in stream {
                    if event.type == "text_delta" {
                        await MainActor.run {
                            if let idx = self.messages.lastIndex(where: {
                                $0.id == currentAssistantId
                            }) {
                                self.messages[idx].isThinking = false
                                self.messages[idx].activeToolCalls = []
                                self.messages[idx].content += event.content
                            }
                        }
                    } else if event.type == "new_turn" {
                        let newId = UUID().uuidString
                        await MainActor.run {
                            if let idx = self.messages.lastIndex(where: {
                                $0.id == currentAssistantId
                            }) {
                                self.messages[idx].isThinking = false
                                self.messages[idx].activeToolCalls = []
                            }
                            let newMsg = DisplayMessage(
                                id: newId, role: "assistant", content: "", isThinking: false)
                            self.messages.append(newMsg)
                        }
                        currentAssistantId = newId
                    } else if event.type == "tool_use" {
                        await MainActor.run {
                            if let idx = self.messages.lastIndex(where: {
                                $0.id == currentAssistantId
                            }) {
                                if let data = event.content.data(using: .utf8),
                                    let toolInfo = try? JSONDecoder().decode(
                                        ToolUsePayload.self, from: data)
                                {
                                    self.messages[idx].activeToolCalls.append(
                                        ToolCallInfo(name: toolInfo.name))
                                }
                            }
                        }
                    } else if event.type == "tool_result" {
                        await MainActor.run {
                            if let idx = self.messages.lastIndex(where: {
                                $0.id == currentAssistantId
                            }) {
                                if let data = event.content.data(using: .utf8),
                                    let resultInfo = try? JSONDecoder().decode(
                                        ToolUsePayload.self, from: data)
                                {
                                    self.messages[idx].activeToolCalls.removeAll {
                                        $0.name == resultInfo.name
                                    }
                                }
                                self.messages[idx].isThinking = true
                            }
                        }
                    } else if event.type == "error" {
                        await MainActor.run {
                            self.errorMessage = event.content
                        }
                    }
                }
                await MainActor.run {
                    if let idx = self.messages.lastIndex(where: { $0.id == currentAssistantId }) {
                        self.messages[idx].isThinking = false
                        self.messages[idx].activeToolCalls = []
                    }
                    self.isStreaming = false
                    self.messageCount += 1
                }

                if self.messageCount > 0 && self.messageCount % 5 == 0 {
                    Task.detached { [weak self] in
                        await self?.animateTitleSummary()
                    }
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = error.localizedDescription
                    self.isStreaming = false
                }
            }
        }
    }

    private func animateTitleSummary(text: String? = nil) async {
        // First, get the title from the server (this also saves it server-side)
        guard let title = try? await APIClient.shared.summarizeTitle(
            sessionId: sessionId, text: text),
            !title.isEmpty
        else { return }

        // Animate the title typing effect (visual feedback only)
        let msgId = UUID().uuidString
        await MainActor.run {
            self.messages.append(DisplayMessage(id: msgId, role: "system", content: ""))
        }

        for char in title {
            try? await Task.sleep(for: .milliseconds(30))
            await MainActor.run {
                if let idx = self.messages.lastIndex(where: { $0.id == msgId }) {
                    self.messages[idx].content.append(char)
                }
            }
        }

        // IMPORTANT: Only update local state after server has confirmed save
        // This ensures the title persists when navigating away and back
        await MainActor.run {
            self.currentTitle = title
        }

        // Remove the animated title message after a delay
        try? await Task.sleep(for: .seconds(2))
        await MainActor.run {
            self.messages.removeAll { $0.id == msgId }
        }
    }
}

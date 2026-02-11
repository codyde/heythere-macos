import SwiftUI

struct ChatView: View {
    @State var viewModel: ChatViewModel
    @State private var inputText = ""
    @State private var isEditing = false
    @FocusState private var isInputFocused: Bool

    init(sessionId: String) {
        _viewModel = State(initialValue: ChatViewModel(sessionId: sessionId))
    }

    var body: some View {
        VStack(spacing: 0) {
            // Messages
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(viewModel.messages) { message in
                            MessageBubble(message: message)
                                .id(message.id)
                        }

                        // Invisible anchor at bottom
                        Color.clear
                            .frame(height: 1)
                            .id("bottom")
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                }
                .onChange(of: viewModel.messages.count) { _, _ in
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo("bottom", anchor: .bottom)
                    }
                }
                .onChange(of: viewModel.messages.last?.content) { _, _ in
                    withAnimation(.easeOut(duration: 0.1)) {
                        proxy.scrollTo("bottom", anchor: .bottom)
                    }
                }
            }

            Divider()

            // Input bar
            inputBar
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .navigationTitle(viewModel.currentTitle ?? "New Chat")
        .navigationSubtitle(viewModel.isStreaming ? "Responding..." : "")
        .onAppear {
            viewModel.reloadIfNeeded()
        }
        .toolbar {
            ToolbarItem(placement: .automatic) {
                if viewModel.isStreaming {
                    ProgressView()
                        .controlSize(.small)
                        .progressViewStyle(.circular)
                }
            }
        }
    }

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 12) {
            TextField("Message...", text: $inputText, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.body)
                .lineLimit(1...8)
                .focused($isInputFocused)
                .onSubmit {
                    // Shift+Enter inserts newline (handled by axis: .vertical)
                    // Plain Enter sends
                    if !NSEvent.modifierFlags.contains(.shift) {
                        send()
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(nsColor: .controlBackgroundColor).opacity(0.5))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )

            Button(action: send) {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(
                        canSend
                            ? LinearGradient(
                                colors: [
                                    Color(red: 0.45, green: 0.30, blue: 0.85),
                                    Color(red: 0.30, green: 0.50, blue: 0.95),
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            : LinearGradient(
                                colors: [Color.gray.opacity(0.4)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                    )
            }
            .buttonStyle(.plain)
            .disabled(!canSend)
            .keyboardShortcut(.return, modifiers: [])
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var canSend: Bool {
        !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !viewModel.isStreaming
    }

    private func send() {
        let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !viewModel.isStreaming else { return }
        inputText = ""
        viewModel.sendMessage(text)
    }
}

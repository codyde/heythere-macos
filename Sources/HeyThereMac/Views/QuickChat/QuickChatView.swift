import MarkdownUI
import SwiftUI

struct QuickChatView: View {
    @Bindable var viewModel: QuickChatViewModel
    let onDismiss: () -> Void

    @State private var inputText = ""
    @FocusState private var isInputFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            // Title bar area
            titleBar

            Divider()
                .overlay(Color.white.opacity(0.06))

            // Error banner (if any)
            errorBanner

            // Messages area
            messagesArea

            Divider()
                .overlay(Color.white.opacity(0.06))

            // Input bar
            inputBar
        }
        .frame(width: 480, height: 520)
        .background(panelBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(
                    LinearGradient(
                        colors: [
                            Color(red: 0.45, green: 0.30, blue: 0.85).opacity(0.4),
                            Color(red: 0.30, green: 0.50, blue: 0.95).opacity(0.2),
                            Color.white.opacity(0.08),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.black.opacity(0.5), radius: 30, y: 10)
        .onAppear {
            isInputFocused = true
        }
        .onExitCommand {
            onDismiss()
        }
    }

    // MARK: - Title Bar

    private var titleBar: some View {
        HStack {
            HStack(spacing: 6) {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color(red: 0.45, green: 0.30, blue: 0.85),
                                Color(red: 0.30, green: 0.50, blue: 0.95),
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                Text(viewModel.sessionTitle ?? "Quick Chat")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }

            Spacer()

            if viewModel.isCreatingSession {
                ProgressView()
                    .controlSize(.mini)
                    .progressViewStyle(.circular)
            }

            Button(action: onDismiss) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Close (Esc)")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color(white: 0.11))
    }

    // MARK: - Messages

    private var messagesArea: some View {
        ScrollViewReader { proxy in
            ScrollView {
                if viewModel.messages.isEmpty {
                    emptyState
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(viewModel.messages) { message in
                            quickChatBubble(message)
                                .id(message.id)
                        }

                        Color.clear
                            .frame(height: 1)
                            .id("bottom")
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                }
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
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Spacer()

            Image(systemName: "sparkles")
                .font(.system(size: 28))
                .foregroundStyle(
                    LinearGradient(
                        colors: [
                            Color(red: 0.45, green: 0.30, blue: 0.85).opacity(0.5),
                            Color(red: 0.30, green: 0.50, blue: 0.95).opacity(0.5),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Text("Ask anything...")
                .font(.system(size: 14))
                .foregroundStyle(.secondary)

            Text("Ctrl+Space to toggle")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 40)
    }

    @ViewBuilder
    private func quickChatBubble(_ message: DisplayMessage) -> some View {
        let isUser = message.role == "user"

        HStack(alignment: .top) {
            if isUser { Spacer(minLength: 60) }

            VStack(alignment: .leading, spacing: 4) {
                if message.isThinking && message.content.isEmpty {
                    TypingIndicator()
                } else if !message.content.isEmpty {
                    if isUser {
                        Text(message.content)
                            .font(.system(size: 13))
                            .textSelection(.enabled)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.45, green: 0.30, blue: 0.85),
                                        Color(red: 0.30, green: 0.50, blue: 0.95),
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    } else {
                        Markdown(message.content)
                            .textSelection(.enabled)
                            .markdownTheme(compactTheme)
                            .markdownBlockStyle(\.codeBlock) { configuration in
                                compactCodeBlock(configuration)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color(nsColor: .controlBackgroundColor).opacity(0.4))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }

                if !message.activeToolCalls.isEmpty {
                    ForEach(message.activeToolCalls) { tool in
                        ToolCallIndicator(toolName: tool.name)
                    }
                }

                if message.isThinking && !message.content.isEmpty {
                    TypingIndicator()
                }
            }

            if !isUser { Spacer(minLength: 60) }
        }
    }

    @ViewBuilder
    private func compactCodeBlock(_ configuration: CodeBlockConfiguration) -> some View {
        VStack(spacing: 0) {
            if let lang = configuration.language {
                HStack {
                    Text(lang)
                        .font(.system(.caption2, design: .monospaced))
                        .fontWeight(.semibold)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(
                            configuration.content, forType: .string)
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color(white: 0.10))
            }

            ScrollView(.horizontal, showsIndicators: false) {
                configuration.label
                    .relativeLineSpacing(.em(0.2))
                    .markdownTextStyle {
                        FontFamilyVariant(.monospaced)
                        FontSize(.em(0.8))
                    }
                    .padding(10)
            }
        }
        .background(Color(white: 0.08))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    private var compactTheme: MarkdownUI.Theme {
        .gitHub.text {
            ForegroundColor(.primary)
            FontSize(13)
        }
    }

    // MARK: - Input Bar

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("Ask anything...", text: $inputText, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .lineLimit(1...5)
                .focused($isInputFocused)
                .onSubmit {
                    if !NSEvent.modifierFlags.contains(.shift) {
                        send()
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color(nsColor: .controlBackgroundColor).opacity(0.4))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.white.opacity(0.06), lineWidth: 1)
                )

            Button(action: send) {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 24))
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
                                colors: [Color.gray.opacity(0.3)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                    )
            }
            .buttonStyle(.plain)
            .disabled(!canSend)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color(white: 0.11))
    }

    // MARK: - Helpers

    private var canSend: Bool {
        !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !viewModel.isStreaming
    }

    private func send() {
        let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !viewModel.isStreaming else { return }
        inputText = ""
        viewModel.sendMessage(text)
    }

    private var panelBackground: some ShapeStyle {
        Color(white: 0.13)
    }

    // MARK: - Error Banner

    @ViewBuilder
    private var errorBanner: some View {
        if let error = viewModel.errorMessage {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.yellow)

                Text(error)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                Spacer()

                Button {
                    viewModel.errorMessage = nil
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Color.yellow.opacity(0.08))
        }
    }
}

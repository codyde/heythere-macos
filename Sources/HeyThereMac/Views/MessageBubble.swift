import AppKit
import MarkdownUI
import SwiftUI

struct MessageBubble: View {
    let message: DisplayMessage
    @Environment(\.colorScheme) private var colorScheme

    private var isUser: Bool { message.role == "user" }
    private var isSystem: Bool { message.role == "system" }

    var body: some View {
        if isSystem {
            systemBubble
        } else {
            messageBubble
        }
    }

    private var systemBubble: some View {
        HStack {
            Spacer()
            HStack(spacing: 6) {
                Image(systemName: "pencil.line")
                    .font(.caption2)
                Text(message.content)
                    .font(.caption)
                    .italic()
            }
            .foregroundStyle(.secondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(.ultraThinMaterial)
            .clipShape(Capsule())
            Spacer()
        }
    }

    private var messageBubble: some View {
        HStack(alignment: .top) {
            if isUser { Spacer(minLength: 100) }

            VStack(alignment: .leading, spacing: 6) {
                if message.isThinking && message.content.isEmpty {
                    TypingIndicator()
                } else if !message.content.isEmpty {
                    if isUser {
                        Text(message.content)
                            .textSelection(.enabled)
                            .padding(12)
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
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    } else {
                        Markdown(message.content)
                            .textSelection(.enabled)
                            .markdownTheme(chatTheme)
                            .markdownCodeSyntaxHighlighter(
                                .codeHighlighter(isDark: colorScheme == .dark)
                            )
                            .markdownBlockStyle(\.codeBlock) { configuration in
                                codeBlockView(configuration)
                            }
                            .padding(14)
                            .background(Color(nsColor: .controlBackgroundColor).opacity(0.5))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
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

            if !isUser { Spacer(minLength: 100) }
        }
    }

    @ViewBuilder
    private func codeBlockView(_ configuration: CodeBlockConfiguration) -> some View {
        VStack(spacing: 0) {
            if let lang = configuration.language {
                HStack {
                    Text(lang)
                        .font(.system(.caption, design: .monospaced))
                        .fontWeight(.semibold)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(
                            configuration.content, forType: .string)
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Copy code")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color(white: 0.12))

                Divider()
            }

            ScrollView(.horizontal, showsIndicators: false) {
                configuration.label
                    .relativeLineSpacing(.em(0.25))
                    .markdownTextStyle {
                        FontFamilyVariant(.monospaced)
                        FontSize(.em(0.85))
                    }
                    .padding(12)
            }
        }
        .background(Color(white: 0.10))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var chatTheme: MarkdownUI.Theme {
        .gitHub.text {
            ForegroundColor(.primary)
            FontSize(15)
        }
    }
}

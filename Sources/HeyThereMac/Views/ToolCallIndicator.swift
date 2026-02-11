import SwiftUI

struct ToolCallIndicator: View {
    let toolName: String
    @State private var rotation: Double = 0

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: iconForTool(toolName))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.9))

            Text(formatToolName(toolName))
                .font(.caption)
                .fontWeight(.medium)
                .foregroundStyle(.white.opacity(0.9))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.black.opacity(0.4))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [
                            .purple, .blue, .cyan, .mint, .cyan, .blue, .purple,
                        ]),
                        center: .center,
                        angle: .degrees(rotation)
                    ),
                    lineWidth: 2
                )
        )
        .onAppear {
            withAnimation(.linear(duration: 2).repeatForever(autoreverses: false)) {
                rotation = 360
            }
        }
    }

    private func formatToolName(_ name: String) -> String {
        switch name.lowercased() {
        case "websearch": return "Searching the web..."
        case "webfetch": return "Fetching content..."
        default: return "Using \(name.replacingOccurrences(of: "_", with: " "))..."
        }
    }

    private func iconForTool(_ name: String) -> String {
        switch name.lowercased() {
        case "websearch": return "magnifyingglass"
        case "webfetch": return "globe"
        default: return "gearshape"
        }
    }
}

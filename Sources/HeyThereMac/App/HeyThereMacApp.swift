import SwiftUI

@main
struct HeyThereMacApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @State private var authViewModel = AuthViewModel()

    var body: some Scene {
        WindowGroup {
            Group {
                if authViewModel.isAuthenticated {
                    MainView(onSignOut: {
                        authViewModel.signOut()
                    })
                } else if authViewModel.needsInviteCode {
                    AuthView(viewModel: authViewModel)
                } else {
                    AuthView(viewModel: authViewModel)
                }
            }
            .frame(minWidth: 800, minHeight: 600)
            .preferredColorScheme(.dark)
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 1100, height: 750)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Chat") {
                    NotificationCenter.default.post(
                        name: .newChatRequested, object: nil)
                }
                .keyboardShortcut("n", modifiers: .command)
            }
        }
    }
}

extension Notification.Name {
    static let newChatRequested = Notification.Name("newChatRequested")
}

import SwiftUI
import AuthenticationServices

struct AuthView: View {
    @Bindable var viewModel: AuthViewModel
    @State private var showServerPicker = false
    @State private var iconFloat: Bool = false

    var body: some View {
        ZStack {
            // Deep purple/blue gradient background matching iOS
            LinearGradient(
                stops: [
                    .init(color: Color(red: 0.08, green: 0.05, blue: 0.18), location: 0.0),
                    .init(color: Color(red: 0.18, green: 0.08, blue: 0.35), location: 0.3),
                    .init(color: Color(red: 0.12, green: 0.15, blue: 0.42), location: 0.6),
                    .init(color: Color(red: 0.06, green: 0.08, blue: 0.22), location: 1.0),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            // Subtle purple glow
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(red: 0.45, green: 0.30, blue: 0.85).opacity(0.3),
                            Color.clear,
                        ],
                        center: .center,
                        startRadius: 20,
                        endRadius: 300
                    )
                )
                .frame(width: 600, height: 600)
                .offset(y: -180)
                .blur(radius: 10)

            VStack(spacing: 0) {
                Spacer()
                    .frame(maxHeight: .infinity)

                // App icon with glow ring and float animation
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    Color(red: 0.45, green: 0.30, blue: 0.85).opacity(0.25),
                                    Color.clear,
                                ],
                                center: .center,
                                startRadius: 40,
                                endRadius: 90
                            )
                        )
                        .frame(width: 160, height: 160)

                    Image(systemName: "bubble.left.and.bubble.right.fill")
                        .font(.system(size: 64))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [
                                    Color.white,
                                    Color(red: 0.75, green: 0.65, blue: 1.0),
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                }
                .offset(y: iconFloat ? -6 : 6)
                .animation(
                    .easeInOut(duration: 2.4).repeatForever(autoreverses: true),
                    value: iconFloat
                )
                .onAppear { iconFloat = true }

                Spacer()
                    .frame(height: 32)

                // Title
                Text("HeyThere")
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color.white,
                                Color(red: 0.75, green: 0.65, blue: 1.0),
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )

                Spacer()
                    .frame(height: 10)

                Text("Your personal AI assistant")
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55))
                    .tracking(0.3)

                Spacer()
                    .frame(maxHeight: .infinity)

                if viewModel.needsInviteCode {
                    inviteCodeSection
                } else {
                    signInSection
                }

                Spacer()
                    .frame(height: 56)
            }
            .frame(maxWidth: 400)
        }
        .sheet(isPresented: $showServerPicker) {
            NavigationStack {
                ConnectionProfilesView(
                    onProfileSwitch: {
                        showServerPicker = false
                    },
                    confirmBeforeSwitch: false
                )
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Done") { showServerPicker = false }
                    }
                }
            }
            .frame(width: 420, height: 400)
        }
    }

    private var signInSection: some View {
        VStack(spacing: 20) {
            // Server selector
            Button {
                showServerPicker = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "server.rack")
                        .font(.body.weight(.medium))
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(ProfileStore.active?.name ?? "Select Server")
                            .font(.subheadline.weight(.medium))
                        Text(ProfileStore.active?.url ?? "")
                            .font(.caption2)
                            .opacity(0.6)
                            .lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .opacity(0.5)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(width: 280)
                .background(.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(.white.opacity(0.12), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            // Sign in button
            if viewModel.isLoading {
                ProgressView()
                    .controlSize(.large)
                    .tint(.white)
            } else {
                Button {
                    viewModel.signInWithApple()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "apple.logo")
                            .font(.body.weight(.semibold))
                        Text("Sign in with Apple")
                            .font(.body.weight(.semibold))
                    }
                    .foregroundStyle(.black)
                    .frame(width: 280, height: 50)
                    .background(.white)
                    .clipShape(Capsule())
                    .shadow(color: .white.opacity(0.12), radius: 16, y: 6)
                }
                .buttonStyle(.plain)
            }

            if let error = viewModel.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(Color(red: 1.0, green: 0.5, blue: 0.5))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
            }
        }
    }

    private var inviteCodeSection: some View {
        VStack(spacing: 16) {
            Text("Enter Invite Code")
                .font(.headline)
                .foregroundStyle(.white)

            Text("A 4-digit code is required for new accounts")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                TextField("0000", text: $viewModel.inviteCode)
                    .textFieldStyle(.plain)
                    .font(.system(size: 28, weight: .bold, design: .monospaced))
                    .multilineTextAlignment(.center)
                    .frame(width: 140, height: 50)
                    .background(Color.white.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .foregroundStyle(.white)
                    .onSubmit {
                        viewModel.submitInviteCode()
                    }
            }

            if viewModel.isLoading {
                ProgressView()
                    .progressViewStyle(.circular)
                    .tint(.white)
            } else {
                Button("Verify") {
                    viewModel.submitInviteCode()
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 0.45, green: 0.30, blue: 0.85))
                .controlSize(.large)
            }

            if let error = viewModel.inviteError {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }
}

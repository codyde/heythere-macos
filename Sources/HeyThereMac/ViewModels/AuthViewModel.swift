import AuthenticationServices
import AppKit
import SwiftUI

@Observable
final class AuthViewModel: NSObject, ASAuthorizationControllerDelegate,
    ASAuthorizationControllerPresentationContextProviding
{
    var isAuthenticated = false
    var errorMessage: String?
    var isLoading = false
    var needsInviteCode = false
    var inviteCode = ""
    var inviteError: String?

    override init() {
        super.init()
        isAuthenticated = KeychainHelper.read(.accessToken) != nil
    }

    func signInWithApple() {
        let provider = ASAuthorizationAppleIDProvider()
        let request = provider.createRequest()
        request.requestedScopes = [.email, .fullName]

        let controller = ASAuthorizationController(authorizationRequests: [request])
        controller.delegate = self
        controller.presentationContextProvider = self
        controller.performRequests()
    }

    // MARK: - ASAuthorizationControllerDelegate

    func authorizationController(
        controller: ASAuthorizationController,
        didCompleteWithAuthorization authorization: ASAuthorization
    ) {
        guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else {
            errorMessage = "Failed to get Apple credential"
            return
        }

        guard let identityTokenData = credential.identityToken,
            let identityToken = String(data: identityTokenData, encoding: .utf8)
        else {
            errorMessage = "Failed to get Apple identity token"
            return
        }

        isLoading = true
        errorMessage = nil

        Task {
            do {
                let response = try await APIClient.shared.signInWithApple(
                    identityToken: identityToken)
                let alreadyValidated = KeychainHelper.read(.inviteValidated) != nil
                let isNew = response.isNewUser ?? false
                await MainActor.run {
                    self.isLoading = false
                    if isNew && !alreadyValidated {
                        self.needsInviteCode = true
                    } else {
                        self.isAuthenticated = true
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

    func authorizationController(
        controller: ASAuthorizationController, didCompleteWithError error: Error
    ) {
        let nsError = error as NSError
        if nsError.code != ASAuthorizationError.canceled.rawValue {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - ASAuthorizationControllerPresentationContextProviding (macOS)

    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        NSApplication.shared.keyWindow ?? ASPresentationAnchor()
    }

    func submitInviteCode() {
        let trimmed = inviteCode.trimmingCharacters(in: .whitespaces)
        guard trimmed.count == 4, trimmed.allSatisfy(\.isNumber) else {
            inviteError = "Please enter a 4-digit code"
            inviteCode = ""
            return
        }

        isLoading = true
        inviteError = nil

        Task {
            do {
                let valid = try await APIClient.shared.verifyInviteCode(code: trimmed)
                await MainActor.run {
                    self.isLoading = false
                    if valid {
                        KeychainHelper.save("true", for: .inviteValidated)
                        self.needsInviteCode = false
                        self.isAuthenticated = true
                    } else {
                        self.inviteCode = ""
                        self.inviteError = "Invalid invite code"
                    }
                }
            } catch {
                await MainActor.run {
                    self.isLoading = false
                    self.inviteCode = ""
                    self.inviteError = error.localizedDescription
                }
            }
        }
    }

    func signOut() {
        KeychainHelper.deleteAll()
        isAuthenticated = false
    }

    /// Re-evaluate auth state against the current profile's keychain.
    func switchProfile() {
        isAuthenticated = KeychainHelper.read(.accessToken) != nil
        needsInviteCode = false
        inviteCode = ""
        inviteError = nil
        errorMessage = nil
    }
}

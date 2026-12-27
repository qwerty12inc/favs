import AuthenticationServices
import CryptoKit
import FirebaseAuth
import FirebaseFirestore
import Foundation
import GoogleSignIn
import Observation
import UIKit

/// The optional account: Sign in with Apple or Google through Firebase Auth.
/// Everything in the app works without it; an account only keeps saved places in sync between devices.
@MainActor
@Observable
final class AuthStore {
    private(set) var user: FirebaseAuth.User?
    private(set) var isWorking = false
    var errorMessage: String?

    var uid: String? { user?.uid }
    var displayName: String? { user?.displayName.flatMap { $0.isEmpty ? nil : $0 } }
    var email: String? { user?.email }
    var providerName: String? {
        switch user?.providerData.first?.providerID {
        case "apple.com": "Apple"
        case "google.com": "Google"
        default: nil
        }
    }

    @ObservationIgnored private var listener: AuthStateDidChangeListenerHandle?
    @ObservationIgnored private var currentNonce: String?
    @ObservationIgnored private let apple = AppleAuthorization()

    init() {
        user = Auth.auth().currentUser
        listener = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            MainActor.assumeIsolated { self?.user = user }
        }
    }

    // MARK: Sign in with Apple (SignInWithAppleButton)

    func prepare(_ request: ASAuthorizationAppleIDRequest) {
        let nonce = Self.randomNonce()
        currentNonce = nonce
        request.requestedScopes = [.fullName, .email]
        request.nonce = Self.sha256(nonce)
    }

    func complete(_ result: Result<ASAuthorization, Error>) {
        switch result {
        case .failure(let error):
            if (error as? ASAuthorizationError)?.code != .canceled { errorMessage = error.localizedDescription }
        case .success(let authorization):
            guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                  let nonce = currentNonce,
                  let token = credential.identityToken.flatMap({ String(data: $0, encoding: .utf8) })
            else { errorMessage = String(localized: "Apple did not return a sign-in token."); return }
            let firebaseCredential = OAuthProvider.appleCredential(withIDToken: token, rawNonce: nonce,
                                                                   fullName: credential.fullName)
            run {
                let result = try await Auth.auth().signIn(with: firebaseCredential)
                // Apple shares the name only on the very first sign-in, so keep it on the Firebase profile.
                let name = credential.fullName.map { PersonNameComponentsFormatter().string(from: $0) } ?? ""
                if result.user.displayName?.isEmpty ?? true, !name.isEmpty {
                    let change = result.user.createProfileChangeRequest()
                    change.displayName = name
                    try? await change.commitChanges()
                    self.user = Auth.auth().currentUser
                }
            }
        }
    }

    // MARK: Google

    func signInWithGoogle() {
        run {
            let credential = try await self.googleCredential()
            try await Auth.auth().signIn(with: credential)
        }
    }

    // MARK: Sign out and delete

    func signOut() {
        do {
            try Auth.auth().signOut()
            GIDSignIn.sharedInstance.signOut()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Deletes the account and its data (App Store guideline 5.1.1(v)).
    /// Firebase asks for a fresh sign-in before deleting, so the user confirms with Apple or Google once more.
    func deleteAccount(beforeDelete: @escaping @MainActor (String) async throws -> Void) {
        guard let user else { return }
        run {
            switch user.providerData.first?.providerID {
            case "apple.com":
                let nonce = Self.randomNonce()
                let credential = try await self.apple.authorize(nonce: Self.sha256(nonce))
                guard let token = credential.identityToken.flatMap({ String(data: $0, encoding: .utf8) }) else {
                    throw AuthError.message(String(localized: "Apple did not return a sign-in token."))
                }
                try await user.reauthenticate(with: OAuthProvider.appleCredential(withIDToken: token, rawNonce: nonce,
                                                                                  fullName: nil))
                try await beforeDelete(user.uid)
                // Apple requires revoking the Sign in with Apple token when the account is deleted.
                if let code = credential.authorizationCode.flatMap({ String(data: $0, encoding: .utf8) }) {
                    try? await Auth.auth().revokeToken(withAuthorizationCode: code)
                }
            case "google.com":
                try await user.reauthenticate(with: try await self.googleCredential())
                try await beforeDelete(user.uid)
                try? await GIDSignIn.sharedInstance.disconnect()
            default:
                try await beforeDelete(user.uid)
            }
            try await user.delete()
        }
    }

    // MARK: Helpers

    private func googleCredential() async throws -> AuthCredential {
        guard let presenter = UIApplication.shared.topViewController else {
            throw AuthError.message(String(localized: "Could not show Google sign-in."))
        }
        let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: presenter)
        guard let idToken = result.user.idToken?.tokenString else {
            throw AuthError.message(String(localized: "Google did not return a sign-in token."))
        }
        return GoogleAuthProvider.credential(withIDToken: idToken, accessToken: result.user.accessToken.tokenString)
    }

    private func run(_ work: @escaping @MainActor () async throws -> Void) {
        isWorking = true
        errorMessage = nil
        Task {
            defer { isWorking = false }
            do {
                try await work()
            } catch {
                if !Self.isCancellation(error) { errorMessage = error.localizedDescription }
            }
        }
    }

    private static func isCancellation(_ error: Error) -> Bool {
        if (error as? ASAuthorizationError)?.code == .canceled { return true }
        let ns = error as NSError
        return ns.domain == kGIDSignInErrorDomain && ns.code == GIDSignInError.canceled.rawValue
    }

    private static func randomNonce(length: Int = 32) -> String {
        let charset = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        var generator = SystemRandomNumberGenerator()
        return String((0..<length).map { _ in charset.randomElement(using: &generator)! })
    }

    private static func sha256(_ input: String) -> String {
        SHA256.hash(data: Data(input.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

enum AuthError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self { case .message(let text): text }
    }
}

/// Runs a Sign in with Apple request from code (used to confirm account deletion).
@MainActor
private final class AppleAuthorization: NSObject, ASAuthorizationControllerDelegate,
    ASAuthorizationControllerPresentationContextProviding {
    private var continuation: CheckedContinuation<ASAuthorizationAppleIDCredential, Error>?

    func authorize(nonce: String) async throws -> ASAuthorizationAppleIDCredential {
        let request = ASAuthorizationAppleIDProvider().createRequest()
        request.nonce = nonce
        let controller = ASAuthorizationController(authorizationRequests: [request])
        controller.delegate = self
        controller.presentationContextProvider = self
        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            controller.performRequests()
        }
    }

    nonisolated func authorizationController(controller: ASAuthorizationController,
                                             didCompleteWithAuthorization authorization: ASAuthorization) {
        MainActor.assumeIsolated {
            if let credential = authorization.credential as? ASAuthorizationAppleIDCredential {
                continuation?.resume(returning: credential)
            } else {
                continuation?.resume(throwing: AuthError.message(String(localized: "Unexpected Apple credential.")))
            }
            continuation = nil
        }
    }

    nonisolated func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        MainActor.assumeIsolated {
            continuation?.resume(throwing: error)
            continuation = nil
        }
    }

    nonisolated func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        MainActor.assumeIsolated { UIApplication.shared.keyWindow ?? ASPresentationAnchor() }
    }
}

extension UIApplication {
    var keyWindow: UIWindow? {
        connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first(where: \.isKeyWindow)
    }

    var topViewController: UIViewController? {
        var top = keyWindow?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}

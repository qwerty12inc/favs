import AuthenticationServices
import GoogleSignInSwift
import SwiftUI

struct ProfileView: View {
    @Environment(AuthStore.self) private var auth
    @Environment(FavoritesStore.self) private var favorites
    @Environment(\.colorScheme) private var colorScheme
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            List {
                if auth.user == nil { signedOut } else { signedIn }
                AboutSections()
            }
            .navigationTitle("Profile")
            .disabled(auth.isWorking)
            .overlay { if auth.isWorking { ProgressView() } }
            .alert("Something went wrong", isPresented: .init(get: { auth.errorMessage != nil },
                                                            set: { if !$0 { auth.errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(auth.errorMessage ?? "")
            }
            .confirmationDialog("Delete your account?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete account", role: .destructive) {
                    auth.deleteAccount { uid in try await favorites.deleteRemote(uid: uid) }
                }
            } message: {
                Text("Your account and saved places will be deleted for good. You'll be asked to confirm with \(auth.providerName ?? "your sign-in") once more.")
            }
        }
    }

    private var signedOut: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Text("Sign in to keep your places").font(.headline)
                Text("Your saved places stay with your account and appear on all your devices. Favs works without an account too.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            .padding(.vertical, 4)

            SignInWithAppleButton(.signIn, onRequest: auth.prepare, onCompletion: auth.complete)
                .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
                .frame(height: 48)
                .listRowSeparator(.hidden)

            GoogleSignInButton(scheme: colorScheme == .dark ? .dark : .light, style: .wide, state: .normal) {
                auth.signInWithGoogle()
            }
            .frame(height: 48)
        }
    }

    private var signedIn: some View {
        Group {
            Section {
                HStack(spacing: 12) {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.system(size: 44)).foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(auth.displayName ?? auth.email ?? "Signed in").font(.headline)
                        if auth.displayName != nil, let email = auth.email {
                            Text(email).font(.subheadline).foregroundStyle(.secondary)
                        }
                        if let provider = auth.providerName {
                            Text("Signed in with \(provider)").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.vertical, 4)
                LabeledContent("Saved places", value: "\(favorites.ids.count)")
            }
            Section {
                Button("Sign out") { auth.signOut() }
                Button("Delete account", role: .destructive) { confirmDelete = true }
            } footer: {
                Text("Saved places sync across your devices while you're signed in.")
            }
        }
    }
}

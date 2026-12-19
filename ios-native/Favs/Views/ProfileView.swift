import AuthenticationServices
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
                Section {
                    NavigationLink("Travel preferences") { PreferencesForm() }
                } footer: {
                    Text("Used to pick places in Ask and to plan the times of your trips.")
                }
                AboutSections()
            }
            .favsCanvasBackground()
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
                .id(colorScheme) // the style is fixed at creation; rebuild it when the theme changes
                .frame(height: 48)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .listRowSeparator(.hidden)

            // Styled to match the Apple button: same colors, height, corners and type.
            Button { auth.signInWithGoogle() } label: {
                HStack(spacing: 6) {
                    GoogleLogo().frame(width: 17, height: 17)
                    Text("Sign in with Google").font(.system(size: 19, weight: .medium))
                }
                .frame(maxWidth: .infinity, minHeight: 48)
                .foregroundStyle(colorScheme == .dark ? Color.black : Color.white)
                .background(colorScheme == .dark ? Color.white : Color.black)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Sign in with Google")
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

/// The multicolor Google "G", drawn so the button needs no image asset.
struct GoogleLogo: View {
    var body: some View {
        GeometryReader { geo in
            let w = min(geo.size.width, geo.size.height)
            let line = w * 0.2
            let blue = Color(red: 0.26, green: 0.52, blue: 0.96)
            ZStack {
                // Trim runs clockwise from 3 o'clock; the gap is the top right of the G.
                arc(0.0, 0.13, blue, line)
                arc(0.13, 0.38, Color(red: 0.20, green: 0.66, blue: 0.33), line)
                arc(0.38, 0.56, Color(red: 0.98, green: 0.74, blue: 0.02), line)
                arc(0.56, 0.875, Color(red: 0.92, green: 0.26, blue: 0.21), line)
                Rectangle().fill(blue)
                    .frame(width: w * 0.5, height: line)
                    .offset(x: w * 0.25)
            }
            .frame(width: w, height: w)
        }
    }

    private func arc(_ from: CGFloat, _ to: CGFloat, _ color: Color, _ line: CGFloat) -> some View {
        Circle().trim(from: from, to: to)
            .stroke(color, style: StrokeStyle(lineWidth: line, lineCap: .butt))
            .padding(line / 2)
    }
}

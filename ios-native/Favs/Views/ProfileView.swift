import AuthenticationServices
import SwiftUI

/// Profile per Figma "07 Профиль": sign-in card on lime, interests, settings, about line.
struct ProfileView: View {
    @Environment(AuthStore.self) private var auth
    @Environment(FavoritesStore.self) private var favorites
    @Environment(PreferencesStore.self) private var preferences
    @Environment(PhotoVisitsStore.self) private var photoVisits
    @Environment(CommunityStore.self) private var community
    @Environment(CatalogStore.self) private var catalog
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("explore.cityID") private var cityID = ""
    @AppStorage("explore.jumpCityID") private var jumpCityID = ""
    @AppStorage("root.tab") private var tab = "guides"
    @State private var loginWidth: CGFloat = 330
    @State private var confirmDelete = false
    @State private var width = FavsWidth.initial

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    Text("Profile").font(.largeTitle.bold()).foregroundStyle(Color.favsTextPrimary)
                    if width >= FavsWidth.twoColumns {
                        // iPad (design iPad 08): the account on the left, everything else on the right.
                        HStack(alignment: .top, spacing: Spacing.xxl) {
                            account.frame(maxWidth: 480)
                            VStack(alignment: .leading, spacing: Spacing.xl) {
                                interests
                                settings
                                about
                            }
                            .frame(maxWidth: 640)
                        }
                    } else {
                        account
                        interests
                        settings
                        about
                    }
                }
                // The two columns stop growing at some point; the page still fills the window.
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Spacing.md)
                .padding(.top, Spacing.xs)
                .padding(.bottom, 120)
            }
            .readsWidth($width)
            .scrollContentClearsWindowControls()
            .background(Color.favsCanvas)
            .favsRootBar(isWide: width >= FavsWidth.twoColumns)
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
                    auth.deleteAccount { uid in
                        try await community.deleteAll(uid: uid)
                        try await favorites.deleteRemote(uid: uid)
                    }
                }
            } message: {
                Text("Your account, saved places and published photos will be deleted for good. You'll be asked to confirm with \(auth.providerName ?? "your sign-in") once more.")
            }
        }
    }

    @ViewBuilder private var account: some View {
        if auth.user == nil { loginCard } else { accountCard }
    }

    /// The title ends before the picture at the right.
    private var loginTitleWidth: CGFloat { min(max(loginWidth - 126, 150), 232) }

    /// Lime card with the map walker: optional sign-in with Apple or Google.
    private var loginCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 14) {
                Text("SAVE PLACES EVERYWHERE")
                    .font(.favsDisplay(FavsTitle.size(for: String(localized: "SAVE PLACES EVERYWHERE"), in: loginTitleWidth, maxSize: 28)))
                    .frame(maxWidth: loginTitleWidth, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Sign in to have your saved places and trips on all your devices. Everything works without signing in too.")
                    .font(.subheadline)
                    .frame(maxWidth: 200, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(Color.favsTextOnHighlight)
            // Tall enough for the walker, however few lines the text takes.
            .frame(maxWidth: .infinity, minHeight: 208, alignment: .topLeading)
            .readsWidth($loginWidth)
            .background(alignment: .topTrailing) {
                Image("MapWalker").resizable().scaledToFit().frame(height: 216)
                    .offset(x: 12, y: -8)
                    .accessibilityHidden(true)
            }

            SignInWithAppleButton(.signIn, onRequest: auth.prepare, onCompletion: auth.complete)
                .signInWithAppleButtonStyle(.black)
                .frame(height: 54)
                .clipShape(Capsule())

            Button { auth.signInWithGoogle() } label: {
                HStack(spacing: 8) {
                    GoogleLogo().frame(width: 18, height: 18)
                    Text("Sign in with Google").font(.headline)
                }
                .frame(maxWidth: .infinity, minHeight: 54)
                .foregroundStyle(Color.black)
                .background(Color.white, in: Capsule())
                .shadow(color: .black.opacity(0.1), radius: 6, y: 8)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Sign in with Google")
        }
        .padding(Spacing.lg)
        .background(Color.favsLime, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private var accountCard: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(spacing: Spacing.sm) {
                Circle().fill(LinearGradient(colors: [.favsLime, .favsCobalt], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 52, height: 52)
                    .overlay(Image(systemName: "person.fill").font(.title3).foregroundStyle(.white))
                VStack(alignment: .leading, spacing: 2) {
                    Text(auth.displayName ?? auth.email ?? String(localized: "Signed in")).font(.headline)
                    if let provider = auth.providerName {
                        Text("Signed in with \(provider)").font(.footnote).foregroundStyle(Color.favsTextSecondary)
                    }
                    Text("\(favorites.ids.count) saved places · synced").font(.footnote).foregroundStyle(Color.favsTextSecondary)
                    Text("\(community.favs) favs").font(.footnote.weight(.semibold)).foregroundStyle(Color.favsAccent)
                }
            }
            HStack {
                Button("Sign out") { auth.signOut() }.buttonStyle(.favsTinted)
                Spacer()
                Button("Delete account", role: .destructive) { confirmDelete = true }
                    .font(.subheadline)
            }
        }
        .padding(Spacing.lg)
        .background(Color.favsSurface, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    /// Tap a chip to switch an interest on or off; used by Ask and trip planning.
    private var interests: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            NavigationLinkHeader(title: String(localized: "What I like"), action: String(localized: "Edit")) { PreferencesForm() }
            FlowLayout(spacing: Spacing.xs) {
                ForEach(TravelPreferences.Interest.allCases) { interest in
                    let on = preferences.preferences.interests.contains(interest)
                    FavsChip(title: String(localized: String.LocalizationValue(interest.title)), isOn: on) {
                        if on { preferences.preferences.interests.remove(interest) }
                        else { preferences.preferences.interests.insert(interest) }
                    }
                }
            }
        }
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("SETTINGS").font(.caption2.weight(.semibold)).foregroundStyle(Color.favsTextTertiary)
            FavsListGroup {
                Menu {
                    ForEach(catalog.cities.sorted { $0.name < $1.name }) { c in
                        Button(c.name) { cityID = c.id; jumpCityID = c.id }
                    }
                } label: {
                    FavsListRow(systemImage: "mappin.and.ellipse", title: "My city",
                                value: catalog.city(id: cityID)?.name)
                }
                .buttonStyle(.plain)
                FavsListDivider()
                NavigationLink { PreferencesForm() } label: {
                    FavsListRow(systemImage: "figure.walk", title: "Travel preferences")
                }
                .buttonStyle(.plain)
                FavsListDivider()
                Button {
                    if photoVisits.access == .denied, let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    } else {
                        Task { await photoVisits.findVisits(in: catalog.allPlaces) }
                    }
                } label: {
                    FavsListRow(systemImage: "photo.on.rectangle.angled", title: "Places I've been, from my photos",
                                value: photoVisits.isScanning ? "…" : (photoVisits.lastScan == nil ? nil : "\(photoVisits.placeIDs.count)"))
                }
                .buttonStyle(.plain)
                .disabled(photoVisits.isScanning)
                FavsListDivider()
                NavigationLink { LeaderboardView() } label: {
                    FavsListRow(systemImage: "star.circle", title: "Favs and leaderboard",
                                value: auth.user == nil ? nil : "\(community.favs)")
                }
                .buttonStyle(.plain)
                FavsListDivider()
                if community.isModerator {
                    NavigationLink { ModerationView() } label: {
                        FavsListRow(systemImage: "checkmark.shield", title: "Moderation")
                    }
                    .buttonStyle(.plain)
                    FavsListDivider()
                }
                Button { tab = "ask" } label: {
                    FavsListRow(systemImage: "sparkles", title: "AI picks")
                }
                .buttonStyle(.plain)
                FavsListDivider()
                ShareLink(item: URL(string: "https://favs.website")!,
                          message: Text("Favs: places in European cities picked by locals")) {
                    FavsListRow(systemImage: "square.and.arrow.up", title: "Invite a friend")
                }
                .buttonStyle(.plain)
                FavsListDivider()
                Link(destination: URL(string: "mailto:info@favs.club?subject=New%20place%20for%20Favs")!) {
                    FavsListRow(systemImage: "plus.circle", title: "Suggest a place")
                }
                .buttonStyle(.plain)
                FavsListDivider()
                Link(destination: URL(string: "mailto:info@favs.club?subject=Favs%20feedback")!) {
                    FavsListRow(systemImage: "envelope", title: "Send feedback")
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var about: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) {
                aboutSite
                Text("·")
                privacyLink
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 4) { aboutSite }
                privacyLink
            }
        }
        .font(.footnote)
        .foregroundStyle(Color.favsTextTertiary)
        .tint(Color.favsTextTertiary)
    }

    @ViewBuilder private var aboutSite: some View {
        Text("Favs \(version)")
        Text("·")
        Link("favs.website", destination: URL(string: "https://favs.website")!)
    }

    private var privacyLink: some View {
        Link("Privacy policy", destination: URL(string: "https://favs.website/privacy")!)
    }
}

/// Section header whose action opens a screen.
private struct NavigationLinkHeader<Destination: View>: View {
    let title: String
    let action: String
    @ViewBuilder let destination: () -> Destination

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.title2.bold()).foregroundStyle(Color.favsTextPrimary)
            Spacer()
            NavigationLink(action, destination: destination)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.favsAccent)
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

import FirebaseCore
import GoogleSignIn
import SwiftUI

@main
struct FavsApp: App {
    @State private var catalog = CatalogStore()
    @State private var favorites = FavoritesStore()
    @State private var location = LocationProvider()
    @State private var preferences = PreferencesStore()
    @State private var trips = TripsStore()
    @State private var visits = VisitsStore()
    @State private var photoVisits = PhotoVisitsStore()
    @State private var community = CommunityStore()
    @State private var auth: AuthStore
    @AppStorage("root.tab") private var tab = "guides"

    init() {
        FirebaseApp.configure()
        if let clientID = FirebaseApp.app()?.options.clientID {
            GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
        }
        _auth = State(initialValue: AuthStore())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(catalog)
                .environment(visits)
                .environment(photoVisits)
                .environment(community)
                .environment(favorites)
                .environment(location)
                .environment(auth)
                .environment(preferences)
                .environment(trips)
                .task { await catalog.refresh() }
                // Pick up new photos once a day if the user already allowed photo access.
                .task(id: catalog.allPlaces.count) { await photoVisits.refreshIfAllowed(places: catalog.allPlaces) }
                .task(id: auth.uid) { favorites.bind(uid: auth.uid) }
                .task(id: auth.uid) { await community.bind(uid: auth.uid) }
        }
        // iPad menu bar and keyboard: ⌘1–⌘5 switch sections.
        .commands {
            CommandGroup(after: .sidebar) {
                Button("Guides", systemImage: "book") { tab = "guides" }.keyboardShortcut("1")
                Button("Map", systemImage: "map") { tab = "explore" }.keyboardShortcut("2")
                Button("My places", systemImage: "bookmark") { tab = "saved" }.keyboardShortcut("3")
                Button("Profile", systemImage: "person.crop.circle") { tab = "profile" }.keyboardShortcut("4")
                Button("Ask", systemImage: "sparkles") { tab = "ask" }.keyboardShortcut("5")
            }
        }
    }
}

struct RootView: View {
    @Environment(CatalogStore.self) private var catalog
    @Environment(TripsStore.self) private var trips
    @AppStorage("root.tab") private var tab = "guides"
    @AppStorage("welcome.seen") private var welcomeSeen = false
    @State private var sharedList: SharedList?

    var body: some View {
        Group {
            if welcomeSeen {
                // A list opened from a link before the welcome was finished shows up right after it.
                tabs.sheet(item: $sharedList) { list in
                    SharedListView(list: list) { tab = "saved" }
                }
            } else {
                WelcomeView { withAnimation { welcomeSeen = true } }
            }
        }
        .tint(.favsAccent)
        .onAppear { if tab == "about" { tab = "profile" } }
        .onOpenURL { url in
            // A shared list (Universal Link or favs://), otherwise Google Sign-In coming back.
            if let list = SharedList(url: url) { sharedList = list } else { GIDSignIn.sharedInstance.handle(url) }
        }
    }

    /// Design 01–07: Guides (home), Map, Saved, Profile, and Ask as the
    /// search tab. On iOS 26 the bar is Liquid Glass, floats, and shrinks while scrolling.
    /// On iPad the bar sits at the top and opens into a sidebar with cities and trips.
    @ViewBuilder private var tabs: some View {
        if #available(iOS 18.0, *) {
            TabView(selection: $tab) {
                Tab("Guides", systemImage: "book", value: "guides") { GuidesView() }
                Tab("Map", systemImage: "map", value: "explore") { ExploreView() }
                Tab("My places", systemImage: "bookmark", value: "saved") { SavedView() }
                Tab("Profile", systemImage: "person.crop.circle", value: "profile") { ProfileView() }
                Tab("Ask", systemImage: "sparkles", value: "ask", role: askRole) { AskView() }
            }
            .tabViewStyle(.sidebarAdaptable)
            // The stores are passed by hand: while a window changes between the tab bar and the sidebar,
            // the footer is built without the app's environment and would crash.
            .tabViewSidebarFooter { SidebarShortcuts().environment(catalog).environment(trips) }
            .minimizingTabBar()
        } else {
            TabView(selection: $tab) {
                GuidesView()
                    .tabItem { Label("Guides", systemImage: "book") }
                    .tag("guides")
                ExploreView()
                    .tabItem { Label("Map", systemImage: "map") }
                    .tag("explore")
                SavedView()
                    .tabItem { Label("My places", systemImage: "bookmark") }
                    .tag("saved")
                ProfileView()
                    .tabItem { Label("Profile", systemImage: "person.crop.circle") }
                    .tag("profile")
                AskView()
                    .tabItem { Label("Ask", systemImage: "sparkles") }
                    .tag("ask")
            }
        }
    }
}

/// iPhone shows Ask as the round search tab; the iPad bar has room for its name, except on iPad mini:
/// upright, the Russian names don't fit and the system would hide Ask behind an arrow.
@available(iOS 18.0, *)
@MainActor private var askRole: TabRole? {
    let screen = UIScreen.main.bounds
    return UIDevice.current.userInterfaceIdiom == .pad && min(screen.width, screen.height) > 760 ? nil : .search
}

/// Under the sections in the iPad sidebar: the biggest cities and the user's trips.
private struct SidebarShortcuts: View {
    @Environment(CatalogStore.self) private var catalog
    @Environment(TripsStore.self) private var trips
    @AppStorage("root.tab") private var tab = "guides"
    @AppStorage("explore.cityID") private var cityID = ""
    @AppStorage("explore.jumpCityID") private var jumpCityID = ""
    @AppStorage("saved.openTripID") private var openTripID = ""
    @AppStorage("guides.homeRequests") private var homeRequests = 0
    @State private var showsAll = false

    private var cities: [(city: City, count: Int)] {
        let counts = Dictionary(catalog.allPlaces.map { ($0.city, 1) }, uniquingKeysWith: +)
        return catalog.cities.map { (city: $0, count: counts[$0.id] ?? 0) }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.city.name < $1.city.name }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header("Cities")
            ForEach(cities.prefix(showsAll ? cities.count : 5), id: \.city.id) { item in
                row(item.city.name, value: "\(item.count)", systemImage: "mappin.and.ellipse") {
                    cityID = item.city.id
                    jumpCityID = item.city.id
                    if tab == "guides" { homeRequests += 1 } else { tab = "explore" }
                }
                .accessibilityAddTraits(item.city.id == cityID ? .isSelected : [])
            }
            if !showsAll && cities.count > 5 {
                row(String(localized: "All cities"), systemImage: "ellipsis") { withAnimation { showsAll = true } }
            }
            if !trips.trips.isEmpty {
                header("Trips")
                ForEach(trips.trips) { trip in
                    row(catalog.city(id: trip.cityID)?.name ?? trip.cityID.capitalized,
                        value: trip.date(ofDay: 0)?.formatted(.dateTime.day().month(.abbreviated)),
                        systemImage: "suitcase") {
                        openTripID = trip.id.uuidString
                        tab = "saved"
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func header(_ title: LocalizedStringKey) -> some View {
        Text(title).font(.headline).foregroundStyle(Color.favsTextPrimary)
            .padding(.top, Spacing.lg).padding(.bottom, Spacing.xs)
            .accessibilityAddTraits(.isHeader)
    }

    private func row(_ title: String, value: String? = nil, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: Spacing.sm) {
                Image(systemName: systemImage).foregroundStyle(Color.favsAccent).frame(width: 24)
                Text(title).foregroundStyle(Color.favsTextPrimary).lineLimit(1)
                Spacer(minLength: Spacing.xs)
                if let value { Text(value).font(.subheadline).foregroundStyle(Color.favsTextTertiary) }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverEffect(.highlight)
    }
}

private extension View {
    @ViewBuilder func minimizingTabBar() -> some View {
        if #available(iOS 26.0, *) {
            self.tabBarMinimizeBehavior(.onScrollDown)
        } else {
            self
        }
    }
}

/// Screens with the bar hidden (place, guide) keep the swipe from the left edge to go back.
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1
    }
}

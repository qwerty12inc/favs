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
    @State private var auth: AuthStore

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
                .environment(favorites)
                .environment(location)
                .environment(auth)
                .environment(preferences)
                .environment(trips)
                .task { await catalog.refresh() }
                .task(id: auth.uid) { favorites.bind(uid: auth.uid) }
        }
    }
}

struct RootView: View {
    @Environment(CatalogStore.self) private var catalog
    @AppStorage("root.tab") private var tab = "explore"
    @State private var sharedList: SharedList?

    var body: some View {
        tabs
            .tint(.favsAccent)
        .onAppear { if tab == "about" { tab = "profile" } }
        .onOpenURL { url in
            // A shared list (Universal Link or favs://), otherwise Google Sign-In coming back.
            if let list = SharedList(url: url) { sharedList = list } else { GIDSignIn.sharedInstance.handle(url) }
        }
        .sheet(item: $sharedList) { list in
            SharedListView(list: list) { tab = "saved" }
        }
    }

    /// Design system v0.1: Map, Guides (once there are guides), Saved, Profile, and Ask as the
    /// search tab. On iOS 26 the bar is Liquid Glass, floats, and shrinks while scrolling.
    @ViewBuilder private var tabs: some View {
        if #available(iOS 18.0, *) {
            TabView(selection: $tab) {
                Tab("Map", systemImage: "map", value: "explore") { ExploreView() }
                if !catalog.guides.isEmpty {
                    Tab("Guides", systemImage: "book", value: "guides") { GuidesView() }
                }
                Tab("Saved", systemImage: "bookmark", value: "saved") { SavedView() }
                Tab("Profile", systemImage: "person.crop.circle", value: "profile") { ProfileView() }
                Tab("Ask", systemImage: "sparkles", value: "ask", role: .search) { AskView() }
            }
            .minimizingTabBar()
        } else {
            TabView(selection: $tab) {
                ExploreView()
                    .tabItem { Label("Map", systemImage: "map") }
                    .tag("explore")
                if !catalog.guides.isEmpty {
                    GuidesView()
                        .tabItem { Label("Guides", systemImage: "book") }
                        .tag("guides")
                }
                SavedView()
                    .tabItem { Label("Saved", systemImage: "bookmark") }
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

private extension View {
    @ViewBuilder func minimizingTabBar() -> some View {
        if #available(iOS 26.0, *) {
            self.tabBarMinimizeBehavior(.onScrollDown)
        } else {
            self
        }
    }
}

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
        TabView(selection: $tab) {
            ExploreView()
                .tabItem { Label("Explore", systemImage: "map") }
                .tag("explore")
            AskView()
                .tabItem { Label("Ask", systemImage: "sparkles") }
                .tag("ask")
            if !catalog.guides.isEmpty {
                GuidesView()
                    .tabItem { Label("Guides", systemImage: "book") }
                    .tag("guides")
            }
            SavedView()
                .tabItem { Label("Saved", systemImage: "heart") }
                .tag("saved")
            ProfileView()
                .tabItem { Label("Profile", systemImage: "person.crop.circle") }
                .tag("profile")
        }
        .onAppear { if tab == "about" { tab = "profile" } }
        .onOpenURL { url in
            // A shared list (Universal Link or favs://), otherwise Google Sign-In coming back.
            if let list = SharedList(url: url) { sharedList = list } else { GIDSignIn.sharedInstance.handle(url) }
        }
        .sheet(item: $sharedList) { list in
            SharedListView(list: list) { tab = "saved" }
        }
    }
}

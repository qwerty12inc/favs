import FirebaseCore
import GoogleSignIn
import SwiftUI

@main
struct FavsApp: App {
    @State private var catalog = CatalogStore()
    @State private var favorites = FavoritesStore()
    @State private var location = LocationProvider()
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
                .task { await catalog.refresh() }
                .task(id: auth.uid) { favorites.bind(uid: auth.uid) }
                .onOpenURL { GIDSignIn.sharedInstance.handle($0) }
        }
    }
}

struct RootView: View {
    @Environment(CatalogStore.self) private var catalog

    var body: some View {
        TabView {
            ExploreView()
                .tabItem { Label("Explore", systemImage: "map") }
            if !catalog.guides.isEmpty {
                GuidesView()
                    .tabItem { Label("Guides", systemImage: "book") }
            }
            SavedView()
                .tabItem { Label("Saved", systemImage: "heart") }
            ProfileView()
                .tabItem { Label("Profile", systemImage: "person.crop.circle") }
        }
    }
}

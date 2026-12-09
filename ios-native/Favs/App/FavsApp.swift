import SwiftUI

@main
struct FavsApp: App {
    @State private var catalog = CatalogStore()
    @State private var favorites = FavoritesStore()
    @State private var location = LocationProvider()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(catalog)
                .environment(favorites)
                .environment(location)
                .task { await catalog.refresh() }
        }
    }
}

struct RootView: View {
    @Environment(CatalogStore.self) private var catalog
    @AppStorage("root.tab") private var tab = "explore"

    var body: some View {
        TabView(selection: $tab) {
            ExploreView()
                .tabItem { Label("Explore", systemImage: "map") }
                .tag("explore")
            if !catalog.guides.isEmpty {
                GuidesView()
                    .tabItem { Label("Guides", systemImage: "book") }
                    .tag("guides")
            }
            SavedView()
                .tabItem { Label("Saved", systemImage: "heart") }
                .tag("saved")
            AboutView()
                .tabItem { Label("About", systemImage: "info.circle") }
                .tag("about")
        }
    }
}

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

    var body: some View {
        TabView {
            ExploreView()
                .tabItem { Label("Explore", systemImage: "map") }
            AskView()
                .tabItem { Label("Ask", systemImage: "sparkles") }
            if !catalog.guides.isEmpty {
                GuidesView()
                    .tabItem { Label("Guides", systemImage: "book") }
            }
            SavedView()
                .tabItem { Label("Saved", systemImage: "heart") }
            AboutView()
                .tabItem { Label("About", systemImage: "info.circle") }
        }
    }
}

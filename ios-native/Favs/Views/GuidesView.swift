import SwiftUI

struct GuidesView: View {
    @Environment(CatalogStore.self) private var catalog

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 16) {
                    ForEach(catalog.guides) { guide in
                        NavigationLink(value: guide) { GuideCard(guide: guide, city: guide.city.flatMap(catalog.city(id:))) }
                            .buttonStyle(.plain)
                    }
                }
                .padding()
            }
            .navigationTitle("Guides")
            .navigationDestination(for: Guide.self) { GuideDetailView(guide: $0) }
            .navigationDestination(for: Place.self) { PlaceDetailView(place: $0) }
            .overlay {
                if catalog.guides.isEmpty {
                    ContentUnavailableView("Guides are coming", systemImage: "book",
                                           description: Text("Event guides and local picks will appear here."))
                }
            }
        }
    }
}

struct GuideCard: View {
    let guide: Guide
    let city: City?
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            RemoteImage(url: guide.coverURL ?? city?.imageURL)
                .frame(height: 200)
                .clipped()
            LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .center, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 4) {
                Text(guide.title).font(.title2.bold())
                if let sub = guide.subtitle { Text(sub).font(.subheadline) }
            }
            .foregroundStyle(.white)
            .padding()
        }
        .frame(height: 200)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

struct GuideDetailView: View {
    let guide: Guide
    @Environment(CatalogStore.self) private var catalog

    var body: some View {
        List {
            Section {
                if let sub = guide.subtitle { Text(sub).font(.headline) }
                if let body = guide.body { Text(body) }
            }
            Section("Places") {
                ForEach(catalog.places(for: guide)) { place in
                    NavigationLink(value: place) { PlaceRow(place: place) }
                }
            }
        }
        .navigationTitle(guide.title)
    }
}

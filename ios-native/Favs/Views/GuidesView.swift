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
            .background(Color.favsCanvas)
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

/// Wise-like cover: the guide title in huge caps on a bright color (design system v0.1).
struct GuideCard: View {
    let guide: Guide
    let city: City?
    var body: some View {
        GuideCover(title: guide.title, kicker: kicker, meta: "\(guide.placeIDs.count) places",
                   tone: GuideCover.tone(for: guide.id))
    }

    private var kicker: String? {
        [guide.startDate.map { dates($0) }, city?.name].compactMap { $0 }.joined(separator: " · ").nilIfEmpty
    }

    private func dates(_ start: String) -> String {
        guard let end = guide.endDate, end != start else { return start }
        return "\(start) – \(end)"
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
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
        .favsCanvasBackground()
        .navigationTitle(guide.title)
    }
}

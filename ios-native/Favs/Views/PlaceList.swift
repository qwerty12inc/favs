import SwiftUI
import CoreLocation

struct PlaceList: View {
    let places: [Place]
    @Environment(LocationProvider.self) private var location

    private var sorted: [Place] {
        guard let here = location.location else { return places }
        return places.sorted { distance($0, here) < distance($1, here) }
    }

    var body: some View {
        List(sorted) { place in
            NavigationLink(value: place) { PlaceRow(place: place) }
        }
        .listStyle(.plain)
        .favsCanvasBackground()
        .onAppear { location.request() }
    }

    private func distance(_ p: Place, _ here: CLLocation) -> CLLocationDistance {
        CLLocation(latitude: p.coordinates.latitude, longitude: p.coordinates.longitude).distance(from: here)
    }
}

struct PlaceRow: View {
    let place: Place
    @Environment(FavoritesStore.self) private var favorites
    @Environment(LocationProvider.self) private var location

    var body: some View {
        HStack(spacing: 12) {
            RemoteImage(url: place.photos?.first)
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(place.name).font(.headline).foregroundStyle(Color.favsTextPrimary)
                HStack(spacing: 6) {
                    Circle().fill(PlaceCategory.color(place.category)).frame(width: 8, height: 8)
                    Text(meta).font(.subheadline).foregroundStyle(Color.favsTextSecondary).lineLimit(1)
                }
                // "Why go": the first line of the description, if there is one.
                if let why = place.description?.split(separator: "\n").first, !why.isEmpty {
                    Text(why).font(.footnote).foregroundStyle(Color.favsTextTertiary).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if favorites.contains(place) {
                Image(systemName: "bookmark.fill").foregroundStyle(Color.favsAccent)
            }
        }
        .padding(.vertical, 4)
    }

    /// Rating, kind or first labels, then distance: "★ 4.7 · Specialty coffee · 350 m".
    private var meta: String {
        let what = place.kindTitle ?? place.labels.prefix(2).joined(separator: " · ")
        return [place.ratingText.map { "★ \($0)" }, what, distanceText]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private var distanceText: String? {
        guard let here = location.location else { return nil }
        let meters = CLLocation(latitude: place.coordinates.latitude, longitude: place.coordinates.longitude).distance(from: here)
        return Measurement(value: meters, unit: UnitLength.meters)
            .formatted(.measurement(width: .abbreviated, usage: .road))
    }
}

struct RemoteImage: View {
    let url: URL?
    var body: some View {
        AsyncImage(url: url) { phase in
            if let image = phase.image {
                image.resizable().scaledToFill()
            } else {
                Rectangle().fill(Color.favsSurfaceSecondary)
                    .overlay(Image(systemName: "photo").foregroundStyle(.tertiary))
            }
        }
    }
}

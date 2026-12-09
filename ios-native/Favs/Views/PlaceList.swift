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
                .clipShape(RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 4) {
                Text(place.name).font(.headline)
                Text(place.labels.prefix(3).joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                if let d = distanceText { Text(d).font(.caption2).foregroundStyle(.secondary) }
            }
            Spacer()
            if favorites.contains(place) {
                Image(systemName: "heart.fill").foregroundStyle(Color.accentColor)
            }
        }
        .padding(.vertical, 4)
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
                Rectangle().fill(Color(.secondarySystemBackground))
                    .overlay(Image(systemName: "photo").foregroundStyle(.tertiary))
            }
        }
    }
}

import MapKit
import SwiftUI

/// Map beside a list on iPad: numbered pins that match the numbers in the list, and the walk between
/// them as a line. A tapped pin is selected, so the list can show the same place.
struct GuideMap: View {
    let places: [Place]
    @Binding var selection: String?
    var showsRoute = false
    /// What to show while there are no places.
    var fallback: MKCoordinateRegion?

    @State private var position: MapCameraPosition = .automatic
    @State private var size = CGSize(width: 400, height: 800)

    /// All places with room for their pins around them: the automatic position cuts off the pins at the edges.
    private var fitted: MapCameraPosition {
        let lats = places.map(\.coordinates.latitude), lons = places.map(\.coordinates.longitude)
        guard let south = lats.min(), let north = lats.max(), let west = lons.min(), let east = lons.max() else {
            return fallback.map { .region($0) } ?? .automatic
        }
        let roomX = size.width / max(size.width - 110, 100), roomY = size.height / max(size.height - 160, 100)
        return .region(MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: (south + north) / 2, longitude: (west + east) / 2),
            span: MKCoordinateSpan(latitudeDelta: max((north - south) * roomY, 0.008),
                                   longitudeDelta: max((east - west) * roomX, 0.008))))
    }

    var body: some View {
        Map(position: $position, selection: $selection) {
            if showsRoute && places.count > 1 {
                MapPolyline(coordinates: places.map(\.coordinates.clLocation))
                    .stroke(Color.favsAccent, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            }
            ForEach(Array(places.enumerated()), id: \.element.id) { i, place in
                Annotation(place.name, coordinate: place.coordinates.clLocation) {
                    let on = selection == place.id
                    Text("\(i + 1)")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(on ? Color.white : Color.favsTextInverse)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(on ? Color.favsAccent : Color.favsInverse))
                        .overlay(Circle().stroke(.white, lineWidth: 3))
                        .shadow(color: .black.opacity(0.15), radius: 3, y: 2)
                        .scaleEffect(on ? 1.2 : 1)
                        .animation(.snappy, value: on)
                        .accessibilityLabel("\(i + 1), \(place.name)")
                }
                .tag(place.id)
            }
            UserAnnotation()
        }
        // A map keeps its zoom when it gets narrower (first layout pass, rotation) and then cuts off pins;
        // a new width starts a new map, which fits the places again.
        .id(size.width)
        .onAppear { position = fitted }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { new in
            guard new.width > 0 else { return }
            size = new
            position = fitted
        }
        .onChange(of: places.map(\.id)) {
            withAnimation { position = fitted }
        }
        // The city can arrive after the map (the app opened on this tab) or change.
        .onChange(of: fallback?.center.latitude) {
            if places.isEmpty { position = fitted }
        }
    }
}

/// Google Maps walking directions through the places in order (up to 9 stops in between).
func walkingRouteURL(_ places: [Place]) -> URL? {
    guard places.count >= 2 else { return nil }
    func ll(_ p: Place) -> String { "\(p.coordinates.latitude),\(p.coordinates.longitude)" }
    var c = URLComponents(string: "https://www.google.com/maps/dir/")!
    let stops = places.prefix(11)
    c.queryItems = [
        .init(name: "api", value: "1"),
        .init(name: "origin", value: ll(stops.first!)),
        .init(name: "destination", value: ll(stops.last!)),
        .init(name: "waypoints", value: stops.dropFirst().dropLast().map(ll).joined(separator: "|")),
        .init(name: "travelmode", value: "walking"),
    ]
    return c.url
}

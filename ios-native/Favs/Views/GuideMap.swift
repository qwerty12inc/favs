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

    private var emptyPosition: MapCameraPosition { fallback.map { .region($0) } ?? .automatic }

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
        .onAppear { position = places.isEmpty ? emptyPosition : .automatic }
        .onChange(of: places.map(\.id)) {
            withAnimation { position = places.isEmpty ? emptyPosition : .automatic }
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

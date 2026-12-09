import SwiftUI
import MapKit
import CoreLocation

struct ExploreView: View {
    @Environment(CatalogStore.self) private var catalog
    @Environment(LocationProvider.self) private var location
    /// The city whose places are shown: the one in view on the map, not a filter the user has to set.
    @AppStorage("explore.cityID") private var cityID: String = ""
    /// The user's position opens their city once per launch; after that the map decides.
    @State private var openedAtUserLocation = false
    @State private var filter: String?
    @State private var showMap = true
    @State private var selected: Place?
    @State private var camera: MapCameraPosition = .automatic

    private var city: City? { catalog.city(id: cityID) ?? catalog.cities.first }

    private var places: [Place] {
        guard let city else { return [] }
        let all = catalog.places(in: city.id)
        guard let filter else { return all }
        return all.filter { usesCategories ? $0.category == filter : $0.labels.contains(filter) }
    }

    /// Categories are a useful filter only when the city has several of them; otherwise filter by label.
    private var usesCategories: Bool { (city?.categories.count ?? 0) > 1 }

    /// Chips above the map: the city's categories, or its most common labels.
    private var filters: [String] {
        guard let city else { return [] }
        if usesCategories { return city.categories.map(\.name) }
        let counts = Dictionary(catalog.places(in: city.id).flatMap(\.labels).map { ($0, 1) }, uniquingKeysWith: +)
        return counts.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.prefix(8).map(\.key)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                let filters = filters
                if !filters.isEmpty {
                    FilterBar(filters: filters, selected: $filter)
                }
                if showMap {
                    map
                } else {
                    PlaceList(places: places)
                }
            }
            .navigationTitle(city?.name ?? "Favs")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { cityMenu }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showMap.toggle() } label: {
                        Image(systemName: showMap ? "list.bullet" : "map")
                    }
                    .accessibilityLabel(showMap ? "Show list" : "Show map")
                }
            }
            .navigationDestination(for: Place.self) { PlaceDetailView(place: $0) }
            .sheet(item: $selected) { place in
                NavigationStack { PlaceDetailView(place: place) }
                    .presentationDetents([.medium, .large])
            }
            .overlay {
                if catalog.cities.isEmpty {
                    ContentUnavailableView("No places yet", systemImage: "cup.and.saucer",
                                           description: Text("Check your connection and try again."))
                }
            }
            .onChange(of: cityID) { filter = nil }
            .onChange(of: location.location) { openUserCity() }
            .onChange(of: catalog.cities.count) { openUserCity() }
            .onAppear {
                location.request()
                recenter()
                openUserCity()
            }
        }
    }

    private var map: some View {
        Map(position: $camera) {
            ForEach(places) { place in
                Annotation(place.name, coordinate: place.coordinates.clLocation) {
                    Button { selected = place } label: {
                        Image(systemName: place.category.lowercased().contains("eat") ? "fork.knife.circle.fill" : "cup.and.saucer.fill")
                            .font(.title2)
                            .foregroundStyle(.white, Color.accentColor)
                            .padding(6)
                            .background(Circle().fill(Color.accentColor))
                    }
                    .buttonStyle(.plain)
                }
            }
            UserAnnotation()
        }
        .mapControls { MapUserLocationButton(); MapCompass() }
        .onMapCameraChange(frequency: .onEnd) { context in
            // Panning or the location button moved the map: show the city that is now in view.
            let center = context.region.center
            if let c = nearestCity(to: CLLocation(latitude: center.latitude, longitude: center.longitude),
                                   within: 40_000), c.id != cityID {
                cityID = c.id
            }
        }
    }

    private var cityMenu: some View {
        Menu {
            ForEach(catalog.cities) { c in
                Button(c.name) { jump(to: c) }
            }
        } label: {
            Label(city?.name ?? "City", systemImage: "building.2")
        }
    }

    /// Moves the map to the city the user is in (within 60 km), once per launch.
    private func openUserCity() {
        guard !openedAtUserLocation, !catalog.cities.isEmpty, let here = location.location else { return }
        openedAtUserLocation = true
        if let c = nearestCity(to: here, within: 60_000) { jump(to: c) }
    }

    private func nearestCity(to point: CLLocation, within meters: CLLocationDistance) -> City? {
        func distance(_ c: City) -> CLLocationDistance {
            point.distance(from: CLLocation(latitude: c.center.latitude, longitude: c.center.longitude))
        }
        guard let nearest = catalog.cities.min(by: { distance($0) < distance($1) }),
              distance(nearest) < meters else { return nil }
        return nearest
    }

    /// The city menu is a shortcut: it moves the map, and the map picks the places.
    private func jump(to c: City) {
        cityID = c.id
        recenter()
    }

    private func recenter() {
        guard let city else { return }
        camera = .region(MKCoordinateRegion(center: city.center.clLocation,
                                            span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08)))
    }
}

struct FilterBar: View {
    let filters: [String]
    @Binding var selected: String?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("All", isOn: selected == nil) { selected = nil }
                ForEach(filters, id: \.self) { f in
                    chip(f.prefix(1).uppercased() + f.dropFirst(), isOn: selected == f) { selected = f }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    }

    private func chip(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 14).padding(.vertical, 7)
                .background(Capsule().fill(isOn ? Color.accentColor : Color(.secondarySystemBackground)))
                .foregroundStyle(isOn ? .white : .primary)
        }
        .buttonStyle(.plain)
    }
}

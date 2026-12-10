import SwiftUI
import MapKit
import CoreLocation

struct ExploreView: View {
    @Environment(CatalogStore.self) private var catalog
    @Environment(LocationProvider.self) private var location
    /// Last city the map was in; only used to place the map on launch when location is unknown.
    @AppStorage("explore.cityID") private var cityID: String = ""
    /// Set by the city list in About: the map flies there and clears it.
    @AppStorage("explore.jumpCityID") private var jumpCityID: String = ""
    /// What the map shows right now. Places come from this region, not from a chosen city.
    @State private var region: MKCoordinateRegion?
    /// The user's position opens their city once per launch; after that the map decides.
    @State private var openedAtUserLocation = false
    @State private var category: String?
    @State private var label: String?
    @State private var showMap = true
    @State private var selected: Place?
    @State private var camera: MapCameraPosition = .automatic

    private var city: City? { catalog.city(id: cityID) ?? catalog.cities.first }

    /// Too far zoomed out, pins would be a blur: show none and ask to zoom in.
    private var zoomedOut: Bool { (region?.span.latitudeDelta ?? 0) > 1.0 }

    /// Places inside the visible map region (with a small margin); before the map reports one, the last city's.
    private var cityPlaces: [Place] {
        guard let region else { return city.map { catalog.places(in: $0.id) } ?? [] }
        guard !zoomedOut else { return [] }
        let lat = region.span.latitudeDelta * 0.6, lon = region.span.longitudeDelta * 0.6
        return catalog.allPlaces.filter {
            abs($0.coordinates.latitude - region.center.latitude) < lat
                && abs($0.coordinates.longitude - region.center.longitude) < lon
        }
    }

    private var places: [Place] {
        cityPlaces.filter { p in
            (category == nil || p.category == category) && (label == nil || p.labels.contains(label!))
        }
    }

    /// Category chips appear only when the city has more than one category.
    private var categories: [String] {
        let present = Set(cityPlaces.map(\.category))
        guard present.count > 1 else { return [] }
        let order = ["food", "drinks", "stay", "culture"]
        return present.sorted { (order.firstIndex(of: $0) ?? 99, $0) < (order.firstIndex(of: $1) ?? 99, $1) }
    }

    /// Label chips: the most common labels among places of the chosen category.
    private var labels: [String] {
        let pool = cityPlaces.filter { category == nil || $0.category == category }
        let counts = Dictionary(pool.flatMap(\.labels).map { ($0, 1) }, uniquingKeysWith: +)
        return counts.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.prefix(8).map(\.key)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                let categories = categories
                if !categories.isEmpty {
                    FilterBar(filters: categories, title: PlaceCategory.title, selected: $category)
                }
                let labels = labels
                if !labels.isEmpty {
                    FilterBar(filters: labels, selected: $label)
                }
                if showMap {
                    map
                } else {
                    PlaceList(places: places)
                }
            }
            .navigationTitle(titleCity?.name ?? "Favs")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) { cityMenu }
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
                if showMap && zoomedOut && !catalog.cities.isEmpty {
                    Text("Zoom in to see places")
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(Capsule().fill(.regularMaterial))
                }
                if catalog.cities.isEmpty {
                    ContentUnavailableView("No places yet", systemImage: "cup.and.saucer",
                                           description: Text("Check your connection and try again."))
                }
            }
            .onChange(of: titleCity?.id) { category = nil; label = nil }
            .onChange(of: jumpCityID) { handleJump() }
            .onChange(of: category) { label = nil }
            .onChange(of: location.location) { openUserCity() }
            .onChange(of: catalog.cities.count) { openUserCity() }
            .onAppear {
                location.request()
                if !handleJump() {
                    recenter()
                    openUserCity()
                }
            }
        }
    }

    private var map: some View {
        Map(position: $camera) {
            ForEach(places) { place in
                Annotation(place.name, coordinate: place.coordinates.clLocation) {
                    Button { selected = place } label: {
                        Image(systemName: PlaceCategory.icon(place.category))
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
            // Panning, zooming or the location button moved the map: places follow what is on screen.
            region = context.region
            if let c = titleCity, c.id != cityID { cityID = c.id }
        }
    }

    /// Title in the middle of the bar: the city in view; tapping it lists all cities to fly to.
    private var cityMenu: some View {
        Menu {
            ForEach(catalog.cities.sorted { $0.name < $1.name }) { c in
                Button { jump(to: c) } label: {
                    if c.id == titleCity?.id { Label(c.name, systemImage: "checkmark") } else { Text(c.name) }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(titleCity?.name ?? "Choose a city").font(.headline)
                Image(systemName: "chevron.down").font(.caption.weight(.semibold))
            }
            .foregroundStyle(.primary)
        }
        .accessibilityLabel("City: \(titleCity?.name ?? "none"). Choose a city")
    }

    /// The city in view, for the title. Nil when the map shows somewhere we have no city.
    private var titleCity: City? {
        guard let region else { return city }
        guard !zoomedOut else { return nil }
        return nearestCity(to: CLLocation(latitude: region.center.latitude, longitude: region.center.longitude),
                           within: 40_000)
    }

    /// Flies to the city picked in About, if any. Returns whether it did.
    @discardableResult
    private func handleJump() -> Bool {
        guard !jumpCityID.isEmpty, let c = catalog.city(id: jumpCityID) else { return false }
        jumpCityID = ""
        openedAtUserLocation = true
        jump(to: c)
        return true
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

    /// Moves the map to a city; the map then picks the places.
    private func jump(to c: City) {
        cityID = c.id
        recenter()
    }

    private func recenter() {
        guard let city else { return }
        let target = MKCoordinateRegion(center: city.center.clLocation,
                                        span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08))
        camera = .region(target)
        // The list has no map to report its region, so set it here too.
        region = target
    }
}

struct FilterBar: View {
    let filters: [String]
    var title: (String) -> String = { $0.prefix(1).uppercased() + $0.dropFirst() }
    @Binding var selected: String?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("All", isOn: selected == nil) { selected = nil }
                ForEach(filters, id: \.self) { f in
                    chip(title(f), isOn: selected == f) { selected = f }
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

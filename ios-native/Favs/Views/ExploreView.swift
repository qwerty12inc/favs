import SwiftUI
import MapKit

struct ExploreView: View {
    @Environment(CatalogStore.self) private var catalog
    @AppStorage("explore.cityID") private var cityID: String = ""
    @State private var category: String?
    @State private var showMap = true
    @State private var selected: Place?
    @State private var camera: MapCameraPosition = .automatic

    private var city: City? { catalog.city(id: cityID) ?? catalog.cities.first }

    private var places: [Place] {
        guard let city else { return [] }
        let all = catalog.places(in: city.id)
        guard let category else { return all }
        return all.filter { $0.category == category }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let city, !city.categories.isEmpty {
                    CategoryBar(categories: city.categories, selected: $category)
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
            .onChange(of: cityID) { category = nil; recenter() }
            .onAppear(perform: recenter)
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
    }

    private var cityMenu: some View {
        Menu {
            ForEach(catalog.cities) { c in
                Button(c.name) { cityID = c.id }
            }
        } label: {
            Label(city?.name ?? "City", systemImage: "building.2")
        }
    }

    private func recenter() {
        guard let city else { return }
        camera = .region(MKCoordinateRegion(center: city.center.clLocation,
                                            span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08)))
    }
}

struct CategoryBar: View {
    let categories: [Category]
    @Binding var selected: String?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("All", isOn: selected == nil) { selected = nil }
                ForEach(categories) { c in
                    chip(c.name.capitalized, isOn: selected == c.name) { selected = c.name }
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

import SwiftUI

struct TripRoute: Hashable { let id: UUID }

/// "Plan a trip": city, dates and which saved places to take. Asks the preference questions first
/// if the user hasn't answered them in Ask yet.
struct TripSetupView: View {
    @Environment(CatalogStore.self) private var catalog
    @Environment(FavoritesStore.self) private var favorites
    @Environment(PreferencesStore.self) private var preferences
    @Environment(TripsStore.self) private var trips
    @Environment(\.dismiss) private var dismiss
    @AppStorage("explore.cityID") private var exploreCityID = ""

    var onCreated: (Trip) -> Void

    @State private var askPreferences = false
    @State private var cityID = ""
    @State private var firstDay = Calendar.current.date(byAdding: .day, value: 1, to: .now) ?? .now
    @State private var dayCount = 3
    @State private var selected: Set<String> = []

    private var saved: [Place] { favorites.ids.compactMap(catalog.place(id:)) }

    /// Every city in the catalog: the ones with saved places first (most saved first), then A–Z.
    private var cities: [City] {
        let counts = Dictionary(grouping: saved, by: \.city).mapValues(\.count)
        return catalog.cities.sorted {
            let a = counts[$0.id] ?? 0, b = counts[$1.id] ?? 0
            return a != b ? a > b : $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }

    private var savedInCity: [Place] {
        saved.filter { $0.city == cityID }.sorted { $0.name < $1.name }
    }

    /// No saved places in the city yet: our picks there, matching what the user enjoys,
    /// places with badges and more labels first.
    private var suggestions: [Place] {
        let interests = preferences.preferences.interests
        let all = catalog.places(in: cityID)
        let matching = all.filter { $0.matches(interests) }
        return (matching.isEmpty ? all : matching)
            .sorted { (($0.badges?.count ?? 0), $0.labels.count, $1.name) > (($1.badges?.count ?? 0), $1.labels.count, $0.name) }
            .prefix(20).map { $0 }
    }

    private var isSuggesting: Bool { savedInCity.isEmpty }
    private var cityPlaces: [Place] { isSuggesting ? suggestions : savedInCity }
    private var cityName: String { catalog.cities.first { $0.id == cityID }?.name ?? "" }

    var body: some View {
        NavigationStack {
            Group {
                if askPreferences {
                    PreferencesForm(doneTitle: "Continue") { withAnimation { askPreferences = false } }
                } else {
                    form
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .onAppear {
            askPreferences = !preferences.isAnswered
            guard cityID.isEmpty else { return }
            let hasSaved = cities.first.map { c in saved.contains { $0.city == c.id } } ?? false
            if !hasSaved, catalog.cities.contains(where: { $0.id == exploreCityID }) {
                selectCity(exploreCityID)
            } else if let first = cities.first {
                selectCity(first.id)
            }
        }
    }

    private var form: some View {
        Form {
            if cities.isEmpty {
                ContentUnavailableView("Loading cities…", systemImage: "map")
            } else {
                Section {
                    Picker("City", selection: Binding(get: { cityID }, set: selectCity)) {
                        ForEach(cities) { Text($0.name).tag($0.id) }
                    }
                    DatePicker("First day", selection: $firstDay, in: Calendar.current.startOfDay(for: .now)...,
                               displayedComponents: .date)
                    Stepper(String(localized: "\(dayCount) days"), value: $dayCount, in: 1...7)
                } footer: {
                    Text(paceHint)
                }

                Section {
                    ForEach(cityPlaces) { place in
                        let on = selected.contains(place.id)
                        Button {
                            if on { selected.remove(place.id) } else { selected.insert(place.id) }
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(place.name).foregroundStyle(.primary)
                                    if let kind = place.kindTitle {
                                        Text(kind).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Image(systemName: on ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(on ? Color.accentColor : .secondary)
                            }
                        }
                        .tint(.primary)
                    }
                } header: {
                    Text(isSuggesting
                         ? String(localized: "Our picks · \(selected.count) of \(cityPlaces.count)")
                         : String(localized: "Places · \(selected.count) of \(cityPlaces.count)"))
                } footer: {
                    if isSuggesting {
                        Text("You haven't saved places in \(cityName) yet, so here are our picks. Save places with the bookmark to plan with them.")
                    }
                }

                Section {
                    Button("Edit my preferences") { withAnimation { askPreferences = true } }
                }
            }
        }
        .navigationTitle("Plan a trip")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Plan") { create() }.disabled(selected.isEmpty)
            }
        }
    }

    private var paceHint: String {
        let perDay = preferences.preferences.pace.placesPerDay
        let average = Double(selected.count) / Double(max(dayCount, 1))
        let rounded = Int(average.rounded(.up))
        let base = String(localized: "About \(rounded) places a day.")
        if average > Double(perDay) {
            let needed = Int((Double(selected.count) / Double(perDay)).rounded(.up))
            return base + " " + String(localized: "That's more than your \(perDay): add days (about \(needed)) or untick some places.")
        }
        return base
    }

    private func selectCity(_ id: String) {
        cityID = id
        let interests = preferences.preferences.interests
        // Start with the places that match what the user enjoys; everything if that leaves nothing.
        let perDay = preferences.preferences.pace.placesPerDay
        if isSuggesting {
            // Enough of the top picks to fill the days at the user's pace.
            selected = Set(cityPlaces.prefix(perDay * dayCount).map(\.id))
            return
        }
        let matching = cityPlaces.filter { $0.matches(interests) }
        selected = Set((matching.isEmpty ? cityPlaces : matching).map(\.id))
        dayCount = min(7, max(dayCount, Int((Double(selected.count) / Double(perDay)).rounded(.up))))
    }

    private func create() {
        let places = cityPlaces.filter { selected.contains($0.id) }
        let trip = TripPlanner.plan(places: places, cityID: cityID, firstDay: firstDay,
                                    dayCount: dayCount, preferences: preferences.preferences)
        trips.save(trip)
        dismiss()
        onCreated(trip)
    }
}

extension Place {
    func matches(_ interests: Set<TravelPreferences.Interest>) -> Bool {
        switch kind {
        case "coffee_shop", "bakery": interests.contains(.coffee)
        case "cafe": interests.contains(.coffee) || interests.contains(.food)
        case "restaurant": interests.contains(.food)
        case "bar": interests.contains(.bars)
        default: true
        }
    }
}

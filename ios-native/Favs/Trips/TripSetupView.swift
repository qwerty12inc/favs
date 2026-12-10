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

    var onCreated: (Trip) -> Void

    @State private var askPreferences = false
    @State private var cityID = ""
    @State private var firstDay = Calendar.current.date(byAdding: .day, value: 1, to: .now) ?? .now
    @State private var dayCount = 3
    @State private var selected: Set<String> = []

    private var saved: [Place] { favorites.ids.compactMap(catalog.place(id:)) }

    /// Cities with saved places, most saved first.
    private var cities: [City] {
        let counts = Dictionary(grouping: saved, by: \.city).mapValues(\.count)
        return catalog.cities.filter { counts[$0.id] != nil }
            .sorted { (counts[$0.id] ?? 0, $1.name) > (counts[$1.id] ?? 0, $0.name) }
    }

    private var cityPlaces: [Place] {
        saved.filter { $0.city == cityID }.sorted { $0.name < $1.name }
    }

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
            if cityID.isEmpty, let first = cities.first { selectCity(first.id) }
        }
    }

    private var form: some View {
        Form {
            if cities.isEmpty {
                ContentUnavailableView("Save some places first", systemImage: "heart",
                                       description: Text("Tap the heart on places you'd like to visit, then plan the trip here."))
            } else {
                Section {
                    Picker("City", selection: Binding(get: { cityID }, set: selectCity)) {
                        ForEach(cities) { Text($0.name).tag($0.id) }
                    }
                    DatePicker("First day", selection: $firstDay, in: Calendar.current.startOfDay(for: .now)...,
                               displayedComponents: .date)
                    Stepper("\(dayCount) \(dayCount == 1 ? "day" : "days")", value: $dayCount, in: 1...7)
                } footer: {
                    Text(paceHint)
                }

                Section("Places · \(selected.count) of \(cityPlaces.count)") {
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
        let base = "About \(rounded) \(rounded == 1 ? "place" : "places") a day."
        if average > Double(perDay) {
            let needed = Int((Double(selected.count) / Double(perDay)).rounded(.up))
            return base + " That's more than your \(perDay): add days (about \(needed)) or untick some places."
        }
        return base
    }

    private func selectCity(_ id: String) {
        cityID = id
        let interests = preferences.preferences.interests
        // Start with the places that match what the user enjoys; everything if that leaves nothing.
        let matching = cityPlaces.filter { $0.matches(interests) }
        selected = Set((matching.isEmpty ? cityPlaces : matching).map(\.id))
        let perDay = preferences.preferences.pace.placesPerDay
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
    var kindTitle: String? {
        switch kind {
        case "coffee_shop": "Coffee"
        case "cafe": "Cafe"
        case "bakery": "Bakery"
        case "restaurant": "Restaurant"
        case "bar": "Bar"
        default: nil
        }
    }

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

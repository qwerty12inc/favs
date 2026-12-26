import MapKit
import SwiftUI

/// The plan: days with times, a map of the chosen day, edits, and "Add to Calendar".
struct TripView: View {
    let tripID: UUID
    @Environment(CatalogStore.self) private var catalog
    @Environment(TripsStore.self) private var trips
    @Environment(PreferencesStore.self) private var preferences
    @Environment(\.dismiss) private var dismiss

    @State private var day: Int? = nil // nil = all days on the map
    @State private var editing: Trip.Stop?
    @State private var isAdding = false
    @State private var result: String?
    @State private var confirmDelete = false

    private var trip: Trip? { trips.trip(id: tripID) }
    private var places: [String: Place] {
        Dictionary(catalog.allPlaces.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    }

    var body: some View {
        Group {
            if let trip { content(trip) } else { ContentUnavailableView("Trip not found", systemImage: "suitcase") }
        }
        .navigationBarTitleDisplayMode(.inline)
        .favsReadableWidth()
    }

    private func content(_ trip: Trip) -> some View {
        List {
            Section {
                map(trip)
                    .frame(height: 240)
                    .listRowInsets(EdgeInsets())
                if trip.dayCount > 1 {
                    Picker("Day", selection: $day) {
                        Text("All").tag(Int?.none)
                        ForEach(0..<trip.dayCount, id: \.self) { Text("Day \($0 + 1)").tag(Int?.some($0)) }
                    }
                    .pickerStyle(.segmented)
                }
            }
            ForEach(visibleDays(trip), id: \.self) { d in
                Section(dayTitle(trip, d)) {
                    let stops = trip.stops(on: d)
                    if stops.isEmpty {
                        Text("Free day").foregroundStyle(.secondary)
                    }
                    ForEach(stops) { stop in
                        if let place = places[stop.placeID] {
                            Button { editing = stop } label: { StopRow(stop: stop, place: place) }
                                .buttonStyle(.plain)
                                .swipeActions { Button("Remove", role: .destructive) { remove(stop, from: trip) } }
                        }
                    }
                }
            }
            Section {
                Button {
                    Task { await addToCalendar(trip) }
                } label: {
                    HStack {
                        Spacer()
                        if isAdding { ProgressView() } else {
                            Label(LocalizedStringKey(trip.addedToCalendarAt == nil ? "Add to Calendar" : "Add to Calendar again"),
                                  systemImage: "calendar.badge.plus").font(.headline)
                        }
                        Spacer()
                    }
                }
                .disabled(isAdding || trip.stops.isEmpty)
            } footer: {
                if trip.addedToCalendarAt != nil {
                    Text("Already in your calendar. If you change the plan, delete the old events in Calendar before adding again.")
                } else {
                    Text("Each place becomes an event with its address and a map pin. Times are local to \(cityName(trip)).")
                }
            }
        }
        .navigationTitle(cityName(trip))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                let list = SharedList(name: String(localized: "\(cityName(trip)) trip"), cityID: trip.cityID,
                                      placeIDs: trip.stops.sorted { ($0.day, $0.start) < ($1.day, $1.start) }.map(\.placeID))
                ShareLink(item: list.url, subject: Text(list.name))
                    .disabled(trip.stops.isEmpty)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Plan again", systemImage: "arrow.triangle.2.circlepath") { replan(trip) }
                    Button("Delete trip", systemImage: "trash", role: .destructive) { confirmDelete = true }
                } label: { Image(systemName: "ellipsis.circle") }
            }
        }
        .sheet(item: $editing) { stop in
            StopEditor(stop: stop, dayCount: trip.dayCount, title: places[stop.placeID]?.name ?? "") { updated in
                update(updated, in: trip)
            } onRemove: {
                remove(stop, from: trip)
            }
            .presentationDetents([.medium])
        }
        .alert(result ?? "", isPresented: .init(get: { result != nil }, set: { if !$0 { result = nil } })) {
            Button("OK", role: .cancel) {}
        }
        .confirmationDialog("Delete this trip?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete trip", role: .destructive) {
                trips.delete(trip)
                dismiss()
            }
        } message: {
            Text("Events already added to your calendar stay there.")
        }
    }

    private struct Pin: Identifiable {
        let id: UUID
        let label: String
        let place: Place
    }

    private func map(_ trip: Trip) -> some View {
        let stops = day.map { trip.stops(on: $0) } ?? trip.stops.sorted { ($0.day, $0.start) < ($1.day, $1.start) }
        let pins: [Pin] = stops.enumerated().compactMap { index, stop in
            guard let place = places[stop.placeID] else { return nil }
            return Pin(id: stop.id, label: day == nil ? "\(stop.day + 1)" : "\(index + 1)", place: place)
        }
        return Map {
            ForEach(pins) { pin in
                Annotation(pin.place.name, coordinate: pin.place.coordinates.clLocation) {
                    Text(pin.label)
                        .font(.caption.bold()).foregroundStyle(.white)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(Color.accentColor))
                }
            }
        }
        .id(day) // refit the camera when the day changes
    }

    private func visibleDays(_ trip: Trip) -> [Int] {
        day.map { [$0] } ?? Array(0..<trip.dayCount)
    }

    private func dayTitle(_ trip: Trip, _ d: Int) -> String {
        guard let date = trip.date(ofDay: d) else { return String(localized: "Day \(d + 1)") }
        return String(localized: "Day \(d + 1)") + " · " + date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }

    private func cityName(_ trip: Trip) -> String {
        catalog.city(id: trip.cityID)?.name ?? trip.cityID.capitalized
    }

    private func update(_ stop: Trip.Stop, in trip: Trip) {
        var trip = trip
        if let i = trip.stops.firstIndex(where: { $0.id == stop.id }) { trip.stops[i] = stop }
        trips.save(trip)
    }

    private func remove(_ stop: Trip.Stop, from trip: Trip) {
        var trip = trip
        trip.stops.removeAll { $0.id == stop.id }
        trips.save(trip)
    }

    private func replan(_ trip: Trip) {
        let chosen = trip.stops.compactMap { places[$0.placeID] }
        guard let first = trip.date(ofDay: 0) else { return }
        var fresh = TripPlanner.plan(places: chosen, cityID: trip.cityID, firstDay: first,
                                     dayCount: trip.dayCount, preferences: preferences.preferences)
        fresh.id = trip.id
        fresh.createdAt = trip.createdAt
        fresh.addedToCalendarAt = trip.addedToCalendarAt
        trips.save(fresh)
    }

    private func addToCalendar(_ trip: Trip) async {
        isAdding = true
        defer { isAdding = false }
        do {
            let count = try await TripCalendar.add(trip, places: places, city: catalog.city(id: trip.cityID))
            var updated = trip
            updated.addedToCalendarAt = .now
            trips.save(updated)
            result = String(localized: "Added \(count) events to your calendar.")
        } catch {
            result = error.localizedDescription
        }
    }
}

private struct StopRow: View {
    let stop: Trip.Stop
    let place: Place

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(stop.start.clockText)
                .font(.subheadline.monospacedDigit().weight(.semibold))
                .frame(width: 48, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(place.name).font(.body)
                Text([place.kindTitle, String(localized: "\(stop.duration) min")].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary)
                if stop.mayBeClosed {
                    Label("May be closed at this time", systemImage: "exclamationmark.triangle")
                        .font(.caption).foregroundStyle(.orange)
                }
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }
}

/// Change a stop's day, time or length, or take it out of the plan.
private struct StopEditor: View {
    @State var stop: Trip.Stop
    let dayCount: Int
    let title: String
    let onSave: (Trip.Stop) -> Void
    let onRemove: () -> Void
    @Environment(\.dismiss) private var dismiss

    private var time: Binding<Date> {
        Binding {
            Calendar.current.startOfDay(for: .now).addingTimeInterval(TimeInterval(stop.start * 60))
        } set: { date in
            let c = Calendar.current.dateComponents([.hour, .minute], from: date)
            stop.start = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            stop.mayBeClosed = false
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                if dayCount > 1 {
                    Picker("Day", selection: $stop.day) {
                        ForEach(0..<dayCount, id: \.self) { Text("Day \($0 + 1)").tag($0) }
                    }
                }
                DatePicker("Time", selection: time, displayedComponents: .hourAndMinute)
                Stepper("\(stop.duration) min", value: $stop.duration, in: 15...240, step: 15)
                Section {
                    Button("Remove from trip", role: .destructive) {
                        onRemove()
                        dismiss()
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        onSave(stop)
                        dismiss()
                    }
                }
            }
        }
    }
}

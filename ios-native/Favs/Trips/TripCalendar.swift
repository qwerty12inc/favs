import CoreLocation
import EventKit
import Foundation

/// Puts a trip into the user's calendar: one event per place, with a map pin.
/// Uses iOS 17 "add only" access: Favs can add events but can't read the calendar.
@MainActor
enum TripCalendar {
    enum Failure: LocalizedError {
        case denied
        var errorDescription: String? {
            String(localized: "Favs can't add events. Allow it in Settings › Privacy & Security › Calendars › Favs.")
        }
    }

    /// Returns the number of events added.
    static func add(_ trip: Trip, places: [String: Place], city: City?) async throws -> Int {
        let store = EKEventStore()
        guard try await store.requestWriteOnlyAccessToEvents() else { throw Failure.denied }
        guard let target = store.defaultCalendarForNewEvents else { throw Failure.denied }

        // Times in the plan are local to the city, which may differ from the phone's time zone.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = await timeZone(of: city) ?? .current

        var added = 0
        for stop in trip.stops {
            guard let place = places[stop.placeID],
                  let day = trip.date(ofDay: stop.day, calendar: calendar) else { continue }
            let event = PlaceCalendarEvent.make(for: place, in: store)
            event.calendar = target
            event.timeZone = calendar.timeZone
            event.startDate = day.addingTimeInterval(TimeInterval(stop.start * 60))
            event.endDate = event.startDate.addingTimeInterval(TimeInterval(stop.duration * 60))
            try store.save(event, span: .thisEvent, commit: false)
            added += 1
        }
        try store.commit()
        return added
    }

    private static func timeZone(of city: City?) async -> TimeZone? {
        guard let city else { return nil }
        let location = CLLocation(latitude: city.center.latitude, longitude: city.center.longitude)
        return try? await CLGeocoder().reverseGeocodeLocation(location).first?.timeZone
    }
}

import Foundation
import Observation

/// A plan of saved places spread over the days of a trip. Lives in Saved.
struct Trip: Codable, Identifiable, Hashable {
    struct Stop: Codable, Identifiable, Hashable {
        var id = UUID()
        var placeID: String
        /// Day of the trip, 0 = first day.
        var day: Int
        /// Start time, minutes from local midnight in the trip's city.
        var start: Int
        var duration: Int
        /// The place's opening hours say it may be closed at this time.
        var mayBeClosed = false
    }

    var id = UUID()
    var cityID: String
    /// First day, "yyyy-MM-dd" in the city's calendar.
    var firstDay: String
    var dayCount: Int
    var stops: [Stop]
    var createdAt = Date()
    /// When the plan was last added to the calendar.
    var addedToCalendarAt: Date?

    func stops(on day: Int) -> [Stop] {
        stops.filter { $0.day == day }.sorted { $0.start < $1.start }
    }

    func date(ofDay day: Int, calendar: Calendar = .current) -> Date? {
        guard let first = Self.dayFormatter(calendar).date(from: firstDay) else { return nil }
        return calendar.date(byAdding: .day, value: day, to: first)
    }

    static func dayString(_ date: Date, calendar: Calendar = .current) -> String {
        dayFormatter(calendar).string(from: date)
    }

    private static func dayFormatter(_ calendar: Calendar) -> DateFormatter {
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }
}

extension Int {
    /// Minutes from midnight as "09:30".
    var clockText: String { String(format: "%02d:%02d", (self / 60) % 24, self % 60) }
}

/// Trips are kept on this phone.
@MainActor
@Observable
final class TripsStore {
    private static let key = "trips.v1"
    private(set) var trips: [Trip]

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode([Trip].self, from: data) {
            trips = saved
        } else {
            trips = []
        }
    }

    func trip(id: UUID) -> Trip? { trips.first { $0.id == id } }

    func save(_ trip: Trip) {
        if let i = trips.firstIndex(where: { $0.id == trip.id }) {
            trips[i] = trip
        } else {
            trips.insert(trip, at: 0)
        }
        persist()
    }

    func delete(_ trip: Trip) {
        trips.removeAll { $0.id == trip.id }
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(trips) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }
}

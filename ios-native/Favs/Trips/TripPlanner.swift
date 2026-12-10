import Foundation
import CoreLocation

/// Spreads places over the days of a trip and gives each a time.
/// 1. Groups places that are close to each other into days (balanced, so every day gets its share).
/// 2. Inside a day: coffee in the morning, food at lunch and dinner, bars in the evening,
///    shifted for early birds and night owls.
/// 3. Moves a place later if walking from the previous one takes longer, and flags places
///    whose opening hours say they're closed.
enum TripPlanner {
    enum Slot: Int, Comparable {
        case morningCoffee, daytime, lunch, afternoonCoffee, dinner, evening
        static func < (a: Slot, b: Slot) -> Bool { a.rawValue < b.rawValue }
    }

    static func plan(places: [Place], cityID: String, firstDay: Date, dayCount: Int,
                     preferences: TravelPreferences, calendar: Calendar = .current) -> Trip {
        let days = max(1, dayCount)
        let groups = cluster(places, into: days)
        var stops: [Trip.Stop] = []
        for (day, group) in groups.enumerated() {
            let date = calendar.date(byAdding: .day, value: day, to: firstDay) ?? firstDay
            stops += schedule(group, day: day, date: date, preferences: preferences, calendar: calendar)
        }
        return Trip(cityID: cityID, firstDay: Trip.dayString(firstDay, calendar: calendar),
                    dayCount: days, stops: stops)
    }

    /// Re-times one day after the user moved places around.
    static func reschedule(_ trip: Trip, day: Int, places: [String: Place],
                           preferences: TravelPreferences, calendar: Calendar = .current) -> [Trip.Stop] {
        let group = trip.stops(on: day).compactMap { places[$0.placeID] }
        let date = trip.date(ofDay: day, calendar: calendar) ?? .now
        return schedule(group, day: day, date: date, preferences: preferences, calendar: calendar)
    }

    // MARK: Days

    /// Balanced grouping by distance: farthest-point seeds, then capacity-limited nearest assignment, a few rounds.
    static func cluster(_ places: [Place], into days: Int) -> [[Place]] {
        guard !places.isEmpty else { return Array(repeating: [], count: days) }
        guard days > 1 else { return [places] }
        let points = places.map { point($0) }
        let k = min(days, places.count)
        let capacity = Int((Double(places.count) / Double(k)).rounded(.up))

        var centers = [points[0]]
        while centers.count < k {
            let next = points.indices.max { a, b in
                nearest(points[a], centers) < nearest(points[b], centers)
            }!
            centers.append(points[next])
        }

        var assignment = Array(repeating: 0, count: places.count)
        for _ in 0..<6 {
            var pairs: [(place: Int, center: Int, d: Double)] = []
            for p in points.indices {
                for c in centers.indices { pairs.append((p, c, distance(points[p], centers[c]))) }
            }
            pairs.sort { $0.d < $1.d }
            var assigned = Array(repeating: false, count: places.count)
            var load = Array(repeating: 0, count: k)
            for pair in pairs where !assigned[pair.place] && load[pair.center] < capacity {
                assignment[pair.place] = pair.center
                assigned[pair.place] = true
                load[pair.center] += 1
            }
            for c in centers.indices {
                let members = points.indices.filter { assignment[$0] == c }.map { points[$0] }
                guard !members.isEmpty else { continue }
                centers[c] = (members.map(\.x).reduce(0, +) / Double(members.count),
                              members.map(\.y).reduce(0, +) / Double(members.count))
            }
        }

        var groups = Array(repeating: [Place](), count: days)
        for (i, place) in places.enumerated() { groups[assignment[i]].append(place) }
        // Biggest day first; empty days (fewer places than days) go last.
        return groups.sorted { $0.count > $1.count }
    }

    // MARK: Times

    static func slot(for place: Place, preferences: TravelPreferences, coffeeAlreadyPlanned: Bool) -> Slot {
        let text = ([place.category] + place.labels).joined(separator: " ").lowercased()
        // Roasters and coffee bars are sometimes typed as restaurants or bars in Google's data.
        let name = place.name.lowercased()
        if ["coffee", "roaster", "espresso", "café", "kaffee"].contains(where: name.contains) {
            return coffeeAlreadyPlanned ? .afternoonCoffee : .morningCoffee
        }
        switch place.kind {
        case "coffee_shop", "bakery":
            return coffeeAlreadyPlanned ? .afternoonCoffee : .morningCoffee
        case "cafe":
            return coffeeAlreadyPlanned ? .lunch : .morningCoffee
        case "restaurant":
            return .lunch
        case "bar":
            return .evening
        default:
            if text.contains("coffee") { return coffeeAlreadyPlanned ? .afternoonCoffee : .morningCoffee }
            return .daytime
        }
    }

    /// Target start time and how long to stay, minutes.
    static func target(_ slot: Slot, preferences: TravelPreferences) -> (start: Int, duration: Int) {
        let shift = preferences.dayShift
        switch slot {
        case .morningCoffee: return (preferences.dayStart.firstCoffee, 45)
        case .daytime: return (11 * 60 + shift, 90)
        case .lunch: return (13 * 60 + shift / 2, 75)
        case .afternoonCoffee: return (16 * 60 + shift / 2, 45)
        case .dinner: return (19 * 60 + 30 + shift / 2, 90)
        case .evening: return (21 * 60 + shift / 2, 90)
        }
    }

    static func schedule(_ places: [Place], day: Int, date: Date, preferences: TravelPreferences,
                         calendar: Calendar = .current) -> [Trip.Stop] {
        guard !places.isEmpty else { return [] }
        // Pick slots: the first coffee place opens the day, more coffee goes to the afternoon,
        // a second restaurant becomes dinner.
        var coffeePlanned = false
        var lunchPlanned = false
        var slotted: [(place: Place, slot: Slot)] = []
        let byKindOrder = places.sorted { order($0) < order($1) }
        for place in byKindOrder {
            var s = slot(for: place, preferences: preferences, coffeeAlreadyPlanned: coffeePlanned)
            if s == .morningCoffee { coffeePlanned = true }
            if s == .lunch {
                if lunchPlanned { s = .dinner } else { lunchPlanned = true }
            }
            slotted.append((place, s))
        }

        // Within the same slot, walk in a sensible order: nearest neighbour from the previous stop.
        slotted.sort { $0.slot < $1.slot }
        var ordered: [(place: Place, slot: Slot)] = []
        for slot in Set(slotted.map(\.slot)).sorted() {
            var pool = slotted.filter { $0.slot == slot }
            while !pool.isEmpty {
                let from = ordered.last.map { point($0.place) }
                let i = from.map { f in pool.indices.min { distance(point(pool[$0].place), f) < distance(point(pool[$1].place), f) }! } ?? 0
                ordered.append(pool.remove(at: i))
            }
        }

        let weekday = calendar.component(.weekday, from: date)
        var stops: [Trip.Stop] = []
        var free = 0 // earliest minute the next stop can start
        var previous: Place?
        for item in ordered {
            var (start, duration) = target(item.slot, preferences: preferences)
            if let previous {
                let travel = Int((meters(previous, item.place) / preferences.transport.metersPerMinute).rounded(.up)) + 5
                start = max(start, free + travel)
            }
            start = roundUp(start, to: 15)

            var mayBeClosed = false
            if let hours = item.place.openingHours, let intervals = PlaceMatcher.intervals(hours, weekday: weekday) {
                if let open = intervals.first(where: { start >= $0.0 && start + 30 <= $0.1 }) {
                    duration = min(duration, open.1 - start)
                } else if let later = intervals.first(where: { $0.0 > start && $0.0 < 23 * 60 }) {
                    start = roundUp(later.0, to: 15)
                } else {
                    mayBeClosed = true
                }
            }
            stops.append(Trip.Stop(placeID: item.place.id, day: day, start: start,
                                   duration: max(30, duration), mayBeClosed: mayBeClosed))
            free = start + max(30, duration)
            previous = item.place
        }
        return stops
    }

    // MARK: Geometry

    private typealias Point = (x: Double, y: Double)

    /// Rough flat projection in kilometers; fine inside one city.
    private static func point(_ place: Place) -> Point {
        let lat = place.coordinates.latitude
        return (place.coordinates.longitude * 111.32 * cos(lat * .pi / 180), lat * 110.57)
    }

    private static func distance(_ a: Point, _ b: Point) -> Double { hypot(a.x - b.x, a.y - b.y) }

    private static func nearest(_ p: Point, _ centers: [Point]) -> Double {
        centers.map { distance(p, $0) }.min() ?? 0
    }

    private static func meters(_ a: Place, _ b: Place) -> Double {
        // Streets aren't straight lines: add a third.
        distance(point(a), point(b)) * 1000 * 1.3
    }

    private static func order(_ place: Place) -> Int {
        switch place.kind {
        case "coffee_shop": 0
        case "bakery": 1
        case "cafe": 2
        case "restaurant": 3
        case "bar": 4
        default: 5
        }
    }

    private static func roundUp(_ minutes: Int, to step: Int) -> Int {
        (minutes + step - 1) / step * step
    }
}

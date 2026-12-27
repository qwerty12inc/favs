import Foundation
import Observation

/// What the user told Favs about how they travel. Asked once in Ask (or before the first trip),
/// editable in Profile. Kept on the device.
struct TravelPreferences: Codable, Equatable {
    enum DayStart: String, Codable, CaseIterable, Identifiable {
        case early, regular, late
        var id: String { rawValue }
        var title: String {
            switch self {
            case .early: String(localized: "Early bird")
            case .regular: String(localized: "Somewhere in between")
            case .late: String(localized: "Night owl")
            }
        }
        var subtitle: String {
            switch self {
            case .early: String(localized: "Coffee at 8:00")
            case .regular: String(localized: "Coffee at 9:30")
            case .late: String(localized: "Coffee at 11:00")
            }
        }
        /// First coffee of the day, minutes from midnight.
        var firstCoffee: Int {
            switch self {
            case .early: 8 * 60
            case .regular: 9 * 60 + 30
            case .late: 11 * 60
            }
        }
    }

    enum Pace: String, Codable, CaseIterable, Identifiable {
        case relaxed, balanced, packed
        var id: String { rawValue }
        var title: String {
            switch self {
            case .relaxed: String(localized: "Relaxed")
            case .balanced: String(localized: "Balanced")
            case .packed: String(localized: "Packed")
            }
        }
        var placesPerDay: Int {
            switch self {
            case .relaxed: 3
            case .balanced: 5
            case .packed: 7
            }
        }
    }

    enum Transport: String, Codable, CaseIterable, Identifiable {
        case walk, transit
        var id: String { rawValue }
        var title: String {
            switch self {
            case .walk: String(localized: "On foot")
            case .transit: String(localized: "On foot and public transport")
            }
        }
        /// Average door-to-door speed, meters per minute.
        var metersPerMinute: Double {
            switch self {
            case .walk: 75 // 4.5 km/h
            case .transit: 250 // 15 km/h with waiting
            }
        }
    }

    enum Interest: String, Codable, CaseIterable, Identifiable {
        case coffee, food, bars, culture, shopping
        var id: String { rawValue }
        var title: String {
            switch self {
            case .coffee: String(localized: "Coffee")
            case .food: String(localized: "Food")
            case .bars: String(localized: "Bars")
            case .culture: String(localized: "Museums and galleries")
            case .shopping: String(localized: "Shops")
            }
        }
    }

    enum Diet: String, Codable, CaseIterable, Identifiable {
        case none, vegetarian, vegan
        var id: String { rawValue }
        var title: String {
            switch self {
            case .none: String(localized: "No restrictions")
            case .vegetarian: String(localized: "Vegetarian")
            case .vegan: String(localized: "Vegan")
            }
        }
    }

    var dayStart: DayStart = .regular
    var pace: Pace = .balanced
    var transport: Transport = .walk
    var interests: Set<Interest> = [.coffee, .food]
    var diet: Diet = .none

    /// Minutes to shift the whole day compared to a "regular" person.
    var dayShift: Int { dayStart.firstCoffee - DayStart.regular.firstCoffee }
}

@MainActor
@Observable
final class PreferencesStore {
    private static let key = "travel.preferences"
    private static let answeredKey = "travel.preferences.answered"

    var preferences: TravelPreferences {
        didSet { save() }
    }
    /// False until the user has gone through the questions once.
    private(set) var isAnswered: Bool

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode(TravelPreferences.self, from: data) {
            preferences = saved
        } else {
            preferences = TravelPreferences()
        }
        isAnswered = UserDefaults.standard.bool(forKey: Self.answeredKey)
    }

    func markAnswered() {
        isAnswered = true
        UserDefaults.standard.set(true, forKey: Self.answeredKey)
    }

    private func save() {
        if let data = try? JSONEncoder().encode(preferences) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }
}

import Foundation
import CoreLocation

/// What the user asked for, in catalog terms. Filled by the language model when it is available,
/// otherwise by `PlaceIntent.guess(from:)`.
struct PlaceIntent: Equatable {
    enum Kind: String, CaseIterable { case any, coffee, cafe, restaurant, bakery, bar }
    enum Meal: String, CaseIterable { case none, breakfast, brunch, lunch, dinner }

    var kind: Kind = .any
    var meal: Meal = .none
    /// Dishes, cuisines or other words to look for, in English ("plov", "uzbek", "pastry").
    var keywords: [String] = []
    /// Catalog labels the user cares about ("Laptop Friendly", "Dog Friendly").
    var labels: [String] = []
    var openNow = false
    var nearby = false
}

struct ScoredPlace: Identifiable {
    let place: Place
    let score: Double
    let distance: CLLocationDistance?
    let openState: OpenState
    /// Keywords or labels from the intent that this place actually matched.
    let matched: [String]
    var id: String { place.id }
}

enum OpenState: Equatable {
    case unknown
    case open(closes: String)
    case closed(opens: String?)

    var isClosed: Bool { if case .closed = self { true } else { false } }
}

/// Picks candidates from the local catalog. Never invents places: everything the model later sees comes from here.
enum PlaceMatcher {
    static func rank(_ places: [Place], intent: PlaceIntent, here: CLLocation?, now: Date = .now,
                     limit: Int = 15) -> [ScoredPlace] {
        let scored = places.compactMap { score($0, intent: intent, here: here, now: now) }
        return Array(scored.sorted { $0.score > $1.score }.prefix(limit))
    }

    /// Places whose name the request mentions, nearest first. Generic words ("café", "coffee",
    /// "le") don't count, so "coffee near me" never matches by name.
    static func nameMatches(_ request: String, in places: [Place], here: CLLocation?,
                            now: Date = .now, limit: Int = 5) -> [ScoredPlace] {
        let query = normalizedWords(request)
        let wanted = query.filter { $0.count >= 4 && !genericWords.contains($0) }
        guard !wanted.isEmpty else { return [] }
        let found = places.filter { place in
            let name = Set(normalizedWords(place.name))
            return wanted.contains { word in name.contains(word) || name.contains { $0.hasPrefix(word) && word.count >= 5 } }
        }
        // A request that names many places at once is a topic ("pizza"), not a name.
        guard !found.isEmpty, found.count <= 8 else { return [] }
        return found.map { place in
            let distance = here.map {
                CLLocation(latitude: place.coordinates.latitude, longitude: place.coordinates.longitude).distance(from: $0)
            }
            return ScoredPlace(place: place, score: -(distance ?? 0), distance: distance,
                               openState: openState(place.openingHours, at: now), matched: [place.name])
        }
        .sorted { ($0.distance ?? 0) < ($1.distance ?? 0) }
        .prefix(limit).map { $0 }
    }

    private static func normalizedWords(_ text: String) -> [String] {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: nil)
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
    }

    private static let genericWords: Set<String> = [
        "cafe", "caffe", "coffee", "kaffee", "koffie", "kawiarnia", "shop", "store", "house", "roasters",
        "roastery", "bar", "bars", "restaurant", "bistro", "brasserie", "bakery", "boulangerie", "patisserie",
        "brunch", "breakfast", "lunch", "dinner", "wine", "cocktail", "cocktails", "museum", "musee", "museo",
        "hotel", "gallery", "galerie", "with", "near", "nearby", "open", "good", "best", "place", "places",
        "where", "what", "find", "today", "tonight", "here", "there", "some", "that", "this", "from", "into",
        "кофе", "кафе", "кофейня", "ресторан", "рядом", "открыто", "сейчас", "где", "найди", "место", "места",
        "specialty", "speciality", "filter", "espresso", "artisanal", "paris", "london", "berlin", "milan",
    ]

    /// True when at least one candidate matched a specific dish, cuisine or label the user asked for.
    static func hasSpecificMatch(_ candidates: [ScoredPlace]) -> Bool {
        candidates.contains { !$0.matched.isEmpty }
    }

    private static func score(_ place: Place, intent: PlaceIntent, here: CLLocation?, now: Date) -> ScoredPlace? {
        var score = 0.0
        var matched: [String] = []

        let kind = place.kind?.lowercased()
        switch intent.kind {
        case .any: break
        case .coffee:
            if kind == "coffee_shop" { score += 3 } else if kind == "cafe" || kind == nil { score += 1 }
        case .cafe:
            if kind == "cafe" || kind == "coffee_shop" || kind == "bakery" { score += 2 } else if kind == nil { score += 0.5 }
        case .restaurant:
            if kind == "restaurant" { score += 3 } else if kind == "cafe" { score += 0.5 } else if kind != nil { score -= 2 }
        case .bakery:
            if kind == "bakery" { score += 3 } else if kind == "cafe" { score += 1 }
        case .bar:
            if kind == "bar" { score += 3 } else if kind != nil { score -= 2 }
        }

        let haystack = ([place.name, place.description ?? ""] + place.labels + (place.cuisines ?? []))
            .joined(separator: " ").lowercased()
        for word in intent.keywords where !word.isEmpty {
            if haystack.contains(word.lowercased()) { score += 3; matched.append(word) }
        }
        let placeLabels = Set(place.labels.map { $0.lowercased() })
        for label in intent.labels where placeLabels.contains(label.lowercased()) {
            score += 2; matched.append(label)
        }

        let openState = Self.openState(place.openingHours, at: now)
        if intent.openNow {
            switch openState {
            case .closed: return nil
            case .open: score += 1
            case .unknown: score -= 0.5
            }
        }
        if let window = intent.meal.window, let hours = place.openingHours,
           !isOpen(hours, from: window.0, to: window.1, on: now) {
            score -= 3
        }
        if intent.meal == .breakfast || intent.meal == .brunch,
           placeLabels.contains("breakfast") { score += 1; matched.append("Breakfast") }
        if intent.meal == .lunch, placeLabels.contains("lunch") { score += 1; matched.append("Lunch") }

        var distance: CLLocationDistance?
        if let here {
            let d = CLLocation(latitude: place.coordinates.latitude, longitude: place.coordinates.longitude).distance(from: here)
            distance = d
            // Closer is better; matters more when the user said "nearby" or "now".
            let weight = (intent.nearby || intent.openNow) ? 1.0 : 0.3
            score -= weight * min(d / 1000, 10)
        }
        return ScoredPlace(place: place, score: score, distance: distance, openState: openState, matched: matched)
    }

    // MARK: Opening hours ("Monday: 08:00-18:00", "Monday: Closed", "Monday: 08:00-12:00, 14:00-18:00")

    private static let weekdays = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

    /// A line of the catalog's hours in the app's language: "Monday: Closed" → "Понедельник: Закрыто".
    static func localizedHours(_ line: String) -> String {
        guard let index = weekdays.firstIndex(where: { line.hasPrefix($0) }) else { return line }
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: Bundle.main.preferredLocalizations.first ?? "en")
        let day = calendar.standaloneWeekdaySymbols[index]
        let hours = line.dropFirst(weekdays[index].count)
            .replacingOccurrences(of: "Open 24 hours", with: String(localized: "24 hours"), options: .caseInsensitive)
            .replacingOccurrences(of: "Closed", with: String(localized: "Closed"), options: .caseInsensitive)
        return day.prefix(1).uppercased() + day.dropFirst() + hours
    }

    /// Intervals for a weekday in minutes from midnight; the end can pass 24:00. Nil if the day isn't listed.
    static func intervals(_ hours: [String], weekday: Int) -> [(Int, Int)]? {
        let name = weekdays[(weekday - 1) % 7]
        guard let line = hours.first(where: { $0.hasPrefix(name) }),
              let value = line.split(separator: ":", maxSplits: 1).last?.trimmingCharacters(in: .whitespaces)
        else { return nil }
        if value.lowercased().contains("closed") { return [] }
        if value.lowercased().contains("24 hours") { return [(0, 24 * 60)] }
        return value.split(separator: ",").compactMap { part in
            let bounds = part.split(separator: "-").map { $0.trimmingCharacters(in: .whitespaces) }
            guard bounds.count == 2, let open = minutes(bounds[0]), var close = minutes(bounds[1]) else { return nil }
            if close <= open { close += 24 * 60 }
            return (open, close)
        }
    }

    static func openState(_ hours: [String]?, at date: Date, calendar: Calendar = .current) -> OpenState {
        guard let hours, !hours.isEmpty else { return .unknown }
        let weekday = calendar.component(.weekday, from: date)
        let now = calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
        // Late-night hours that started yesterday.
        let yesterday = weekday == 1 ? 7 : weekday - 1
        if let prev = intervals(hours, weekday: yesterday),
           let i = prev.first(where: { $0.1 > 24 * 60 && now < $0.1 - 24 * 60 }) {
            return .open(closes: clock(i.1))
        }
        guard let today = intervals(hours, weekday: weekday) else { return .unknown }
        if let i = today.first(where: { now >= $0.0 && now < $0.1 }) { return .open(closes: clock(i.1)) }
        return .closed(opens: today.first(where: { $0.0 > now }).map { clock($0.0) })
    }

    /// Whether the place is open the whole time from `from` to `to` (minutes from midnight; `to` may be
    /// past midnight) on a weekday (1 = Sunday). Unknown hours count as not open.
    static func isOpen(_ hours: [String]?, weekday: Int, from: Int, to: Int) -> Bool {
        guard let hours, let day = intervals(hours, weekday: weekday) else { return false }
        let end = to <= from ? to + 24 * 60 : to
        return day.contains { $0.0 <= from && $0.1 >= end }
    }

    /// Whether the place is open for most of a time window today (used for "dinner", "breakfast").
    private static func isOpen(_ hours: [String], from: Int, to: Int, on date: Date) -> Bool {
        let weekday = Calendar.current.component(.weekday, from: date)
        guard let today = intervals(hours, weekday: weekday) else { return true }
        return today.contains { $0.0 <= from + 30 && $0.1 >= to - 30 }
    }

    private static func minutes(_ text: String) -> Int? {
        let p = text.split(separator: ":").compactMap { Int($0) }
        guard p.count == 2 else { return nil }
        return p[0] * 60 + p[1]
    }

    private static func clock(_ minutes: Int) -> String {
        String(format: "%02d:%02d", (minutes / 60) % 24, minutes % 60)
    }
}

private extension PlaceIntent.Meal {
    /// Minutes from midnight when this meal usually happens.
    var window: (Int, Int)? {
        switch self {
        case .none: nil
        case .breakfast: (8 * 60, 10 * 60)
        case .brunch: (10 * 60, 13 * 60)
        case .lunch: (12 * 60, 14 * 60)
        case .dinner: (19 * 60, 21 * 60)
        }
    }
}

extension PlaceIntent {
    /// Keyword fallback for devices without Apple Intelligence. Understands simple English and Russian requests.
    static func guess(from text: String, knownLabels: [String]) -> PlaceIntent {
        let t = text.lowercased()
        func has(_ words: String...) -> Bool { words.contains { t.contains($0) } }
        var intent = PlaceIntent()
        if has("coffee", "espresso", "кофе", "кофейн", "эспрессо", "капучино") { intent.kind = .coffee }
        if has("bakery", "pastry", "croissant", "выпечк", "пекарн", "круассан") { intent.kind = .bakery }
        if has("restaurant", "ресторан", "dinner", "ужин", "поужинать") { intent.kind = .restaurant }
        if has("bar", "wine", "cocktail", "бар", "вино", "коктейл") { intent.kind = .bar }
        if has("breakfast", "завтрак", "позавтракать") { intent.meal = .breakfast }
        if has("brunch", "бранч") { intent.meal = .brunch }
        if has("lunch", "обед", "пообедать") { intent.meal = .lunch }
        if has("dinner", "ужин", "поужинать") { intent.meal = .dinner }
        if has("now", "open", "сейчас", "открыт") { intent.openNow = true }
        if has("near", "close by", "around", "рядом", "поблизости", "недалеко") { intent.nearby = true }
        let synonyms: [String: [String]] = [
            "Laptop Friendly": ["laptop", "work", "ноутбук", "поработать", "работать"],
            "Dog Friendly": ["dog", "собак"],
            "Free Wi-Fi": ["wifi", "wi-fi", "вайфай"],
            "Vegan Options": ["vegan", "веган"],
            "Kids Friendly": ["kids", "child", "дет", "ребен"],
            "Outdoor Seating": ["outdoor", "terrace", "террас", "на улице"],
            "Filter Coffee": ["filter", "фильтр"],
        ]
        intent.labels = knownLabels.filter { label in
            t.contains(label.lowercased()) || (synonyms[label] ?? []).contains { t.contains($0) }
        }
        return intent
    }
}

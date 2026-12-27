import Foundation
import CoreLocation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// One recommendation shown to the user.
struct Pick: Identifiable {
    let candidate: ScoredPlace
    /// Why this place fits, in the user's language. Nil when no language model was used.
    let reason: String?
    var id: String { candidate.id }
}

struct PickerAnswer {
    var intro: String?
    var picks: [Pick]
    /// True when the answer came from the on-device model, false for the keyword fallback.
    var usedModel: Bool
}

/// "Find me a place for dinner" → places from our catalog.
/// 1. The model turns the request into a `PlaceIntent` (or a keyword guess without a model).
/// 2. `PlaceMatcher` picks candidates from the catalog: city, distance, hours, labels.
/// 3. The model chooses the best few and says why. It only sees our candidates, so it cannot invent places.
@MainActor
enum PlacePicker {
    static var modelStatus: String? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) { return AppleModel.unavailableReason }
        #endif
        return String(localized: "Apple Intelligence isn't available on this device, so results are a simple keyword match.")
    }

    /// The first three candidates, one per name: a chain doesn't take up the whole list.
    fileprivate static func draftPicks(_ candidates: [ScoredPlace]) -> [Pick] {
        var names = Set<String>()
        return candidates.filter { names.insert($0.place.name).inserted }.prefix(3).map { Pick(candidate: $0, reason: nil) }
    }

    /// Loads the on-device model ahead of time (on opening Ask), so the first answer doesn't wait for it.
    static func prewarm() {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), AppleModel.unavailableReason == nil { AppleModel.prewarm() }
        #endif
    }

    /// `onDraft` gets the catalog's best candidates as soon as they're known, before the model
    /// has picked and explained them, so the screen isn't empty while it thinks.
    static func answer(_ request: String, places: [Place], cityName: String, here: CLLocation?,
                       onDraft: @escaping @MainActor (PickerAnswer) -> Void = { _ in }) async -> PickerAnswer {
        // Asked for a place by name ("Partisan"): show that place, not a general pick.
        let byName = PlaceMatcher.nameMatches(request, in: places, here: here)
        if !byName.isEmpty {
            return PickerAnswer(intro: nil, picks: byName.map { Pick(candidate: $0, reason: nil) }, usedModel: true)
        }
        let knownLabels = Array(Set(places.flatMap(\.labels))).sorted()
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), AppleModel.unavailableReason == nil {
            // Keyword matches right away; the model then refines them.
            let quick = PlaceMatcher.rank(places, intent: .guess(from: request, knownLabels: knownLabels), here: here, limit: 8)
            if !quick.isEmpty {
                onDraft(PickerAnswer(intro: nil, picks: draftPicks(quick), usedModel: true))
            }
            do {
                return try await AppleModel.answer(request, places: places, cityName: cityName,
                                                   here: here, knownLabels: knownLabels, onDraft: onDraft)
            } catch {
                // Unsupported language, guardrails, context size: fall back to keywords below.
                print("PlacePicker model error: \(error)")
            }
        }
        #endif
        let intent = PlaceIntent.guess(from: request, knownLabels: knownLabels)
        let candidates = PlaceMatcher.rank(places, intent: intent, here: here, limit: 5)
        return PickerAnswer(intro: nil, picks: candidates.map { Pick(candidate: $0, reason: nil) }, usedModel: false)
    }
}

#if canImport(FoundationModels)
@available(iOS 26.0, *)
@Generable
struct GeneratedIntent {
    @Guide(description: "Type of place the user wants.")
    var kind: Kind
    @Guide(description: "Meal the user mentioned, or none.")
    var meal: Meal
    @Guide(description: "Specific dishes, drinks or cuisines the user mentioned, translated to lowercase English, e.g. plov, uzbek, matcha, croissant. Empty if none.", .maximumCount(4))
    var keywords: [String]
    @Guide(description: "Features the user asked for. Use only exact values from the list in the prompt. Empty if none.", .maximumCount(4))
    var labels: [String]
    @Guide(description: "True if the user wants a place that is open right now.")
    var openNow: Bool
    @Guide(description: "True if the user wants something near them.")
    var nearby: Bool

    @Generable enum Kind: String { case any, coffee, cafe, restaurant, bakery, bar }
    @Generable enum Meal: String { case none, breakfast, brunch, lunch, dinner }
}

@available(iOS 26.0, *)
@Generable
struct GeneratedPicks {
    @Guide(description: "One short friendly sentence that answers the request, in the language of the user's request. If nothing matches what they asked for exactly, say so honestly.")
    var intro: String
    @Guide(description: "Best places for the request, best first. Only codes from the candidate list.", .maximumCount(3))
    var picks: [GeneratedPick]
}

@available(iOS 26.0, *)
@Generable
struct GeneratedPick {
    @Guide(description: "Candidate code, like P3.")
    var code: String
    @Guide(description: "Why this place fits, one short sentence, in the language of the user's request. Use only facts from the candidate list.")
    var reason: String
}

@available(iOS 26.0, *)
@MainActor
enum AppleModel {
    static var unavailableReason: String? {
        switch SystemLanguageModel.default.availability {
        case .available: return nil
        case .unavailable(.deviceNotEligible):
            return String(localized: "This device doesn't support Apple Intelligence, so results are a simple keyword match.")
        case .unavailable(.appleIntelligenceNotEnabled):
            return String(localized: "Turn on Apple Intelligence in Settings for smarter picks. For now, results are a simple keyword match.")
        case .unavailable(.modelNotReady):
            return String(localized: "Apple Intelligence is still getting ready. For now, results are a simple keyword match.")
        case .unavailable:
            return String(localized: "Apple Intelligence isn't available, so results are a simple keyword match.")
        }
    }

    private static let parserInstructions = """
        You turn a request for a place to go in a city into search filters for the Favs app. \
        The user may write in any language. Most places in the catalog are specialty coffee shops and cafes.
        """
    private static let chooserInstructions = """
        You are Favs, a friendly local guide. Recommend places only from the candidate list. \
        Never mention places that are not on the list and never make up facts. \
        Answer in the same language as the user's request.
        """
    /// Fresh sessions with the model already loaded; each answer takes them and leaves new ones.
    private static var readyParser: LanguageModelSession?
    private static var readyChooser: LanguageModelSession?

    static func prewarm() {
        if readyParser == nil {
            let s = LanguageModelSession(instructions: parserInstructions); s.prewarm(); readyParser = s
        }
        if readyChooser == nil {
            let s = LanguageModelSession(instructions: chooserInstructions); s.prewarm(); readyChooser = s
        }
    }

    private static func takeParser() -> LanguageModelSession {
        defer { readyParser = nil }
        return readyParser ?? LanguageModelSession(instructions: parserInstructions)
    }

    private static func takeChooser() -> LanguageModelSession {
        defer { readyChooser = nil }
        return readyChooser ?? LanguageModelSession(instructions: chooserInstructions)
    }

    static func answer(_ request: String, places: [Place], cityName: String, here: CLLocation?,
                       knownLabels: [String], onDraft: @MainActor (PickerAnswer) -> Void) async throws -> PickerAnswer {
        let now = Date.now
        let time = now.formatted(.dateTime.weekday(.wide).hour().minute())
        defer { prewarm() } // ready for the next question

        // Step 1: understand the request.
        let parser = takeParser()
        let parsed = try await parser.respond(to: """
            Request: \(request)
            City: \(cityName). It is \(time) now.
            Allowed features: \(knownLabels.joined(separator: ", ")).
            """, generating: GeneratedIntent.self).content

        var intent = PlaceIntent()
        intent.kind = PlaceIntent.Kind(rawValue: parsed.kind.rawValue) ?? .any
        intent.meal = PlaceIntent.Meal(rawValue: parsed.meal.rawValue) ?? .none
        intent.keywords = parsed.keywords
        intent.labels = parsed.labels.filter(knownLabels.contains)
        intent.openNow = parsed.openNow
        intent.nearby = parsed.nearby

        // Step 2: candidates from the catalog only.
        // Fewer, shorter candidates: the model reads all of them before it writes a word.
        let candidates = PlaceMatcher.rank(places, intent: intent, here: here, now: now, limit: 8)
        guard !candidates.isEmpty else { return PickerAnswer(intro: nil, picks: [], usedModel: true) }
        onDraft(PickerAnswer(intro: nil, picks: PlacePicker.draftPicks(candidates), usedModel: true))

        // Step 3: choose and explain.
        let list = candidates.enumerated().map { i, c in describe(c, code: "P\(i + 1)") }.joined(separator: "\n")
        let wanted = (intent.keywords + intent.labels).joined(separator: ", ")
        let exact = PlaceMatcher.hasSpecificMatch(candidates)
        let chooser = takeChooser()
        let result = try await chooser.respond(to: """
            Request: \(request)
            It is \(time) now in \(cityName).
            \(wanted.isEmpty || exact ? "" : "No candidate matches \(wanted) exactly; say so and suggest the closest options.")
            Candidates:
            \(list)
            """, generating: GeneratedPicks.self).content

        var seen = Set<String>()
        let picks: [Pick] = result.picks.compactMap { pick in
            let code = pick.code.trimmingCharacters(in: .whitespaces).uppercased()
            guard let n = Int(code.dropFirst()), code.hasPrefix("P"), candidates.indices.contains(n - 1),
                  seen.insert(code).inserted else { return nil }
            return Pick(candidate: candidates[n - 1], reason: pick.reason)
        }
        if picks.isEmpty {
            return PickerAnswer(intro: result.intro,
                                picks: candidates.prefix(3).map { Pick(candidate: $0, reason: nil) }, usedModel: true)
        }
        return PickerAnswer(intro: result.intro, picks: picks, usedModel: true)
    }

    private static func describe(_ c: ScoredPlace, code: String) -> String {
        var parts = [code, c.place.name]
        if let kind = c.place.kind { parts.append(kind.replacingOccurrences(of: "_", with: " ")) }
        if let cuisines = c.place.cuisines, !cuisines.isEmpty { parts.append("cuisine: " + cuisines.joined(separator: ", ")) }
        if !c.place.labels.isEmpty { parts.append(c.place.labels.prefix(5).joined(separator: ", ")) }
        if let d = c.distance { parts.append(d < 1000 ? "\(Int(d / 50) * 50) m away" : String(format: "%.1f km away", d / 1000)) }
        switch c.openState {
        case .open(let closes): parts.append("open now until \(closes)")
        case .closed(let opens): parts.append(opens.map { "closed now, opens at \($0)" } ?? "closed today")
        case .unknown: break
        }
        if let text = c.place.description, !text.isEmpty { parts.append(String(text.prefix(110))) }
        return parts.joined(separator: " | ")
    }
}
#endif

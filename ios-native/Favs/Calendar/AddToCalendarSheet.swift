import SwiftUI
import EventKit
import EventKitUI
import CoreLocation

/// Builds a calendar event for a place: title, time guess, address with a map pin, notes with links.
enum PlaceCalendarEvent {
    static func make(for place: Place, in store: EKEventStore, on day: Date = Date()) -> EKEvent {
        let event = EKEvent(eventStore: store)
        event.title = place.name

        let (hour, minutes) = suggestedSlot(for: place)
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: day)) ?? day
        let start = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: tomorrow) ?? tomorrow
        event.startDate = start
        event.endDate = start.addingTimeInterval(TimeInterval(minutes * 60))

        let location = EKStructuredLocation(title: locationTitle(for: place))
        location.geoLocation = CLLocation(latitude: place.coordinates.latitude,
                                          longitude: place.coordinates.longitude)
        event.structuredLocation = location
        event.location = locationTitle(for: place)

        event.url = place.googleMapsURL ?? place.website
        event.notes = notes(for: place)
        return event
    }

    /// A sensible default time by kind of place; the user changes it in the editor.
    static func suggestedSlot(for place: Place) -> (hour: Int, minutes: Int) {
        switch place.kind {
        case "coffee_shop", "cafe", "bakery": return (10, 60)
        case "restaurant": return (13, 90)
        case "bar": return (19, 90)
        default: break
        }
        let text = ([place.category] + place.labels).joined(separator: " ").lowercased()
        if text.contains("museum") || text.contains("gallery") || text.contains("exhibition") { return (14, 120) }
        if text.contains("coffee") || text.contains("breakfast") { return (10, 60) }
        return (11, 90)
    }

    private static func locationTitle(for place: Place) -> String {
        if let address = place.address, !address.isEmpty { return "\(place.name), \(address)" }
        return place.name
    }

    private static func notes(for place: Place) -> String {
        var lines: [String] = []
        if let text = place.description, !text.isEmpty { lines.append(text) }
        if !place.labels.isEmpty { lines.append(place.localizedLabels.joined(separator: " · ")) }
        if let url = place.googleMapsURL { lines.append("Google Maps: \(url.absoluteString)") }
        if let url = place.instagramURL { lines.append("Instagram: \(url.absoluteString)") }
        if let url = place.website { lines.append(String(localized: "Website: \(url.absoluteString)")) }
        lines.append(String(localized: "Saved with Favs"))
        return lines.joined(separator: "\n\n")
    }
}

/// System "New Event" sheet. Since iOS 17 it runs out of process and needs no calendar permission.
struct AddToCalendarSheet: UIViewControllerRepresentable {
    let place: Place
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator { Coordinator(dismiss: dismiss) }

    func makeUIViewController(context: Context) -> EKEventEditViewController {
        let store = EKEventStore()
        let controller = EKEventEditViewController()
        controller.eventStore = store
        controller.event = PlaceCalendarEvent.make(for: place, in: store)
        controller.editViewDelegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: EKEventEditViewController, context: Context) {}

    final class Coordinator: NSObject, EKEventEditViewDelegate {
        let dismiss: DismissAction
        init(dismiss: DismissAction) { self.dismiss = dismiss }

        func eventEditViewController(_ controller: EKEventEditViewController,
                                     didCompleteWith action: EKEventEditViewAction) {
            dismiss()
        }
    }
}

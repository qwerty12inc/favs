import SwiftUI
import MapKit

struct PlaceDetailView: View {
    let place: Place
    @Environment(CatalogStore.self) private var catalog
    @Environment(FavoritesStore.self) private var favorites
    @Environment(\.openURL) private var openURL
    @State private var showsCalendar = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                photos
                VStack(alignment: .leading, spacing: 6) {
                    Text(place.name).font(.title.bold())
                    let subtitle = [place.kindTitle].compactMap { $0 } + (place.cuisines ?? []) + place.labels
                    if !subtitle.isEmpty {
                        Text(subtitle.joined(separator: " · "))
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    let badges = (place.badges ?? []).filter { !$0.source.isEmpty }
                    if !badges.isEmpty {
                        HStack(spacing: 6) {
                            ForEach(badges, id: \.self) { b in
                                Label(b.title, systemImage: "rosette")
                                    .font(.caption.weight(.medium))
                                    .padding(.horizontal, 10).padding(.vertical, 5)
                                    .background(Capsule().fill(Color(.secondarySystemBackground)))
                            }
                        }
                    }
                }
                if let text = place.description, !text.isEmpty {
                    Text(text).font(.body)
                }
                actions
                exhibitions
                if let address = place.address, !address.isEmpty {
                    Label(address, systemImage: "mappin.and.ellipse").font(.subheadline)
                }
                if let hours = place.openingHours, !hours.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("Opening hours", systemImage: "clock").font(.subheadline.weight(.semibold))
                        ForEach(hours, id: \.self) { Text($0).font(.caption).foregroundStyle(.secondary) }
                    }
                }
            }
            .padding()
        }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showsCalendar) {
            AddToCalendarSheet(place: place).ignoresSafeArea()
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { favorites.toggle(place) } label: {
                    Image(systemName: favorites.contains(place) ? "heart.fill" : "heart")
                }
                .accessibilityLabel(favorites.contains(place) ? "Remove from saved" : "Save")
            }
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: shareText)
            }
        }
    }

    /// "Now on": exhibitions running now and starting within two months, from the weekly feed.
    @ViewBuilder private var exhibitions: some View {
        let items = catalog.exhibitions(for: place.id)
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Label("Now on", systemImage: "sparkles.rectangle.stack").font(.subheadline.weight(.semibold))
                ForEach(items) { e in
                    let row = VStack(alignment: .leading, spacing: 2) {
                        Text(e.displayTitle).font(.subheadline.weight(.medium)).multilineTextAlignment(.leading)
                        HStack(spacing: 4) {
                            Text(e.isUpcoming(.now) ? "Coming · \(e.dates)" : e.dates)
                            if let note = e.venueNote, !note.isEmpty { Text("· \(note)") }
                        }
                        .font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if let url = e.url {
                        Link(destination: url) {
                            HStack { row; Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(.tertiary) }
                        }
                        .foregroundStyle(.primary)
                    } else {
                        row
                    }
                }
            }
        }
    }

    @ViewBuilder private var photos: some View {
        let urls = place.photos ?? []
        if urls.isEmpty {
            EmptyView()
        } else {
            TabView {
                ForEach(urls, id: \.self) { RemoteImage(url: $0) }
            }
            .tabViewStyle(.page)
            .frame(height: 260)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    private var actions: some View {
        HStack(spacing: 10) {
            ActionButton(title: "Route", icon: "arrow.triangle.turn.up.right.diamond") { openRoute() }
            ActionButton(title: "Calendar", icon: "calendar.badge.plus") { showsCalendar = true }
            if let site = place.website {
                ActionButton(title: "Website", icon: "safari") { openURL(site) }
            }
            if let insta = place.instagramURL {
                ActionButton(title: "Instagram", icon: "camera") { openURL(insta) }
            }
        }
    }

    private var shareText: String {
        var text = "\(place.name) on Favs"
        if let url = place.googleMapsURL { text += "\n\(url.absoluteString)" }
        return text
    }

    private func openRoute() {
        if let url = place.googleMapsURL {
            openURL(url)
            return
        }
        let item = MKMapItem(placemark: MKPlacemark(coordinate: place.coordinates.clLocation))
        item.name = place.name
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
    }
}

struct ActionButton: View {
    let title: String
    let icon: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.title3)
                Text(title).font(.caption)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemBackground)))
        }
        .buttonStyle(.plain)
    }
}

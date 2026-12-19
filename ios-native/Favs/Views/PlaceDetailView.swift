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
                VStack(alignment: .leading, spacing: 8) {
                    let badges = (place.badges ?? []).filter { !$0.source.isEmpty }
                    if !badges.isEmpty {
                        HStack(spacing: 6) {
                            ForEach(badges, id: \.self) { FavsBadge(title: $0.title, tone: .sun) }
                        }
                    }
                    Text(place.name).font(.title.bold()).foregroundStyle(Color.favsTextPrimary)
                    if let rating = place.ratingText {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Image(systemName: "star.fill").font(.footnote).foregroundStyle(Color.favsAccent)
                            Text(rating).font(.subheadline.weight(.semibold)).foregroundStyle(Color.favsTextPrimary)
                            Text([place.ratingCountText, "Google Maps"].compactMap { $0 }.joined(separator: " · "))
                                .font(.subheadline).foregroundStyle(Color.favsTextSecondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    let subtitle = [place.kindTitle].compactMap { $0 } + (place.cuisines ?? []) + place.labels
                    if !subtitle.isEmpty {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Circle().fill(PlaceCategory.color(place.category)).frame(width: 8, height: 8)
                            Text(subtitle.joined(separator: " · "))
                                .font(.subheadline).foregroundStyle(Color.favsTextSecondary)
                        }
                    }
                }
                actions
                if let text = place.description, !text.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("WHY GO").font(.caption2.weight(.semibold)).foregroundStyle(Color.favsAccent)
                        Text(text).font(.callout).foregroundStyle(Color.favsTextPrimary)
                    }
                    .padding(Spacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.favsAccentSoft, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
                }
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
        .background(Color.favsCanvas)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showsCalendar) {
            AddToCalendarSheet(place: place).ignoresSafeArea()
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { favorites.toggle(place) } label: {
                    Image(systemName: favorites.contains(place) ? "bookmark.fill" : "bookmark")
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
            .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        }
    }

    /// Capsule buttons: the route is the main action, the rest are tinted. Scrolls if they don't fit.
    private var actions: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button { openRoute() } label: { Label("Route", systemImage: "arrow.triangle.turn.up.right.diamond.fill") }
                    .buttonStyle(.favsPrimary)
                Button { showsCalendar = true } label: { Label("Calendar", systemImage: "calendar.badge.plus") }
                    .buttonStyle(.favsTinted)
                if let insta = place.instagramURL {
                    Button { openURL(insta) } label: { Label("Instagram", systemImage: "camera") }
                        .buttonStyle(.favsTinted)
                }
                if let site = place.website {
                    Button { openURL(site) } label: { Label("Website", systemImage: "safari") }
                        .buttonStyle(.favsTinted)
                }
            }
        }
        .scrollClipDisabled()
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

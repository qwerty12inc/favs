import SwiftUI
import MapKit
import CoreLocation

/// Place card per Figma "04 Место": full-bleed photo with glass buttons, badges and name,
/// actions, "Why go", an info group (hours, address, ask) and the guides the place is in.
struct PlaceDetailView: View {
    let place: Place
    /// Set when the page is a panel beside the map (iPad): its first button closes the panel.
    var onClose: (() -> Void)?
    @Environment(CatalogStore.self) private var catalog
    @Environment(FavoritesStore.self) private var favorites
    @Environment(VisitsStore.self) private var visits
    @Environment(PhotoVisitsStore.self) private var photoVisits
    @Environment(LocationProvider.self) private var location
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @AppStorage("root.tab") private var tab = "explore"
    @AppStorage("ask.prefill") private var askPrefill = ""
    @State private var showsCalendar = false
    @State private var showsHours = false
    @State private var google: GooglePlaceDetails.Info?
    private var googlePhotos: [GooglePlaceDetails.Photo] { google?.photos ?? [] }
    @State private var photoIndex = 0
    /// The place's own Instagram account from the daily feed (design 04a, variant A).
    @State private var instagram: InstagramFeed.Account?

    @State private var width = FavsWidth.initial
    private var isWide: Bool { onClose == nil && width >= FavsWidth.twoColumns }
    private var heroHeight: CGFloat { onClose == nil ? 380 : 260 }

    var body: some View {
        Group {
            if isWide { columns } else { page }
        }
        .readsWidth($width)
        .background(Color.favsCanvas)
        .favsDetailBar(systemBar: isWide) {
            ShareLink(item: shareText) { Image(systemName: "square.and.arrow.up") }
                .accessibilityLabel("Share")
            Button { favorites.toggle(place) } label: {
                Image(systemName: favorites.contains(place) ? "bookmark.fill" : "bookmark")
            }
            .accessibilityLabel(favorites.contains(place) ? "Remove from saved" : "Save")
        }
        .task(id: place.id) { await loadGoogle() }
        .task(id: place.id) { instagram = await InstagramFeed.account(for: place.id) }
        .sheet(isPresented: $showsCalendar) {
            AddToCalendarSheet(place: place).ignoresSafeArea()
        }
    }

    /// iPhone and the panel beside the map: one column under the photo.
    private var page: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                hero
                details
            }
            .padding(.bottom, onClose == nil ? 120 : Spacing.xl)
        }
        .ignoresSafeArea(edges: onClose == nil ? .top : [])
        .overlay(alignment: .top) {
            if onClose == nil { navButtons.clearsWindowControls() } else { navButtons.padding(.top, Spacing.xs) }
        }
    }

    /// iPad (design iPad 05): the photo fills the left side, everything else scrolls on the right.
    private var columns: some View {
        HStack(spacing: 0) {
            photos
                .overlay(alignment: .bottomLeading) {
                    photoCredit
                        .padding(.horizontal, Spacing.xs).padding(.vertical, Spacing.xxs)
                        .background(.regularMaterial, in: Capsule())
                        .padding(Spacing.md)
                        .opacity(hasPhotoCredit ? 1 : 0)
                }
                .frame(width: width * 0.46)
                .ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.lg) { details }
                    .padding(.horizontal, Spacing.md)
                    .padding(.top, Spacing.md)
                    .padding(.bottom, Spacing.xxxl)
            }
        }
    }

    @ViewBuilder private var details: some View {
        head.padding(.horizontal, Spacing.md)
        actions
        why.padding(.horizontal, Spacing.md)
        if let match = photoVisits.match(for: place) {
            PhotoVisitsBlock(place: place, match: match).padding(.horizontal, Spacing.md)
        }
        CommunityPhotosBlock(place: place).padding(.horizontal, Spacing.md)
        if let instagram {
            InstagramBlock(account: instagram).padding(.horizontal, Spacing.md)
                // A single post would otherwise fill the whole right side of an iPad.
                .frame(maxWidth: isWide ? 480 : nil, alignment: .leading)
        }
        exhibitions.padding(.horizontal, Spacing.md)
        info.padding(.horizontal, Spacing.md)
        inGuides
    }

    // MARK: Photo

    /// Glass back / share / bookmark buttons floating over the photo.
    private var navButtons: some View {
        HStack {
            if let onClose {
                FavsIconButton(systemImage: "xmark", label: "Close", action: onClose)
            } else {
                FavsIconButton(systemImage: "chevron.left", label: "Back") { dismiss() }
            }
            Spacer()
            HStack(spacing: Spacing.xs) {
                ShareLink(item: shareText) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Color.favsTextPrimary)
                        .frame(width: 44, height: 44)
                }
                .favsGlass(in: Circle())
                .accessibilityLabel("Share")
                FavsIconButton(systemImage: favorites.contains(place) ? "bookmark.fill" : "bookmark",
                               label: favorites.contains(place) ? "Remove from saved" : "Save") {
                    favorites.toggle(place)
                }
            }
        }
        .padding(.horizontal, Spacing.md)
        .padding(.top, Spacing.xxs)
    }

    private var photoItems: [(URL, GooglePlaceDetails.Photo?)] {
        let own = place.photos ?? []
        if !own.isEmpty { return own.map { ($0, nil) } }
        return googlePhotos.map { ($0.url, $0) }
    }

    /// Full-bleed photo pager; a warm gradient when the place has no photo.
    private var hero: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            photos.frame(height: heroHeight).clipped()
            photoCredit.padding(.horizontal, Spacing.md)
        }
    }

    private var photos: some View {
        let items = photoItems
        return ZStack(alignment: .bottom) {
            LinearGradient(colors: [Color(red: 0.96, green: 0.83, blue: 0.62), Color(red: 0.62, green: 0.38, blue: 0.22)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            if !items.isEmpty {
                TabView(selection: $photoIndex) {
                    ForEach(Array(items.enumerated()), id: \.offset) { i, item in
                        // The photo is an overlay, so its own size never widens the page.
                        Color.clear
                            .overlay { RemoteImage(url: item.0) }
                            .clipped()
                            .ignoresSafeArea(edges: isWide ? .all : [])
                            .tag(i)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: items.count > 1 ? .always : .never))
                // The pager keeps to the safe area on its own; on iPad the photo runs under the bar.
                .ignoresSafeArea(edges: isWide ? .all : [])
            }
        }
    }

    private var hasPhotoCredit: Bool {
        (place.photos ?? []).isEmpty ? !googlePhotos.isEmpty : !(place.photoCredit ?? "").isEmpty
    }

    @ViewBuilder private var photoCredit: some View {
        if !(place.photos ?? []).isEmpty {
            if let credit = place.photoCredit, !credit.isEmpty {
                Text("Photo: \(credit)").font(.caption2).foregroundStyle(Color.favsTextTertiary).lineLimit(2)
            }
        } else if !googlePhotos.isEmpty {
            googleAttribution
        }
    }

    // MARK: Head

    private var openState: OpenState { PlaceMatcher.openState(place.openingHours, at: .now) }

    private var head: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            let badges = (place.badges ?? []).filter { !$0.source.isEmpty }
            if !badges.isEmpty || openState != .unknown {
                HStack(spacing: 6) {
                    ForEach(badges, id: \.self) { FavsBadge(title: $0.title, tone: .sun) }
                    switch openState {
                    case .open(let closes): FavsBadge(title: String(localized: "Open until \(closes)"), tone: .ink)
                    case .closed(let opens):
                        FavsBadge(title: opens.map { String(localized: "Closed · opens \($0)") } ?? String(localized: "Closed today"),
                                  tone: .accent)
                    case .unknown: EmptyView()
                    }
                }
            }
            Text(place.name).font(.title.bold()).foregroundStyle(Color.favsTextPrimary)
            if !subtitle.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Circle().fill(PlaceCategory.color(place.category)).frame(width: 8, height: 8)
                    Text(subtitle).font(.subheadline).foregroundStyle(Color.favsTextSecondary)
                }
            }
            rating
        }
    }

    /// "Specialty coffee · Brunch · 350 m".
    private var subtitle: String {
        var parts = [place.kindTitle].compactMap { $0 } + (place.cuisines ?? [])
        if parts.isEmpty { parts = Array(place.localizedLabels.prefix(2)) }
        if let d = distanceText { parts.append(d) }
        return parts.joined(separator: " · ")
    }

    private var distanceText: String? {
        guard let here = location.location else { return nil }
        let meters = CLLocation(latitude: place.coordinates.latitude, longitude: place.coordinates.longitude).distance(from: here)
        guard meters < 50_000 else { return nil }
        return Measurement(value: meters, unit: UnitLength.meters).formatted(.measurement(width: .abbreviated, usage: .road))
    }

    // MARK: Why go

    /// The guide this place is in that has an author: their words carry the "from locals" promise.
    private var guideWithAuthor: Guide? {
        catalog.guides.first { $0.placeIDs.contains(place.id) && $0.author != nil }
    }

    @ViewBuilder private var why: some View {
        if let text = place.description, !text.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("WHY GO").font(.caption2.weight(.semibold)).foregroundStyle(Color.favsAccent)
                Text(text).font(.callout).foregroundStyle(Color.favsTextPrimary)
                if let guide = guideWithAuthor, let author = guide.author {
                    HStack(spacing: 10) {
                        Circle()
                            .fill(LinearGradient(colors: [.favsSun, .favsAccent], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 36, height: 36)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(author).font(.subheadline.weight(.semibold)).foregroundStyle(Color.favsTextPrimary)
                            Text("Author of “\(guide.title)”").font(.footnote).foregroundStyle(Color.favsTextSecondary)
                        }
                    }
                }
            }
            .padding(Spacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.favsAccentSoft, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        }
    }

    // MARK: Info

    /// Today's hours, e.g. "08:00–21:00", "Closed" or nil when unknown.
    private var todayHours: String? {
        guard let hours = place.openingHours else { return nil }
        let weekday = Calendar.current.component(.weekday, from: .now)
        guard let today = PlaceMatcher.intervals(hours, weekday: weekday) else { return nil }
        if today.isEmpty { return String(localized: "Closed") }
        return today.map { "\(Self.clock($0.0))–\(Self.clock($0.1))" }.joined(separator: ", ")
    }

    private static func clock(_ m: Int) -> String { String(format: "%02d:%02d", (m / 60) % 24, m % 60) }

    private var info: some View {
        FavsListGroup {
            if let today = todayHours {
                Button { withAnimation { showsHours.toggle() } } label: {
                    FavsListRow(systemImage: "calendar", iconColor: .favsTextPrimary, title: "Hours", value: today)
                }
                .buttonStyle(.plain)
                if showsHours, let hours = place.openingHours {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(hours, id: \.self) { Text(PlaceMatcher.localizedHours($0)).font(.footnote).foregroundStyle(Color.favsTextSecondary) }
                    }
                    .padding(.leading, 52).padding(.trailing, Spacing.md).padding(.bottom, Spacing.sm)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                FavsListDivider()
            }
            if let address = place.address, !address.isEmpty {
                Button { openRoute() } label: {
                    FavsListRow(systemImage: "mappin.and.ellipse", title: "Address", value: address)
                }
                .buttonStyle(.plain)
                FavsListDivider()
            }
            if let site = place.website {
                Button { openURL(site) } label: {
                    FavsListRow(systemImage: "safari", iconColor: .favsTextPrimary, title: "Website", value: site.host())
                }
                .buttonStyle(.plain)
                FavsListDivider()
            }
            Button {
                askPrefill = String(localized: "Tell me about \(place.name)")
                tab = "ask"
            } label: {
                FavsListRow(systemImage: "sparkles", title: "Ask about this place")
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: In guides

    @ViewBuilder private var inGuides: some View {
        let guides = catalog.guides.filter { $0.placeIDs.contains(place.id) }
        if !guides.isEmpty {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                FavsSectionHeader(title: String(localized: "In guides")).padding(.horizontal, Spacing.md)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Spacing.xs) {
                        ForEach(guides) { guide in
                            NavigationLink { GuideDetailView(guide: guide) } label: {
                                GuideTile(title: guide.title, tone: GuideCover.tone(for: guide.id), photo: guide.coverURL)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, Spacing.md)
                }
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
                            Text(e.isUpcoming(.now) ? String(localized: "Coming · \(e.dates)") : e.dates)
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

    /// Google requires the photo's author and Google itself to be credited next to the photo.
    @ViewBuilder private var googleAttribution: some View {
        let photo = googlePhotos.indices.contains(photoIndex) ? googlePhotos[photoIndex] : googlePhotos.first
        HStack(spacing: 4) {
            if let author = photo?.author {
                if let url = photo?.authorURL {
                    Link("Photo: \(author)", destination: url)
                } else {
                    Text("Photo: \(author)")
                }
                Text("·")
            }
            Text("Google")
        }
        .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
    }

    private func loadGoogle() async {
        guard let id = place.googlePlaceId, !id.isEmpty, GooglePlaceDetails.isAvailable else { return }
        google = await GooglePlaceDetails.info(for: id, withPhotos: (place.photos ?? []).isEmpty)
    }

    /// "★ 4,7 (1 284) · Google Maps", live from Google; tapping opens the place on Google Maps.
    @ViewBuilder private var rating: some View {
        if let value = google?.rating {
            let label = HStack(spacing: 4) {
                Image(systemName: "star.fill").foregroundStyle(Color.favsSun)
                Text(value.formatted(.number.precision(.fractionLength(1)))).fontWeight(.semibold)
                    .foregroundStyle(Color.favsTextPrimary)
                if let count = google?.ratingCount {
                    Text("(\(count.formatted(.number)))")
                }
                Text("· Google Maps")
            }
            .font(.subheadline).foregroundStyle(Color.favsTextSecondary)
            if let url = google?.mapsURL {
                Link(destination: url) { label }.accessibilityLabel("Google rating \(value.formatted(.number.precision(.fractionLength(1)))), open in Google Maps")
            } else {
                label
            }
        }
    }

    /// Capsule buttons: the route is the main action, the rest are tinted. Scrolls if they don't fit.
    private var actions: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button { openRoute() } label: { Label("Route", systemImage: "arrow.triangle.turn.up.right.diamond.fill") }
                    .buttonStyle(.favsPrimary)
                if let tel = google?.phoneURL {
                    Button { openURL(tel) } label: { Label("Call", systemImage: "phone.fill") }
                        .buttonStyle(.favsTinted)
                }
                if let insta = place.instagramURL {
                    Button { openURL(insta) } label: {
                        Label { Text("Instagram") } icon: {
                            Image("InstagramGlyph").resizable().scaledToFit().frame(width: 18, height: 18)
                        }
                    }
                        .buttonStyle(.favsTinted)
                }
                Button { showsCalendar = true } label: { Label("Add to calendar", systemImage: "calendar.badge.plus") }
                    .buttonStyle(.favsTinted)
                Button { visits.toggleVisited(place) } label: {
                    Label(LocalizedStringKey(visits.hasVisited(place) ? "Been here" : "I've been"),
                          systemImage: visits.hasVisited(place) ? "checkmark.circle.fill" : "checkmark.circle")
                }
                .buttonStyle(.favsTinted)
                .accessibilityAddTraits(visits.hasVisited(place) ? .isSelected : [])
            }
            .padding(.horizontal, Spacing.md)
        }
    }

    private var shareText: String {
        var text = String(localized: "\(place.name) on Favs")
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

/// "New on Instagram" (design 04a, variant A): stories button when there's a fresh post, an
/// "Important" banner for hours / closures / events, the three latest posts and the newest caption.
struct InstagramBlock: View {
    let account: InstagramFeed.Account
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            header
            if let important = account.important { banner(important) }
            HStack(spacing: Spacing.xs) {
                ForEach(account.posts.prefix(3)) { post in thumb(post) }
            }
            if let latest = account.posts.first {
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    if let caption = latest.shortCaption {
                        Text(caption).font(.subheadline).foregroundStyle(Color.favsTextPrimary).lineLimit(2)
                    }
                    Text("@\(account.username)\(latest.date.map { " · " + $0.formatted(.relative(presentation: .named)) } ?? "")")
                        .font(.footnote).foregroundStyle(Color.favsTextTertiary)
                }
            }
        }
    }

    private var header: some View {
        HStack(spacing: Spacing.xs) {
            Image("InstagramGlyph")
                .resizable().scaledToFit().frame(width: 22, height: 22)
                .foregroundStyle(LinearGradient(colors: [.orange, .pink, .purple], startPoint: .bottomLeading, endPoint: .topTrailing))
                .accessibilityHidden(true)
            Text("New on Instagram").font(.title3.weight(.semibold)).foregroundStyle(Color.favsTextPrimary)
            Spacer()
            if let url = account.profileURL {
                Button { openURL(url) } label: {
                    HStack(spacing: 6) {
                        Circle()
                            .strokeBorder(AngularGradient(colors: [.yellow, .orange, .pink, .purple, .yellow], center: .center), lineWidth: 2.5)
                            .background(Circle().fill(Color.favsInverse).padding(4))
                            .frame(width: 24, height: 24)
                        Text("Stories").font(.subheadline.weight(.semibold)).foregroundStyle(Color.favsTextPrimary)
                    }
                    .padding(.leading, 4).padding(.trailing, 12).padding(.vertical, 4)
                    .background(Capsule().fill(Color.favsSurface).overlay(Capsule().strokeBorder(Color.favsBorder)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open @\(account.username) on Instagram")
            }
        }
    }

    private func banner(_ post: InstagramFeed.Post) -> some View {
        let (icon, kind): (String, LocalizedStringKey) = switch post.importantKind {
        case "hours": ("clock", "IMPORTANT · HOURS")
        case "closed": ("xmark.octagon", "IMPORTANT · CLOSED")
        case "event": ("calendar", "IMPORTANT · EVENT")
        case "new": ("sparkles", "IMPORTANT · NEW")
        default: ("exclamationmark.circle", "IMPORTANT")
        }
        return Button { if let url = post.permalink { openURL(url) } } label: {
            HStack(spacing: 10) {
                Image(systemName: icon).font(.system(size: 20, weight: .semibold))
                VStack(alignment: .leading, spacing: 1) {
                    Text(kind).font(.caption2.weight(.semibold))
                    Text(post.shortCaption ?? "").font(.subheadline.weight(.semibold)).lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(Color.favsTextOnHighlight)
            .padding(.horizontal, 14).padding(.vertical, Spacing.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.favsSun, in: RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func thumb(_ post: InstagramFeed.Post) -> some View {
        Button { if let url = post.permalink { openURL(url) } } label: {
            Color.favsSurfaceSecondary
                .aspectRatio(1, contentMode: .fit)
                .overlay { RemoteImage(url: post.imageURL) }
                .overlay(alignment: .topTrailing) {
                    if post.isCarousel || post.isVideo {
                        Image(systemName: post.isVideo ? "play.fill" : "square.on.square")
                            .font(.caption.weight(.bold)).foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.35), radius: 1.5, y: 1)
                            .padding(8)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .accessibilityLabel(post.shortCaption ?? String(localized: "Instagram post"))
    }
}

import SwiftUI
import MapKit
import CoreLocation

struct ExploreView: View {
    @Environment(CatalogStore.self) private var catalog
    @Environment(LocationProvider.self) private var location
    @Environment(VisitsStore.self) private var visits
    @Environment(PhotoVisitsStore.self) private var photoVisits
    /// "Been" chip: only places the user marked or has photos from.
    @State private var beenOnly = false
    /// Last city the map was in; only used to place the map on launch when location is unknown.
    @AppStorage("explore.cityID") private var cityID: String = ""
    /// Set by the city list in About: the map flies there and clears it.
    @AppStorage("explore.jumpCityID") private var jumpCityID: String = ""
    /// What the map shows right now. Places come from this region, not from a chosen city.
    @State private var region: MKCoordinateRegion?
    /// The user's position opens their city once per launch; after that the map decides.
    @State private var openedAtUserLocation = false
    /// The map has been put on a city after the catalog loaded.
    @State private var placedMap = false
    @State private var category: String?
    @State private var label: String?
    /// "Open now" chip: only places whose hours say they are open at this moment.
    @State private var openNow = false
    /// "Open from … to …" chip: only places open that whole time on the chosen day.
    @State private var openWindow: OpenWindow?
    @State private var editingWindow = false
    /// The bottom card shows a long list instead of two places.
    @State private var expanded = false
    /// How far the card's handle is being dragged right now (negative = up).
    @GestureState(resetTransaction: Transaction(animation: .snappy)) private var drag: CGFloat = 0
    /// A tapped pin: drawn as a dark capsule with its name and shown alone in the bottom card.
    @State private var focused: Place?
    @AppStorage("root.tab") private var tab = "guides"
    @State private var selected: Place?
    /// Pins that sit on top of each other, opened as a short list.
    @State private var selectedGroup: PlaceGroup?
    @State private var camera: MapCameraPosition = .automatic
    /// Pin taps go through the map's own selection, so a pin MapKit has shrunk to a dot
    /// (it overlaps another pin's name) still opens on the first tap.
    @State private var pinSelection: String?
    @State private var size = CGSize(width: FavsWidth.initial, height: 800)

    /// iPad: the list floats beside the map, a place opens next to it instead of in a sheet.
    private var isWide: Bool { size.width >= FavsWidth.twoColumns }
    /// Landscape has room for the list and the place; in portrait the place takes the list's spot.
    private var showsBothPanels: Bool { size.width >= FavsWidth.threeColumns }

    private var city: City? { catalog.city(id: cityID) ?? catalog.cities.first }

    /// Too far zoomed out, pins would be a blur: show none and ask to zoom in.
    private var zoomedOut: Bool { (region?.span.latitudeDelta ?? 0) > 1.0 }

    /// Places inside the visible map region (with a small margin); before the map reports one, the last city's.
    private var cityPlaces: [Place] {
        guard let region else { return city.map { catalog.places(in: $0.id) } ?? [] }
        guard !zoomedOut else { return [] }
        let lat = region.span.latitudeDelta * 0.6, lon = region.span.longitudeDelta * 0.6
        return catalog.allPlaces.filter {
            abs($0.coordinates.latitude - region.center.latitude) < lat
                && abs($0.coordinates.longitude - region.center.longitude) < lon
        }
    }

    private var places: [Place] {
        cityPlaces.filter { p in
            (category == nil || p.category == category) && (label == nil || p.labels.contains(label!))
                && (!openNow || isOpenNow(p))
                && (openWindow.map { PlaceMatcher.isOpen(p.openingHours, weekday: $0.weekday, from: $0.from, to: $0.to) } ?? true)
                && (!beenOnly || visits.hasVisited(p) || photoVisits.match(for: p) != nil)
        }
    }

    /// Category chips appear only when the city has more than one category.
    private var categories: [String] {
        let present = Set(cityPlaces.map(\.category))
        guard present.count > 1 else { return [] }
        let order = ["food", "drinks", "stay", "culture", "shop"]
        return present.sorted { (order.firstIndex(of: $0) ?? 99, $0) < (order.firstIndex(of: $1) ?? 99, $1) }
    }

    /// Label chips: the most common labels among places of the chosen category.
    private var labels: [String] {
        let pool = cityPlaces.filter { category == nil || $0.category == category }
        // Payment labels ("Accept Credit Cards") aren't something people look for on a map.
        let counts = Dictionary(pool.flatMap(\.labels).filter { !$0.lowercased().contains("card") }.map { ($0, 1) },
                                uniquingKeysWith: +)
        return counts.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.prefix(8).map(\.key)
    }

    var body: some View {
        Group {
            if isWide {
                wideMap
            } else {
                NavigationStack {
                    // Design 05: the map runs full screen; search, chips and the city float on glass above,
                    // a glass card with the nearest places sits at the bottom.
                    // The card floats over the map: growing or shrinking it doesn't move the map
                    // (that used to reshuffle the list mid-drag). The map keeps a fixed bottom margin.
                    map
                        .safeAreaInset(edge: .top, spacing: 0) { topControls }
                        .safeAreaPadding(.bottom, showsCard ? 230 : 0)
                        .overlay(alignment: .bottom) {
                            if showsCard { nearbyCard }
                        }
                        .toolbar(.hidden, for: .navigationBar)
                        .navigationDestination(for: Place.self) { PlaceDetailView(place: $0) }
                }
            }
        }
            .onGeometryChange(for: CGSize.self) { $0.size } action: { if $0.width > 0 { size = $0 } }
            .sheet(isPresented: $editingWindow) {
                OpenFilterSheet(now: $openNow, window: $openWindow).presentationDetents([.medium])
            }
            .sheet(item: $selectedGroup) { group in
                NavigationStack {
                    List(group.places) { place in
                        NavigationLink(value: place) { PlaceRow(place: place) }
                    }
                    .listStyle(.plain)
                    .navigationTitle("\(group.places.count) places here")
                    .navigationBarTitleDisplayMode(.inline)
                    .navigationDestination(for: Place.self) { PlaceDetailView(place: $0) }
                }
                .presentationDetents([.medium, .large])
            }
            .sheet(item: sheetPlace) { place in
                NavigationStack { PlaceDetailView(place: place) }
                    .presentationDetents([.medium, .large])
            }
            .overlay {
                if zoomedOut && !catalog.cities.isEmpty {
                    Text("Zoom in to see places")
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .favsGlass()
                }
                if catalog.isLoaded && catalog.cities.isEmpty {
                    ContentUnavailableView("No places yet", systemImage: "cup.and.saucer",
                                           description: Text("Check your connection and try again."))
                }
            }
            // Turning the iPad or resizing the window moves the panels: once the map has settled,
            // the pin of the open place comes out from under them.
            .task(id: size) {
                try? await Task.sleep(for: .milliseconds(700))
                guard !Task.isCancelled, isWide, let selected else { return }
                withAnimation(.snappy) { reveal(selected, movesMap: true) }
            }
            .onChange(of: titleCity?.id) { category = nil; label = nil }
            .onChange(of: jumpCityID) { handleJump() }
            .onChange(of: category) { label = nil; focused = nil }
            .onChange(of: location.location) { openUserCity() }
            .onChange(of: catalog.cities.count) { placeMap() }
            .onAppear {
                location.request()
                placedMap = false
                placeMap()
            }
    }

    /// In two columns the place is a panel, not a sheet.
    private var sheetPlace: Binding<Place?> {
        Binding { isWide ? nil : selected } set: { if !isWide { selected = $0 } }
    }

    // MARK: iPad

    /// iPad (design iPad 02 and 10): the map under everything, glass panels at its sides.
    private var wideMap: some View {
        map
            .safeAreaInset(edge: .leading, spacing: 0) {
                Group {
                    if let selected, !showsBothPanels { placePanel(selected) } else { listPanel }
                }
                .padding([.leading, .vertical], Spacing.md)
            }
            // Over the map, not in its safe area: a changed safe area makes the map zoom out to fit again.
            .overlay(alignment: .trailing) {
                if let selected, showsBothPanels {
                    placePanel(selected)
                        .padding([.trailing, .vertical], Spacing.md)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
    }

    private func placePanel(_ place: Place) -> some View {
        NavigationStack {
            PlaceDetailView(place: place) { withAnimation(.snappy) { selected = nil; focused = nil } }
        }
        // A new place starts from its own top, not from where the last one was scrolled to.
        .id(place.id)
        .frame(width: Self.panelWidth)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: .black.opacity(0.14), radius: 16, y: 8)
    }

    /// Both panels are equally wide, so the map stays still when one takes the other's spot.
    private static let panelWidth: CGFloat = 356

    /// City, filters and every place on the map, nearest first.
    private var listPanel: some View {
        let list = nearestPlaces
        return VStack(alignment: .leading, spacing: Spacing.sm) {
            Menu { cityButtons } label: {
                HStack(spacing: 6) {
                    Text(titleCity?.name ?? String(localized: "City")).font(.title2.bold())
                    Image(systemName: "chevron.down").font(.footnote.weight(.bold))
                }
                .foregroundStyle(Color.favsTextPrimary)
            }
            .accessibilityLabel("City: \(titleCity?.name ?? "none"). Choose a city")
            .padding(.horizontal, Spacing.md)
            filters(onGlass: false)
            HStack(alignment: .firstTextBaseline) {
                Text("\(list.count) places").font(.headline).foregroundStyle(Color.favsTextPrimary)
                Spacer()
                Text("By distance").font(.subheadline).foregroundStyle(Color.favsTextSecondary)
            }
            .padding(.horizontal, Spacing.md)
            ScrollViewReader { scroll in
                ScrollView {
                    LazyVStack(spacing: Spacing.xxs) {
                        ForEach(list) { place in
                            Button { show(place, movesMap: true) } label: {
                                PlaceRow(place: place)
                                    .padding(.horizontal, Spacing.xs).padding(.vertical, Spacing.xxs)
                                    .background {
                                        if focused?.id == place.id {
                                            RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.favsSurfaceSecondary)
                                        }
                                    }
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(focused?.id == place.id ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, Spacing.xs)
                    .padding(.bottom, Spacing.md)
                }
                .onChange(of: focused?.id) { _, id in
                    if let id { withAnimation { scroll.scrollTo(id) } }
                }
            }
        }
        .padding(.top, Spacing.md)
        .frame(width: Self.panelWidth)
        .frame(maxHeight: .infinity, alignment: .top)
        .favsGlassPanel()
    }

    /// Opens a place in its panel and marks its pin. The map moves only when the panel would cover the
    /// pin or, from the list, when the pin is near the edge.
    private func show(_ place: Place, movesMap: Bool = false) {
        withAnimation(.snappy) {
            focused = place
            selected = place
            reveal(place, movesMap: movesMap)
        }
    }

    /// Moves the map if the pin of an open place is under a panel (or, with `movesMap`, near the edge).
    private func reveal(_ place: Place, movesMap: Bool) {
        guard let region else { return }
        // Offsets from the middle of the map beside the list, as shares of its size.
        let x = (place.coordinates.longitude - region.center.longitude) / region.span.longitudeDelta
        let y = (place.coordinates.latitude - region.center.latitude) / region.span.latitudeDelta
        let panel = Self.panelWidth + Spacing.md
        let covered = showsBothPanels ? panel / (size.width - panel) : 0
        let underPanel = covered > 0 && x > 0.45 - covered
        let nearEdge = abs(y) > 0.4 || x < -0.4 || x > 0.4 - covered
        guard underPanel || (movesMap && nearEdge) else { return }
        // Into the middle of the part that stays free.
        let center = CLLocationCoordinate2D(latitude: place.coordinates.latitude,
                                            longitude: place.coordinates.longitude + region.span.longitudeDelta * covered / 2)
        camera = .region(MKCoordinateRegion(center: center, span: region.span))
    }

    /// City picker at the top (search lives in Ask), then the filter chips.
    private var topControls: some View {
        filters(onGlass: true, cityChip: true)
            .padding(.top, Spacing.xxs)
    }

    /// "Open now", "Open 10:00–14:00" or "Open…": one chip for both open filters.
    private var openTitle: String {
        if openNow { return String(localized: "Open now") }
        if let openWindow { return openWindow.title }
        return String(localized: "Open…")
    }

    /// Places on screen, nearest to the user first (to the map's middle when location is off).
    private var nearestPlaces: [Place] {
        guard let region else { return places }
        let middle = CLLocation(latitude: region.center.latitude, longitude: region.center.longitude)
        // Same origin as the distances on the rows (from the user), so the order matches the numbers.
        let origin = location.location ?? middle
        func d(_ p: Place) -> CLLocationDistance {
            origin.distance(from: CLLocation(latitude: p.coordinates.latitude, longitude: p.coordinates.longitude))
        }
        return places.sorted { d($0) < d($1) }
    }

    private var showsCard: Bool { !zoomedOut && !places.isEmpty }

    /// Glass card: the count, then the tapped pin's place or the two nearest; pulled up, a longer list.
    /// The handle row can be tapped or dragged: the list follows the finger and snaps open or closed.
    private var nearbyCard: some View {
        let list = nearestPlaces
        let dragging = drag != 0
        let shown: [Place] = {
            if let focused, let f = list.first(where: { $0.id == focused.id }), !dragging { return [f] }
            return Array(list.prefix(expanded || dragging ? 30 : 2))
        }()
        let collapsed = CGFloat(min(shown.count, 2)) * 88
        let open = max(collapsed, min(420, CGFloat(min(list.count, 30)) * 88))
        let height = min(open, max(collapsed, (expanded ? open : collapsed) - drag))
        return VStack(alignment: .leading, spacing: Spacing.xxs) {
            VStack(spacing: Spacing.xs) {
                Capsule().fill(Color.favsTextTertiary).frame(width: 36, height: 5)
                HStack {
                    Text("\(list.count) places nearby").font(.headline).foregroundStyle(Color.favsTextPrimary)
                    Spacer()
                    Text("By distance").font(.subheadline).foregroundStyle(Color.favsAccent)
                }
            }
            .padding(.top, 10)
            .contentShape(Rectangle())
            .onTapGesture { withAnimation(.snappy) { expanded.toggle(); focused = nil } }
            .gesture(
                DragGesture(minimumDistance: 6, coordinateSpace: .global)
                    .updating($drag) { value, state, _ in state = value.translation.height }
                    .onEnded { value in
                        // Decide by where the finger was heading, so a short flick is enough.
                        let travel = value.predictedEndTranslation.height
                        withAnimation(.snappy) {
                            if travel < -60 { expanded = true; focused = nil } else if travel > 60 { expanded = false }
                        }
                    }
            )
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { withAnimation(.snappy) { expanded.toggle(); focused = nil } }
            .accessibilityHint(LocalizedStringKey(expanded ? "Shows fewer places" : "Shows more places"))
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(shown) { place in
                        NavigationLink(value: place) { PlaceRow(place: place).padding(.vertical, 6) }
                            .buttonStyle(.plain)
                    }
                }
            }
            .scrollDisabled(!expanded || dragging)
            .frame(height: focused != nil && !dragging && !expanded ? CGFloat(shown.count) * 88 : height)
        }
        .padding(.bottom, Spacing.sm).padding(.horizontal, Spacing.md)
        .favsGlass(in: RoundedRectangle(cornerRadius: 36, style: .continuous))
        .padding(.horizontal, Spacing.xs)
        .padding(.bottom, Spacing.xs)
    }

    @ViewBuilder private func filters(onGlass: Bool, cityChip: Bool = false) -> some View {
        let categories = categories, labels = labels
        let open = FilterBar.Open(title: openTitle, isOn: openNow || openWindow != nil) { editingWindow = true }
        let city: AnyView? = cityChip ? AnyView(cityMenu) : nil
        VStack(spacing: 0) {
            if !categories.isEmpty || labels.isEmpty {
                FilterBar(filters: categories, title: PlaceCategory.title, dot: PlaceCategory.color,
                          onGlass: onGlass, wraps: isWide, leading: city, open: open,
                          been: beenBinding, selected: $category)
            }
            if !labels.isEmpty {
                FilterBar(filters: labels, onGlass: onGlass, wraps: isWide && categories.isEmpty,
                          leading: categories.isEmpty ? city : nil, open: categories.isEmpty ? open : nil,
                          been: categories.isEmpty ? beenBinding : nil, selected: $label)
            }
        }
    }

    /// Turning "Been" on the first time asks for photo access and looks through the photos.
    private var beenBinding: Binding<Bool> {
        Binding {
            beenOnly
        } set: { on in
            beenOnly = on
            if on, photoVisits.access == .notAsked {
                Task { await photoVisits.findVisits(in: catalog.allPlaces) }
            }
        }
    }

    /// Places whose pins would overlap at the current zoom are merged into one pin with a count.
    private var groups: [PlaceGroup] {
        let span = region?.span ?? MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08)
        // A pin with its name is ~44 x 55 pt on a map ~600 pt tall and ~400 pt wide on iPhone;
        // a bigger iPad map fits more pins side by side.
        let cellLat = max(span.latitudeDelta * (isWide ? 55 / max(size.height, 600) : 0.09), 1e-6)
        let cellLon = max(span.longitudeDelta * (isWide ? 60 / size.width : 0.11), 1e-6)
        // Distance on screen, in pin sizes: below 1 the two pins would overlap.
        func near(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Bool {
            let x = (a.longitude - b.longitude) / cellLon, y = (a.latitude - b.latitude) / cellLat
            return x * x + y * y < 1
        }
        // Seeds in a fixed order, so the same places at the same zoom always group the same way.
        var groups: [[Place]] = []
        var centers: [CLLocationCoordinate2D] = []
        func center(_ g: [Place]) -> CLLocationCoordinate2D { PlaceGroup(places: g).center }
        // iPad: the place open in the panel keeps its own pin, even among close neighbours.
        let open = isWide ? focused : nil
        for p in places.sorted(by: { $0.id < $1.id }) where p.id != open?.id {
            if let i = centers.firstIndex(where: { near($0, p.coordinates.clLocation) }) {
                groups[i].append(p)
                centers[i] = center(groups[i])
            } else {
                groups.append([p])
                centers.append(p.coordinates.clLocation)
            }
        }
        // Grown groups can end up overlapping each other: merge until no two pins touch.
        var merged = true
        while merged {
            merged = false
            outer: for i in groups.indices {
                for j in groups.indices where j > i && near(centers[i], centers[j]) {
                    groups[i] += groups.remove(at: j)
                    centers.remove(at: j)
                    centers[i] = center(groups[i])
                    merged = true
                    break outer
                }
            }
        }
        if let open {
            // Pins under its label are left out while it is open; they would lie over the name.
            let map = CGSize(width: max(size.width - Self.panelWidth - Spacing.md, 1), height: max(size.height, 1))
            let reach = CGSize(width: Self.labelWidth(open.name) / 2 + 22, height: 40)
            groups.removeAll {
                let c = center($0)
                return abs(c.longitude - open.coordinates.longitude) / span.longitudeDelta * map.width < reach.width
                    && abs(c.latitude - open.coordinates.latitude) / span.latitudeDelta * map.height < reach.height
            }
            groups.append([open])
        }
        return groups.map { PlaceGroup(places: $0.sorted { $0.name < $1.name }) }
    }

    /// Width of the dark label of an open place: its icon, the name and the margins.
    private static func labelWidth(_ name: String) -> CGFloat {
        let font = UIFont.systemFont(ofSize: UIFont.preferredFont(forTextStyle: .subheadline).pointSize, weight: .semibold)
        return 52 + (name as NSString).size(withAttributes: [.font: font]).width
    }

    private func open(_ group: PlaceGroup) {
        if group.places.count == 1 {
            let place = group.places[0]
            if isWide { return show(place) }
            // Second tap on the same pin opens the place.
            if focused?.id == place.id { selected = place } else { withAnimation(.snappy) { focused = place } }
            return
        }
        // Already close in, or the places share a doorway: list them. Otherwise zoom in to split them.
        if group.extentMeters < 40 || (region?.span.latitudeDelta ?? 1) < 0.004 {
            selectedGroup = group
        } else {
            let span = max(group.latDelta, group.lonDelta) * 3
            camera = .region(MKCoordinateRegion(center: group.center,
                                                span: MKCoordinateSpan(latitudeDelta: max(span, 0.003),
                                                                       longitudeDelta: max(span, 0.003))))
        }
    }

    private var map: some View {
        Map(position: $camera, selection: $pinSelection) {
            ForEach(groups) { group in
                Annotation(group.places.count == 1 && focused?.id != group.places[0].id ? group.places[0].name : "",
                           coordinate: group.center) {
                    Group {
                        if group.places.count == 1, focused?.id == group.places[0].id {
                            // Selected pin (design 05): dark capsule with the category dot and the name.
                            HStack(spacing: 6) {
                                Image(systemName: PlaceCategory.icon(for: group.places[0]))
                                    .font(.caption.weight(.bold)).foregroundStyle(.white)
                                    .frame(width: 28, height: 28)
                                    .background(Circle().fill(PlaceCategory.color(group.places[0].category)))
                                Text(group.places[0].name).font(.subheadline.weight(.semibold)).lineLimit(1)
                                    .foregroundStyle(Color.favsTextInverse)
                            }
                            .padding(.leading, 6).padding(.trailing, 12).padding(.vertical, 6)
                            .background(Capsule().fill(Color.favsInverse))
                            .shadow(color: .black.opacity(0.15), radius: 3, y: 2)
                        } else if group.places.count == 1 {
                            let color = PlaceCategory.color(group.places[0].category)
                            Image(systemName: PlaceCategory.icon(for: group.places[0]))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .frame(width: 36, height: 36)
                                .background(Circle().fill(color))
                                .overlay(Circle().stroke(.white, lineWidth: 3))
                                .shadow(color: .black.opacity(0.15), radius: 3, y: 2)
                        } else {
                            Text("\(group.places.count)")
                                .font(.headline.monospacedDigit())
                                .frame(minWidth: 40, minHeight: 40)
                                .background(Circle().fill(Color.favsInverse))
                                .overlay(Circle().stroke(.white, lineWidth: 2.5))
                                .foregroundStyle(Color.favsTextInverse)
                        }
                    }
                    .contentShape(Rectangle())
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel(group.places.count == 1 ? group.places[0].name : "\(group.places.count) places")
                }
                .tag(group.id)
            }
        UserAnnotation()
        }
        .mapControls { MapUserLocationButton(); MapCompass() }
        .onChange(of: pinSelection) { _, id in
            guard let id else { return }
            pinSelection = nil
            if let group = groups.first(where: { $0.id == id }) { open(group) }
        }
        .onMapCameraChange(frequency: .onEnd) { context in
            // Panning, zooming or the location button moved the map: places follow what is on screen.
            region = context.region
            if let f = focused, !places.contains(where: { $0.id == f.id }) { focused = nil }
            if let c = titleCity, c.id != cityID { cityID = c.id }
        }
    }

    /// The city on the map comes first, under its own heading; the rest follow A–Z.
    @ViewBuilder private var cityButtons: some View {
        if let current = titleCity {
            Section("On the map") {
                Button { jump(to: current) } label: { Label(current.name, systemImage: "mappin.circle.fill") }
            }
        }
        Section {
            ForEach(catalog.cities.filter { $0.id != titleCity?.id }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }) { c in
                Button(c.name) { jump(to: c) }
            }
        }
    }

    /// Title in the middle of the bar: the city in view; tapping it lists all cities to fly to.
    private var cityMenu: some View {
        Menu { cityButtons } label: {
            HStack(spacing: 4) {
                Image(systemName: "mappin.and.ellipse").foregroundStyle(Color.favsAccent)
                Text(titleCity?.name ?? String(localized: "City"))
                    .foregroundStyle(Color.favsTextPrimary).lineLimit(1)

                Image(systemName: "chevron.down").font(.caption2.weight(.bold))
                    .foregroundStyle(Color.favsTextSecondary)
            }
            .font(.subheadline.weight(.semibold))
            .padding(.leading, 12).padding(.trailing, 10)
            .frame(height: 36)
            .fixedSize(horizontal: true, vertical: false)
            .favsGlass(in: Capsule())
        }
        .accessibilityLabel("City: \(titleCity?.name ?? "none"). Choose a city")
    }

    /// The city in view, for the title. Nil when the map shows somewhere we have no city.
    private var titleCity: City? {
        guard let region else { return city }
        guard !zoomedOut else { return nil }
        return catalog.nearestCity(to: CLLocation(latitude: region.center.latitude, longitude: region.center.longitude),
                           within: 40_000)
    }

    /// Puts the map on a city once the catalog is there (it is read in the background at launch).
    private func placeMap() {
        guard !catalog.cities.isEmpty else { return }
        if !placedMap {
            placedMap = true
            if handleJump() { return }
            recenter()
        }
        openUserCity()
    }

    /// Flies to the city picked elsewhere (home, profile), if any. Returns whether it did.
    @discardableResult
    private func handleJump() -> Bool {
        guard !jumpCityID.isEmpty, let c = catalog.city(id: jumpCityID) else { return false }
        jumpCityID = ""
        openedAtUserLocation = true
        jump(to: c)
        return true
    }

    /// Moves the map to the city the user is in (within 60 km), once per launch.
    private func openUserCity() {
        guard !openedAtUserLocation, !catalog.cities.isEmpty, let here = location.location else { return }
        openedAtUserLocation = true
        if let c = catalog.nearestCity(to: here, within: 60_000) { jump(to: c) }
    }

    /// Moves the map to a city; the map then picks the places.
    private func jump(to c: City) {
        cityID = c.id
        recenter()
    }

    private func recenter() {
        guard let city else { return }
        let target = MKCoordinateRegion(center: city.center.clLocation,
                                        span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08))
        camera = .region(target)
        // The list has no map to report its region, so set it here too.
        region = target
    }
}

struct FilterBar: View {
    let filters: [String]
    var title: (String) -> String = { String(localized: String.LocalizationValue($0.prefix(1).uppercased() + $0.dropFirst())) }
    /// Category dot color, if the filters are categories.
    var dot: ((String) -> Color)?
    /// Chips over the map get a glass background.
    var onGlass = false
    /// Chips wrap onto several lines instead of scrolling sideways (the panel on iPad).
    var wraps = false
    /// Shown first (the city picker on the phone map).
    var leading: AnyView?
    /// The open-hours chip: opens a sheet with "Now" and a day and time window.
    struct Open { let title: String; let isOn: Bool; let action: () -> Void }
    var open: Open?
    /// When set, a "Been" chip (places I've been to) follows.
    var been: Binding<Bool>?
    @Binding var selected: String?

    var body: some View {
        if wraps {
            FlowLayout(spacing: 8) { chips }
                .padding(.horizontal)
                .padding(.vertical, 6)
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) { chips }
                    .padding(.horizontal)
                    .padding(.vertical, 6)
            }
        }
    }

    @ViewBuilder private var chips: some View {
        if let leading { leading }
        if let open {
            FavsChip(title: open.title, dot: .green, isOn: open.isOn, onGlass: onGlass, action: open.action)
        }
        if let been {
            FavsChip(title: String(localized: "Been"), dot: .favsLime, isOn: been.wrappedValue, onGlass: onGlass) {
                been.wrappedValue.toggle()
            }
        }
        FavsChip(title: String(localized: "All"), isOn: selected == nil, onGlass: onGlass) { selected = nil }
        ForEach(filters, id: \.self) { f in
            FavsChip(title: title(f), dot: dot?(f), isOn: selected == f, onGlass: onGlass) { selected = f }
        }
    }
}

/// A time window for the "Open from … to …" filter.
struct OpenWindow: Equatable {
    var date: Date
    /// Minutes from midnight; `to` before `from` means past midnight.
    var from: Int
    var to: Int

    var weekday: Int { Calendar.current.component(.weekday, from: date) }

    /// "Open 10:00–14:00", with the day when it isn't today.
    var title: String {
        let range = "\(Self.clock(from))–\(Self.clock(to))"
        if Calendar.current.isDateInToday(date) { return String(localized: "Open \(range)") }
        let day = date.formatted(.dateTime.weekday(.abbreviated))
        return String(localized: "Open \(day) \(range)")
    }

    static func clock(_ m: Int) -> String { String(format: "%02d:%02d", (m / 60) % 24, m % 60) }
}

/// The open-hours filter: "Now", or a day with a time window below it.
struct OpenFilterSheet: View {
    @Binding var now: Bool
    @Binding var window: OpenWindow?
    @Environment(\.dismiss) private var dismiss
    @State private var isNow = true
    @State private var date = Date.now
    @State private var from = Date.now
    @State private var to = Date.now.addingTimeInterval(2 * 3600)

    var body: some View {
        NavigationStack {
            Form {
                Toggle("Right now", isOn: $isNow.animation())
                if !isNow {
                    Section {
                        DatePicker("Day", selection: $date, in: Calendar.current.startOfDay(for: .now)..., displayedComponents: .date)
                        DatePicker("From", selection: $from, displayedComponents: .hourAndMinute)
                        DatePicker("To", selection: $to, displayedComponents: .hourAndMinute)
                    } footer: {
                        Text("Shows places open the whole time.")
                    }
                }
            }
            .navigationTitle("Open")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(now || window != nil ? "Clear" : "Cancel") { now = false; window = nil; dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        now = isNow
                        window = isNow ? nil : OpenWindow(date: date, from: minutes(from), to: minutes(to))
                        dismiss()
                    }
                }
            }
            .onAppear {
                isNow = window == nil
                if let window {
                    let day = Calendar.current.startOfDay(for: window.date)
                    date = window.date
                    from = day.addingTimeInterval(Double(window.from) * 60)
                    to = day.addingTimeInterval(Double(window.to % (24 * 60)) * 60)
                } else {
                    // Start at the next full hour, for two hours.
                    let next = Calendar.current.nextDate(after: .now, matching: DateComponents(minute: 0),
                                                         matchingPolicy: .nextTime) ?? .now
                    from = next
                    to = next.addingTimeInterval(2 * 3600)
                }
            }
        }
    }

    private func minutes(_ d: Date) -> Int {
        Calendar.current.component(.hour, from: d) * 60 + Calendar.current.component(.minute, from: d)
    }
}

private func isOpenNow(_ place: Place) -> Bool {
    if case .open = PlaceMatcher.openState(place.openingHours, at: .now) { return true }
    return false
}

/// One pin on the map: a single place or several that would overlap.
struct PlaceGroup: Identifiable {
    let places: [Place]
    var id: String { places.map(\.id).joined(separator: ",") }

    private var lats: [Double] { places.map(\.coordinates.latitude) }
    private var lons: [Double] { places.map(\.coordinates.longitude) }
    var latDelta: Double { (lats.max() ?? 0) - (lats.min() ?? 0) }
    var lonDelta: Double { (lons.max() ?? 0) - (lons.min() ?? 0) }

    var center: CLLocationCoordinate2D {
        .init(latitude: lats.reduce(0, +) / Double(max(places.count, 1)),
              longitude: lons.reduce(0, +) / Double(max(places.count, 1)))
    }

    /// Rough size of the group on the ground.
    var extentMeters: Double {
        let dLat = latDelta * 111_000
        let dLon = lonDelta * 111_000 * cos(center.latitude * .pi / 180)
        return (dLat * dLat + dLon * dLon).squareRoot()
    }
}

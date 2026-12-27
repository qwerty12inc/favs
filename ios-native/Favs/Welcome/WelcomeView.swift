import SwiftUI

/// First launch per Figma "09 Велком · фичи" and "10 Велком · геопозиция": what Favs does, then why it
/// asks for location. It replaces the tabs instead of covering them, so no screen behind it can ask for
/// location before the reason is shown, and it needs neither the catalog nor the network.
///
/// The location page follows Apple's rules for screens before a system alert: one button, called
/// "Continue", that always leads to the alert, and no way to skip it.
struct WelcomeView: View {
    let onFinish: () -> Void
    @Environment(LocationProvider.self) private var location
    @State private var step: Step = .features

    private enum Step { case features, location }

    var body: some View {
        Group {
            switch step {
            case .features:
                WelcomePage(action: next) { featuresHero } content: { features }
            case .location:
                WelcomePage(action: finish) { WelcomeMap() } content: { whyLocation }
            }
        }
        .transition(.opacity)
    }

    /// The location page is only for people who haven't answered the system question yet.
    private func next() {
        if location.isUndecided {
            withAnimation { step = .location }
        } else {
            onFinish()
        }
    }

    /// Opens the app right away and shows the alert over it: whatever the answer, and even if the
    /// system never gives one, nobody is stuck here.
    private func finish() {
        onFinish()
        location.request()
    }

    // MARK: Features

    private var featuresHero: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("HI, THIS IS FAVS").font(.favsDisplay(40)).lineSpacing(-6)
                .accessibilityAddTraits(.isHeader)
            Text("Good coffee, food and places in European cities").font(.subheadline)
                .frame(maxWidth: 190, alignment: .leading)
        }
        .fixedSize(horizontal: false, vertical: true)
        .foregroundStyle(Color.favsTextOnHighlight)
        .frame(maxWidth: 215, alignment: .leading)
        .frame(maxWidth: .infinity, minHeight: 246, alignment: .leading)
        .background(alignment: .bottomTrailing) {
            Image("MapWalker").resizable().scaledToFit().frame(height: 236)
                .offset(x: 14, y: -4)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, Spacing.xl)
        .frame(maxWidth: WelcomePage<EmptyView, EmptyView>.maxWidth)
        .frame(maxWidth: .infinity)
        .background { WelcomeHeroShape().fill(Color.favsLime).padding(.top, -WelcomeHeroShape.bleed) }
    }

    private var features: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            WelcomeRow(systemImage: "map", title: "A map of good places",
                       text: "Coffee shops, restaurants, museums and hotels. A filter shows what's open now.")
            WelcomeRow(systemImage: "sparkles", title: "Picks for your mood",
                       text: "Type what you feel like, for example “a quiet cafe to work on my laptop”, and get places.")
            WelcomeRow(systemImage: "calendar", title: "A plan for your trip",
                       text: "Save places, and Favs spreads them over your days and adds them to your calendar.")
            WelcomeRow(systemImage: "photo", title: "Where you've been",
                       text: "Favs finds places you know from your photos.")
        }
    }

    // MARK: Location

    private var whyLocation: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("WHAT'S GOOD NEARBY?").font(.favsDisplay(32)).lineSpacing(-4)
                .foregroundStyle(Color.favsTextPrimary)
                .accessibilityAddTraits(.isHeader)
            Text("Next, the system will ask about access to your location. Favs needs it to:")
                .font(.body).foregroundStyle(Color.favsTextSecondary)
            WelcomeRow(systemImage: "map", title: "open the map in the city you're in")
            WelcomeRow(systemImage: "mappin.and.ellipse", title: "show places near you and how long the walk is")
            WelcomeRow(systemImage: "sparkles", title: "pick what's closest to you")
            Text("Your location stays on your device. You can change your choice in Settings.")
                .font(.footnote).foregroundStyle(Color.favsTextTertiary)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Bright top, content below, one button pinned to the bottom. Scrolls on small screens and with large
/// text; on wide screens (iPad) the content stays in a readable column.
private struct WelcomePage<Hero: View, Content: View>: View {
    static var maxWidth: CGFloat { 560 }

    let action: () -> Void
    @ViewBuilder let hero: Hero
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                hero
                content
                    .padding(.horizontal, Spacing.xl)
                    .frame(maxWidth: Self.maxWidth, alignment: .leading)
            }
            .padding(.bottom, Spacing.lg)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollContentClearsWindowControls()
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button(action: action) {
                Text("Continue").frame(maxWidth: .infinity)
            }
            .buttonStyle(FavsButtonStyle(kind: .primary, large: true))
            .padding(.horizontal, Spacing.xl)
            .padding(.vertical, Spacing.sm)
            .frame(maxWidth: Self.maxWidth)
            .frame(maxWidth: .infinity)
            .background(Color.favsCanvas)
        }
        .background(Color.favsCanvas)
    }
}

/// Icon on a soft tile, a title and, for features, a line about it.
private struct WelcomeRow: View {
    let systemImage: String
    let title: LocalizedStringKey
    var text: LocalizedStringKey?

    var body: some View {
        HStack(alignment: text == nil ? .center : .top, spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Color.favsAccent)
                .frame(width: 44, height: 44)
                .background(Color.favsAccentSoft, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline).foregroundStyle(Color.favsTextPrimary)
                if let text { Text(text).font(.subheadline).foregroundStyle(Color.favsTextSecondary) }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Rounded at the bottom; drawn `bleed` points higher than the content, under the status bar.
private struct WelcomeHeroShape: Shape {
    static let bleed: CGFloat = 400

    func path(in rect: CGRect) -> Path {
        UnevenRoundedRectangle(bottomLeadingRadius: Radius.xl, bottomTrailingRadius: Radius.xl, style: .continuous)
            .path(in: rect)
    }
}

/// A drawn piece of city: you in the middle, places around. No real map, so nothing has to load.
private struct WelcomeMap: View {
    private static let street = Color(light: 0xFFF4DA, dark: 0x14110E)

    var body: some View {
        GeometryReader { geometry in
            you
                .scaleEffect(min(1, max(0.7, geometry.size.height / 286)))
                .frame(width: geometry.size.width, height: geometry.size.height)
        }
        // Small screens (iPhone SE) get a shorter map, so every reason below it is visible without scrolling.
        .containerRelativeFrame(.vertical) { height, _ in min(286, max(150, height - 420)) }
        .background {
            Canvas(rendersAsynchronously: false) { context, size in drawCity(in: &context, size: size) }
                .background(Self.street)
                .clipShape(WelcomeHeroShape())
                .padding(.top, -WelcomeHeroShape.bleed)
        }
        .accessibilityHidden(true)
    }

    /// You and the places around, centred on the map.
    private var you: some View {
        ZStack {
            Circle().fill(Color.favsCobalt.opacity(0.14)).frame(width: 150, height: 150)
            Circle().fill(Color.favsCobalt).frame(width: 26, height: 26)
                .overlay(Circle().strokeBorder(.white, lineWidth: 4))
            pin("cup.and.saucer.fill", "food", x: -84, y: -56)
            pin("building.columns.fill", "culture", x: 88, y: -46)
            pin("cup.and.saucer.fill", "food", x: 74, y: 66)
            pin("bed.double.fill", "stay", x: -136, y: 54)
        }
    }

    private func pin(_ icon: String, _ category: String, x: CGFloat, y: CGFloat) -> some View {
        Image(systemName: icon)
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 44, height: 44)
            .background(Circle().fill(PlaceCategory.color(category)))
            .overlay(Circle().strokeBorder(.white, lineWidth: 3))
            .offset(x: x, y: y)
    }

    /// Blocks and parks of one 458 × 388 tile, repeated from the bottom centre to fill any width.
    private func drawCity(in context: inout GraphicsContext, size: CGSize) {
        let blocks: [CGRect] = [
            CGRect(x: -20, y: -10, width: 150, height: 120), CGRect(x: 146, y: -10, width: 130, height: 90),
            CGRect(x: 292, y: -10, width: 130, height: 150), CGRect(x: -20, y: 126, width: 110, height: 110),
            CGRect(x: 292, y: 156, width: 130, height: 110), CGRect(x: -20, y: 252, width: 180, height: 110),
            CGRect(x: 176, y: 252, width: 100, height: 110), CGRect(x: 292, y: 282, width: 130, height: 80),
        ]
        let park = CGRect(x: 106, y: 96, width: 170, height: 140)
        let tile = CGSize(width: 458, height: 388)
        let columns = Int((size.width / 2 / tile.width).rounded(.up))
        let rows = Int((size.height / tile.height).rounded(.up))
        for column in -columns...columns {
            for row in 0...rows {
                let origin = CGPoint(x: size.width / 2 - 196.5 + CGFloat(column) * tile.width,
                                     y: size.height - 340 - CGFloat(row) * tile.height)
                func path(_ r: CGRect) -> Path {
                    Path(roundedRect: r.offsetBy(dx: origin.x, dy: origin.y), cornerRadius: 14, style: .continuous)
                }
                for block in blocks { context.fill(path(block), with: .color(.favsSurfaceSecondary)) }
                context.fill(path(park), with: .color(.favsLime))
            }
        }
    }
}

#Preview("Welcome") {
    WelcomeView {}.environment(LocationProvider())
}

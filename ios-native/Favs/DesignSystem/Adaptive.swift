import SwiftUI
import UIKit

// iPad layouts (Figma "Favs Design System", page iPad). A screen picks its layout from the width it
// really has, not from the device: in a narrow window next to another app Favs looks like on iPhone.

enum FavsWidth {
    /// From here on a screen has room for two columns (iPad in portrait and wider).
    static let twoColumns: CGFloat = 700
    /// From here on the map has room for the list and the place at the same time (iPad in landscape;
    /// a 13-inch iPad in portrait is 1032 pt wide and still too narrow for both).
    static let threeColumns: CGFloat = 1100

    /// Used for the very first frame, before the screen has been measured.
    @MainActor static var initial: CGFloat {
        UIDevice.current.userInterfaceIdiom == .pad ? 820 : 390
    }
}

enum FavsTitle {
    /// The biggest size, up to `maxSize`, at which the longest word of a big uppercase title fits on
    /// one line. The system only shrinks text when it runs out of lines, so it would break the word instead.
    static func size(for title: String, in width: CGFloat, maxSize: CGFloat = 56) -> CGFloat {
        let font = UIFont.systemFont(ofSize: maxSize, weight: .black)
        let longest = title.uppercased().split(whereSeparator: \.isWhitespace)
            .map { (String($0) as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
        guard longest > 0, width > 0 else { return maxSize }
        return min(maxSize, max((maxSize * width / longest * 0.98).rounded(.down), 24))
    }
}

extension View {
    /// Keeps `inset` equal to the height of the bars above this view.
    func readsTopInset(_ inset: Binding<CGFloat>) -> some View {
        onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { inset.wrappedValue = $0 }
    }

    /// Keeps `width` equal to the width of this view.
    func readsWidth(_ width: Binding<CGFloat>) -> some View {
        onGeometryChange(for: CGFloat.self) { $0.size.width } action: { if $0 > 0 { width.wrappedValue = $0 } }
    }

    /// Lists and forms stay at a comfortable reading width in a wide window.
    func favsReadableWidth(_ maxWidth: CGFloat = 720) -> some View { modifier(ReadableWidth(maxWidth: maxWidth)) }

    /// Bar of a detail page (place, guide): on iPad the system bar, whose glass buttons line up with
    /// the tab bar at the top; on iPhone the page draws its own buttons over the photo.
    func favsDetailBar<Items: View>(systemBar: Bool, @ViewBuilder items: @escaping () -> Items) -> some View {
        toolbar(systemBar ? .visible : .hidden, for: .navigationBar)
            .toolbarBackground(.hidden, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if systemBar { ToolbarItemGroup(placement: .topBarTrailing) { items() } }
            }
    }

    /// Bar of a tab's first screen, which draws its own title. On iPad the bar stays, empty and clear:
    /// a hidden one loses the space of the tab bar after coming back from a page that shows its bar,
    /// and the top of the screen ends up under the tabs.
    func favsRootBar(isWide: Bool) -> some View {
        toolbar(isWide ? .visible : .hidden, for: .navigationBar)
            .toolbarBackground(.hidden, for: .navigationBar)
            .navigationBarTitleDisplayMode(isWide ? .inline : .automatic)
    }

    /// Glass panel floating over the map.
    @ViewBuilder func favsGlassPanel(radius: CGFloat = 28) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if #available(iOS 26.0, *) {
            clipShape(shape).glassEffect(.regular, in: shape)
        } else {
            background(.regularMaterial, in: shape).clipShape(shape)
        }
    }
}

private struct ReadableWidth: ViewModifier {
    let maxWidth: CGFloat
    @State private var width: CGFloat = 0

    func body(content: Content) -> some View {
        // nil keeps the system's own margins.
        content
            .contentMargins(.horizontal, width > maxWidth ? (width - maxWidth) / 2 : nil, for: .scrollContent)
            .readsWidth($width)
    }
}

/// Photo-first card of a place for grids on iPad.
struct PlaceTile: View {
    let place: Place
    @Environment(FavoritesStore.self) private var favorites
    @Environment(LocationProvider.self) private var location

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.favsSurfaceSecondary
                .aspectRatio(3 / 2, contentMode: .fit)
                .overlay { RemoteImage(url: place.photos?.first) }
                .clipped()
            VStack(alignment: .leading, spacing: 2) {
                Text(place.name).font(.headline).foregroundStyle(Color.favsTextPrimary).lineLimit(1)
                HStack(spacing: 6) {
                    Circle().fill(PlaceCategory.color(place.category)).frame(width: 8, height: 8)
                    Text(place.shortMeta(from: location.location)).font(.subheadline)
                        .foregroundStyle(Color.favsTextSecondary).lineLimit(1)
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.top, Spacing.sm)
            .padding(.bottom, Spacing.md)
        }
        .background(Color.favsSurface)
        .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .overlay(alignment: .topTrailing) {
            if favorites.contains(place) {
                Image(systemName: "bookmark.fill")
                    .foregroundStyle(Color.favsAccent)
                    .frame(width: 36, height: 36)
                    .background(Color.favsSurface, in: Circle())
                    .padding(Spacing.xs)
                    .accessibilityLabel("Saved")
            }
        }
        .contentShape(.hoverEffect, RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .hoverEffect(.highlight)
    }
}

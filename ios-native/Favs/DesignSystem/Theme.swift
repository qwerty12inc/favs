import SwiftUI
import UIKit

// Favs design system v0.1. Source of truth: Figma "Favs Design System"
// (https://www.figma.com/design/hLluM6ROgHHAPc65aUOOMm). Names match the Figma variables.
// Native base (SF Pro, Dynamic Type, Liquid Glass on the navigation layer) with Wise-like
// expressive headlines (SF Pro Black, caps) on bright guide covers.

// MARK: - Colors

extension Color {
    /// A color with a light and a dark value, resolved by the system.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }

    // Backgrounds
    static let favsCanvas = Color(light: 0xFFFAF0, dark: 0x0F0D0B)
    static let favsSurface = Color(light: 0xFFFFFF, dark: 0x1C1916)
    static let favsSurfaceSecondary = Color(light: 0xECE5DA, dark: 0x2A2622)
    static let favsInverse = Color(light: 0x1C1712, dark: 0xFFFAF0)

    // Text
    static let favsTextPrimary = Color(light: 0x1C1712, dark: 0xFFFAF0)
    static let favsTextSecondary = Color(light: 0x4A423A, dark: 0xB8AEA3)
    static let favsTextTertiary = Color(light: 0x7A7067, dark: 0x7A7067)
    static let favsTextInverse = Color(light: 0xFFFAF0, dark: 0x1C1712)
    /// Text on lime / sun covers: always dark ink.
    static let favsTextOnHighlight = Color(light: 0x1C1712, dark: 0x1C1712)

    // Accent
    static let favsAccent = Color(light: 0xFF5A1F, dark: 0xFF7A47)
    static let favsAccentSoft = Color(light: 0xFFE4D6, dark: 0x3D1A0C)
    static let favsBorder = Color(light: 0xECE5DA, dark: 0x3A352F)

    // Highlights: guide covers, badges, illustrations only
    static let favsLime = Color(light: 0x9FDB6A, dark: 0x9FDB6A)
    static let favsSun = Color(light: 0xFFC83D, dark: 0xFFC83D)
    static let favsCobalt = Color(light: 0x3D3DF0, dark: 0x3D3DF0)
    static let favsCream = Color(light: 0xFFF4DA, dark: 0x2A2622)
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

extension PlaceCategory {
    /// Category color for pins, dots and chips.
    static func color(_ category: String) -> Color {
        switch category.lowercased() {
        case "food": Color(light: 0xFF5A1F, dark: 0xFF7A47)
        case "drinks": Color(light: 0x9A5B2B, dark: 0xFFC83D)
        case "stay": Color(light: 0x3D3DF0, dark: 0x9B87FF)
        case "culture": Color(light: 0x9B87FF, dark: 0x9B87FF)
        case "shop": Color(light: 0x3F8A2E, dark: 0x9FDB6A)
        default: .favsAccent
        }
    }
}

// MARK: - Type, spacing, radius

extension Font {
    /// Display headline (Wise-like): SF Pro Black. Use in caps on covers and event titles.
    static func favsDisplay(_ size: CGFloat = 40) -> Font { .system(size: size, weight: .black) }
}

enum Spacing {
    static let xxs: CGFloat = 4, xs: CGFloat = 8, sm: CGFloat = 12, md: CGFloat = 16
    static let lg: CGFloat = 20, xl: CGFloat = 24, xxl: CGFloat = 32, xxxl: CGFloat = 40
}

enum Radius {
    static let sm: CGFloat = 10, md: CGFloat = 16, lg: CGFloat = 24, xl: CGFloat = 32
}

// MARK: - Liquid Glass

extension View {
    /// Liquid Glass capsule on iOS 26+, a material capsule before that.
    /// Only for the navigation layer: controls over the map or photos, never for content.
    func favsGlass() -> some View { favsGlass(in: Capsule()) }

    @ViewBuilder func favsGlass<S: Shape>(in shape: S) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular.interactive(), in: shape)
        } else {
            self.background(.regularMaterial, in: shape)
        }
    }

    /// Warm canvas behind lists and scroll views.
    func favsCanvasBackground() -> some View {
        self.scrollContentBackground(.hidden).background(Color.favsCanvas)
    }
}

// MARK: - Buttons

/// Capsule button. Primary = main action (accent), tinted = secondary, dark = contrast on light covers.
struct FavsButtonStyle: ButtonStyle {
    enum Kind { case primary, tinted, dark }
    var kind: Kind = .primary
    var large = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(large ? .headline : .subheadline.weight(.semibold))
            .padding(.horizontal, large ? Spacing.xl : Spacing.md)
            .padding(.vertical, large ? Spacing.md : 10)
            .foregroundStyle(foreground)
            .background(Capsule().fill(background))
            .opacity(configuration.isPressed ? 0.75 : 1)
            .contentShape(Capsule())
    }

    private var foreground: Color {
        switch kind { case .primary: .white; case .tinted: .favsAccent; case .dark: .favsTextInverse }
    }

    private var background: Color {
        switch kind { case .primary: .favsAccent; case .tinted: .favsAccentSoft; case .dark: .favsInverse }
    }
}

extension ButtonStyle where Self == FavsButtonStyle {
    static var favsPrimary: FavsButtonStyle { .init(kind: .primary) }
    static var favsTinted: FavsButtonStyle { .init(kind: .tinted) }
    static var favsDark: FavsButtonStyle { .init(kind: .dark) }
}

// MARK: - Chip, badge, section header

/// Filter chip. Selected = dark ink capsule. `onGlass` for chips that float over the map.
struct FavsChip: View {
    let title: String
    var dot: Color?
    var isOn = false
    var onGlass = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let dot { Circle().fill(dot).frame(width: 8, height: 8) }
                Text(title).font(.subheadline.weight(.semibold))
            }
            .padding(.horizontal, Spacing.sm).padding(.vertical, Spacing.xs)
            .foregroundStyle(isOn ? Color.favsTextInverse : Color.favsTextPrimary)
            .background { chipBackground }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    @ViewBuilder private var chipBackground: some View {
        if isOn {
            Capsule().fill(Color.favsInverse)
        } else if onGlass {
            Color.clear.favsGlass()
        } else {
            Capsule().fill(Color.favsSurface).overlay(Capsule().strokeBorder(Color.favsBorder))
        }
    }
}

struct FavsBadge: View {
    enum Tone { case accent, lime, sun, ink }
    let title: String
    var tone: Tone = .sun

    var body: some View {
        Text(title.uppercased())
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, Spacing.xs).padding(.vertical, Spacing.xxs)
            .foregroundStyle(foreground)
            .background(Capsule().fill(background))
    }

    private var background: Color {
        switch tone { case .accent: .favsAccentSoft; case .lime: .favsLime; case .sun: .favsSun; case .ink: .favsInverse }
    }

    private var foreground: Color {
        switch tone { case .accent: .favsAccent; case .lime, .sun: .favsTextOnHighlight; case .ink: .favsTextInverse }
    }
}

struct FavsSectionHeader: View {
    let title: String
    var action: String?
    var onAction: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.title2.bold()).foregroundStyle(Color.favsTextPrimary)
            Spacer()
            if let action, let onAction {
                Button(action, action: onAction)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.favsAccent)
            }
        }
    }
}

// MARK: - Guide cover

/// Wise-like guide/event cover: huge caps headline on a bright color.
struct GuideCover: View {
    enum Tone: CaseIterable { case lime, sun, cobalt, tomato, ink }
    let title: String
    var kicker: String?
    var meta: String?
    var tone: Tone = .lime
    var height: CGFloat = 240
    /// Favs illustration in the right-hand slot (event covers, design "Guide cover").
    var illustration = false
    /// City photo behind the text instead of the tone color.
    var photo: URL?
    @State private var width: CGFloat = 343

    /// The picture keeps this much of the right side; the title ends before it.
    private var pictureWidth: CGFloat { illustration ? 134 : 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            if let kicker {
                Text(kicker.uppercased()).font(.caption2.weight(.semibold)).opacity(0.75)
            }
            Text(title.uppercased())
                .font(.favsDisplay(FavsTitle.size(for: title, in: width - pictureWidth - Spacing.xl * 2, maxSize: 40)))
                .lineSpacing(-6)
                .minimumScaleFactor(0.6)
                .lineLimit(3)
            Spacer(minLength: 0)
            if let meta { Text(meta).font(.subheadline.weight(.semibold)) }
        }
        .foregroundStyle(foreground)
        .padding(.trailing, pictureWidth)
        .padding(Spacing.xl)
        .frame(maxWidth: .infinity, minHeight: height, maxHeight: height, alignment: .topLeading)
        .readsWidth($width)
        .background(alignment: .bottomTrailing) {
            if illustration {
                ZStack(alignment: .bottomTrailing) {
                    Circle().fill(.white.opacity(0.25)).frame(width: 200, height: 200).offset(x: 40, y: 30)
                    Image("MapWalker").resizable().scaledToFit().frame(height: height).offset(x: -8, y: 14)
                }
            }
        }
        .background { GuideBackground(tone: tone, photo: photo) }
        .clipShape(RoundedRectangle(cornerRadius: Radius.xl, style: .continuous))
    }

    /// Stable tone for a guide id, so the same guide keeps its color.
    static func tone(for id: String) -> Tone {
        let all = Tone.allCases
        let sum = id.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return all[sum % all.count]
    }

    private var foreground: Color { photo == nil ? tone.foreground : .white }
}

/// What a guide's title stands on: its city photo under a dark scrim, or its tone color when it has none.
/// Text over a photo is always white; until the photo loads (or offline) it stands on the dark base.
struct GuideBackground: View {
    let tone: GuideCover.Tone
    let photo: URL?
    /// The edge the title is at, where the scrim is darkest.
    var titleEdge: VerticalEdge = .top

    var body: some View {
        if let photo {
            Color(white: 0.13)
                .overlay {
                    AsyncImage(url: photo, transaction: Transaction(animation: .easeOut(duration: 0.2))) { phase in
                        if let image = phase.image { image.resizable().scaledToFill() }
                    }
                    .allowsHitTesting(false) // the photo is larger than the card it is clipped to
                }
                .overlay { LinearGradient(stops: scrim, startPoint: .top, endPoint: .bottom) }
                .clipped()
                .accessibilityHidden(true)
        } else {
            tone.background
        }
    }

    private var scrim: [Gradient.Stop] {
        switch titleEdge {
        case .top:
            [.init(color: .black.opacity(0.6), location: 0), .init(color: .black.opacity(0.5), location: 0.4),
             .init(color: .black.opacity(0.15), location: 0.65), .init(color: .black.opacity(0.65), location: 1)]
        case .bottom:
            [.init(color: .black.opacity(0.2), location: 0), .init(color: .black.opacity(0.55), location: 0.45),
             .init(color: .black.opacity(0.7), location: 1)]
        }
    }
}

extension GuideCover.Tone {
    var background: Color {
        switch self {
        case .lime: .favsLime; case .sun: .favsSun; case .cobalt: .favsCobalt; case .tomato: .favsAccent; case .ink: .favsInverse
        }
    }

    var foreground: Color {
        switch self { case .lime, .sun: .favsTextOnHighlight; case .cobalt, .tomato: .white; case .ink: .favsTextInverse }
    }
}

/// Small guide tile (140 × 84) for "In guides" and saved guides rows.
struct GuideTile: View {
    let title: String
    let tone: GuideCover.Tone
    var photo: URL?
    /// Nil fills the space the tile is given.
    var width: CGFloat? = 140
    var height: CGFloat = 84

    var body: some View {
        Text(title.uppercased())
            .font(.system(size: 15, weight: .black))
            // A single word gets smaller to fit; on two lines it would break in the middle.
            .lineLimit(title.contains(" ") ? 2 : 1)
            .minimumScaleFactor(title.contains(" ") ? 0.8 : 0.5)
            .multilineTextAlignment(.leading)
            .foregroundStyle(photo == nil ? tone.foreground : .white)
            .padding((width ?? 140) < 100 ? 8 : 12)
            .frame(width: width, height: height, alignment: .bottomLeading)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
            .background { GuideBackground(tone: tone, photo: photo, titleEdge: .bottom) }
            .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
    }
}

/// Number of a place in a list; the pin on the map beside it carries the same number.
struct NumberBadge: View {
    let number: Int

    var body: some View {
        Text("\(number)")
            .font(.footnote.weight(.bold))
            .foregroundStyle(Color.favsTextInverse)
            .frame(width: 28, height: 28)
            .background(Color.favsInverse, in: Circle())
            .accessibilityHidden(true)
    }
}

/// 44 pt round glass button over photos and maps (back, share, bookmark).
struct FavsIconButton: View {
    let systemImage: String
    let label: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.favsTextPrimary)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .favsGlass(in: Circle())
        .accessibilityLabel(label)
    }
}

/// Row of an inset grouped list on a white surface: icon, title, value, chevron.
struct FavsListRow: View {
    let systemImage: String
    var iconColor: Color = .favsAccent
    let title: LocalizedStringKey
    var value: String?
    var showsChevron = true

    var body: some View {
        HStack(spacing: Spacing.sm) {
            Image(systemName: systemImage)
                .font(.system(size: 19))
                .foregroundStyle(iconColor)
                .frame(width: 24)
            Text(title).font(.body).foregroundStyle(Color.favsTextPrimary)
            Spacer(minLength: Spacing.xs)
            if let value {
                Text(value).font(.body).foregroundStyle(Color.favsTextTertiary).lineLimit(1)
            }
            if showsChevron {
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color.favsTextTertiary)
            }
        }
        .padding(.horizontal, Spacing.md)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }
}

/// White rounded group holding list rows; put `FavsListDivider()` between rows.
struct FavsListGroup<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        VStack(spacing: 0) { content }
            .background(Color.favsSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

struct FavsListDivider: View {
    var body: some View { Divider().padding(.leading, 52) }
}

/// Capsule segmented control from the design (Хочу / Был / Списки, Список / Карта / Маршрут).
struct FavsSegmented<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let title: (Option) -> LocalizedStringKey

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.self) { option in
                let on = option == selection
                Button { withAnimation(.snappy) { selection = option } } label: {
                    Text(title(option))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(on ? Color.favsTextPrimary : Color.favsTextSecondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background {
                            if on { Capsule().fill(Color.favsSurface).shadow(color: .black.opacity(0.08), radius: 3, y: 2) }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(3)
        .frame(height: 36)
        .background(Color.favsSurfaceSecondary, in: Capsule())
    }
}

/// The local who made a guide: avatar, name, a line about them.
struct FavsAuthorRow: View {
    let name: String
    var bio: String?

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(LinearGradient(colors: [.favsSun, .favsAccent], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 36, height: 36)
                .overlay(Text(name.prefix(1)).font(.subheadline.weight(.bold)).foregroundStyle(.white))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(Color.favsTextPrimary)
                if let bio { Text(bio).font(.footnote).foregroundStyle(Color.favsTextSecondary) }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Design system") {
    ScrollView {
        VStack(alignment: .leading, spacing: 20) {
            GuideCover(title: "Milan Design Week", kicker: "Apr 7–12 · Milan", meta: "48 places · 3 routes")
            HStack {
                FavsChip(title: "All", isOn: true) {}
                FavsChip(title: "Coffee", dot: PlaceCategory.color("drinks")) {}
            }
            HStack { FavsBadge(title: "100 Best Coffee"); FavsBadge(title: "Open", tone: .ink) }
            HStack {
                Button("Route") {}.buttonStyle(.favsPrimary)
                Button("Instagram") {}.buttonStyle(.favsTinted)
            }
            FavsSectionHeader(title: "Nearby", action: "Map") {}
        }
        .padding()
    }
    .background(Color.favsCanvas)
}

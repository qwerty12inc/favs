import Photos
import SwiftUI

/// "You were here": the user's own photos taken at this place, on the place card.
struct PhotoVisitsBlock: View {
    let place: Place
    let match: PhotoVisitsStore.Match
    @Environment(PhotoVisitsStore.self) private var photoVisits
    @State private var opened: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(LocalizedStringKey(match.isApproximate ? "YOU WERE NEARBY" : "YOU WERE HERE"))
                    .font(.caption2.weight(.semibold)).foregroundStyle(Color.favsAccent)
                Spacer()
                Menu {
                    Button("I haven't been here", systemImage: "eye.slash") { photoVisits.hide(place) }
                } label: {
                    Image(systemName: "ellipsis").foregroundStyle(Color.favsTextSecondary)
                        .frame(width: 32, height: 24)
                }
                .accessibilityLabel("More")
            }
            Text(summary).font(.subheadline).foregroundStyle(Color.favsTextSecondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(match.assetIDs, id: \.self) { id in
                        Button { opened = id } label: {
                            AssetImage(assetID: id, size: CGSize(width: 96, height: 96))
                                .frame(width: 96, height: 96)
                                .clipShape(RoundedRectangle(cornerRadius: Radius.sm, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Your photo")
                    }
                }
            }
        }
        .padding(Spacing.md)
        .background(Color.favsSurface, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .fullScreenCover(item: Binding(get: { opened.map(AssetRef.init) }, set: { opened = $0?.id })) { ref in
            PhotoViewer(place: place, assetIDs: match.assetIDs, start: ref.id)
        }
    }

    private var summary: String {
        let date = match.lastVisit.formatted(.dateTime.day().month(.wide).year())
        return String(localized: "Last time \(date) · \(match.photoCount) photos")
    }
}

private struct AssetRef: Identifiable { let id: String }

/// A photo from the user's library, loaded on demand (iCloud photos are downloaded if needed).
struct AssetImage: View {
    let assetID: String
    let size: CGSize
    var contentMode: ContentMode = .fill
    @State private var image: UIImage?
    @Environment(\.displayScale) private var scale

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().aspectRatio(contentMode: contentMode)
            } else {
                Rectangle().fill(Color.favsSurfaceSecondary)
            }
        }
        .task(id: assetID) { image = await load() }
    }

    private func load() async -> UIImage? {
        guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [assetID], options: nil).firstObject else { return nil }
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = true
        options.resizeMode = .fast
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        return await withCheckedContinuation { continuation in
            PHImageManager.default().requestImage(for: asset, targetSize: target,
                                                  contentMode: contentMode == .fill ? .aspectFill : .aspectFit,
                                                  options: options) { image, _ in
                continuation.resume(returning: image)
            }
        }
    }
}

/// Full screen photos: swipe left and right between all of them, starting at the one tapped.
/// Each photo can be published to the place card ("Publish", reviewed by moderators).
private struct PhotoViewer: View {
    let place: Place
    let assetIDs: [String]
    @State private var current: String
    @Environment(\.dismiss) private var dismiss

    init(place: Place, assetIDs: [String], start: String) {
        self.place = place
        self.assetIDs = assetIDs
        _current = State(initialValue: start)
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            TabView(selection: $current) {
                ForEach(assetIDs, id: \.self) { id in
                    GeometryReader { geo in
                        AssetImage(assetID: id, size: geo.size, contentMode: .fit)
                            .frame(width: geo.size.width, height: geo.size.height)
                    }
                    .tag(id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: assetIDs.count > 1 ? .always : .never))
            .ignoresSafeArea()
            Button { dismiss() } label: {
                Image(systemName: "xmark").font(.headline).foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .accessibilityLabel("Close")
            .padding()
        }
        .overlay(alignment: .bottom) {
            PublishPhotoButton(place: place, assetID: current)
                .padding(.bottom, assetIDs.count > 1 ? 48 : 24)
        }
    }
}

/// Profile row and Explore prompt: look through photos for places the user has been to.
struct PhotoVisitsStatus: View {
    @Environment(PhotoVisitsStore.self) private var photoVisits

    var body: some View {
        if photoVisits.isScanning {
            Text("Looking through your photos…")
        } else {
            switch photoVisits.access {
            case .notAsked:
                Text("Favs looks at where your photos were taken, on this iPhone only, and marks the places you've been.")
            case .denied:
                Text("Photo access is off. Turn it on in Settings › Privacy & Security › Photos › Favs.")
            case .limited, .full:
                let count = photoVisits.placeIDs.count
                Text("Found \(count) places in your photos.")
            }
        }
    }
}

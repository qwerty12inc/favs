import AuthenticationServices
import SwiftUI

// MARK: Publish

/// "Publish" on one of the user's own photos of a place: comment, name, rules on first use, then review.
struct PublishPhotoSheet: View {
    let place: Place
    let assetID: String
    @Environment(CommunityStore.self) private var community
    @Environment(AuthStore.self) private var auth
    @Environment(\.dismiss) private var dismiss
    @AppStorage("community.rulesAccepted") private var rulesAccepted = false
    @State private var comment = ""
    @State private var name = ""
    @State private var isSending = false
    @State private var errorMessage: String?
    @State private var sent = false

    var body: some View {
        NavigationStack {
            Group {
                if auth.user == nil {
                    signIn
                } else if !rulesAccepted {
                    CommunityRulesView { rulesAccepted = true }
                } else if sent {
                    sentView
                } else {
                    form
                }
            }
            .background(Color.favsCanvas)
            .navigationTitle("Publish photo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(sent ? "Done" : "Cancel") { dismiss() }
                }
            }
        }
        .tint(.primary)
        .onAppear { if name.isEmpty { name = community.defaultName(auth.displayName) } }
        .onChange(of: auth.displayName) { _, newName in name = community.defaultName(newName) }
    }

    private var signIn: some View {
        VStack(spacing: Spacing.md) {
            Spacer()
            Image(systemName: "person.crop.circle.badge.checkmark").font(.system(size: 48))
                .foregroundStyle(Color.favsAccent)
            Text("Sign in to publish").font(.title2.bold())
            Text("Published photos earn favs and put you on the leaderboard, so they need an account.")
                .font(.subheadline).foregroundStyle(Color.favsTextSecondary).multilineTextAlignment(.center)
            Spacer()
            SignInWithAppleButton(.signIn, onRequest: auth.prepare, onCompletion: auth.complete)
                .signInWithAppleButtonStyle(.black)
                .frame(height: 54)
                .clipShape(Capsule())
            Button { auth.signInWithGoogle() } label: {
                HStack(spacing: 8) {
                    GoogleLogo().frame(width: 18, height: 18)
                    Text("Sign in with Google").font(.headline)
                }
                .frame(maxWidth: .infinity, minHeight: 54)
                .foregroundStyle(Color.black)
                .background(Color.white, in: Capsule())
                .overlay(Capsule().stroke(Color.favsBorder))
            }
            .buttonStyle(.plain)
        }
        .padding(Spacing.lg)
        .disabled(auth.isWorking)
    }

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.md) {
                AssetImage(assetID: assetID, size: CGSize(width: 360, height: 270))
                    .frame(maxWidth: .infinity)
                    .frame(height: 270)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
                Text(place.name).font(.headline)

                VStack(alignment: .trailing, spacing: 4) {
                    TextField("Add a comment (optional)", text: $comment, axis: .vertical)
                        .lineLimit(3...6)
                        .padding(Spacing.sm)
                        .background(Color.favsSurface, in: RoundedRectangle(cornerRadius: Radius.sm, style: .continuous))
                    Text("\(comment.count)/\(CommunityStore.commentLimit)")
                        .font(.caption).foregroundStyle(Color.favsTextTertiary)
                }
                .onChange(of: comment) { _, text in
                    if text.count > CommunityStore.commentLimit { comment = String(text.prefix(CommunityStore.commentLimit)) }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Shown as").font(.caption).foregroundStyle(Color.favsTextSecondary)
                    TextField("Your name", text: $name)
                        .textContentType(.givenName)
                        .padding(Spacing.sm)
                        .background(Color.favsSurface, in: RoundedRectangle(cornerRadius: Radius.sm, style: .continuous))
                }

                Text("After review, everyone in Favs will see the photo, your comment and this name. We remove the location and other data from the photo before sending it.")
                    .font(.footnote).foregroundStyle(Color.favsTextSecondary)

                if let errorMessage {
                    Text(errorMessage).font(.footnote).foregroundStyle(.red)
                }

                Button { send() } label: {
                    HStack {
                        if isSending { ProgressView() }
                        Text("Publish")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.favsPrimary)
                .disabled(isSending || name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(Spacing.md)
        }
    }

    private var sentView: some View {
        VStack(spacing: Spacing.md) {
            Spacer()
            Image(systemName: "checkmark.seal.fill").font(.system(size: 56)).foregroundStyle(Color.favsLime)
            Text("Sent for review").font(.title2.bold())
            Text("Once the photo is approved you'll get \(CommunityStore.photoPoints) favs, or \(CommunityStore.photoPoints + CommunityStore.firstPhotoBonus) if it's the first photo of this place.")
                .font(.subheadline).foregroundStyle(Color.favsTextSecondary).multilineTextAlignment(.center)
            Spacer()
        }
        .padding(Spacing.lg)
    }

    private func send() {
        isSending = true
        errorMessage = nil
        Task {
            defer { isSending = false }
            do {
                try await community.publish(assetID: assetID, place: place, comment: comment, name: name)
                sent = true
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

/// Shown once before the first publish (App Store guideline 1.2: terms for user content).
struct CommunityRulesView: View {
    let onAccept: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.md) {
                Text("Rules for photos").font(.title2.bold())
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    rule("camera", "Only your own photos, taken at this place.")
                    rule("cup.and.saucer", "Show the place: the room, dishes, drinks. Don't show other people's faces without their consent.")
                    rule("hand.raised", "No nudity, violence, hate, ads, links or contact details.")
                    rule("checkmark.shield", "We review every photo before it appears. Anyone can report a photo; accounts that break the rules are blocked.")
                }
                Link("Terms of use", destination: URL(string: "https://favs.website/terms")!)
                    .font(.subheadline)
                    .foregroundStyle(Color.favsAccent)
                Button("I agree") { onAccept() }
                    .buttonStyle(.favsPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, Spacing.sm)
            }
            .padding(Spacing.md)
        }
    }

    private func rule(_ icon: String, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            Image(systemName: icon).foregroundStyle(Color.favsAccent).frame(width: 24)
            Text(text).font(.subheadline)
        }
    }
}

/// The button under one of the user's own photos in the full-screen viewer.
struct PublishPhotoButton: View {
    let place: Place
    let assetID: String
    @Environment(CommunityStore.self) private var community
    @State private var publishing = false

    var body: some View {
        Group {
            switch community.status(ofAsset: assetID) {
            case nil:
                Button { publishing = true } label: {
                    Label("Publish", systemImage: "paperplane.fill").font(.headline)
                        .padding(.horizontal, 20).frame(height: 48)
                        .background(Color.favsAccent, in: Capsule())
                        .foregroundStyle(.white)
                }
            case .pending?:
                badge("In review", systemImage: "hourglass")
            case .approved?:
                badge("Published", systemImage: "checkmark.seal.fill")
            case .rejected?, .removed?:
                badge("Not approved", systemImage: "xmark.circle")
            }
        }
        .sheet(isPresented: $publishing) { PublishPhotoSheet(place: place, assetID: assetID) }
    }

    private func badge(_ title: LocalizedStringKey, systemImage: String) -> some View {
        Label(title, systemImage: systemImage).font(.subheadline.weight(.semibold))
            .padding(.horizontal, 16).frame(height: 40)
            .background(.ultraThinMaterial, in: Capsule())
            .foregroundStyle(.white)
    }
}

// MARK: Place card

/// "From guests": approved photos other users published for this place.
struct CommunityPhotosBlock: View {
    let place: Place
    @Environment(CommunityStore.self) private var community
    @State private var photos: [CommunityPhoto] = []
    @State private var opened: CommunityPhoto?

    var body: some View {
        let visible = photos.filter { community.isVisible($0) }
        Group {
            if !visible.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("FROM GUESTS").font(.caption2.weight(.semibold)).foregroundStyle(Color.favsAccent)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(visible) { photo in
                                Button { opened = photo } label: {
                                    CommunityImage(photo: photo)
                                        .frame(width: 140, height: 140)
                                        .overlay(alignment: .bottomLeading) {
                                            Text(photo.authorName).font(.caption.weight(.semibold))
                                                .foregroundStyle(.white).lineLimit(1)
                                                .padding(8)
                                                .shadow(color: .black.opacity(0.6), radius: 3)
                                        }
                                        .clipShape(RoundedRectangle(cornerRadius: Radius.sm, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text("Photo by \(photo.authorName)"))
                            }
                        }
                    }
                }
                .padding(Spacing.md)
                .background(Color.favsSurface, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
            }
        }
        .task(id: place.id) { photos = (try? await community.approvedPhotos(placeID: place.id)) ?? [] }
        .fullScreenCover(item: $opened) { photo in CommunityPhotoViewer(photo: photo) }
    }
}

/// A published photo from Storage.
struct CommunityImage: View {
    let photo: CommunityPhoto
    var contentMode: ContentMode = .fill
    @Environment(CommunityStore.self) private var community
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().aspectRatio(contentMode: contentMode)
            } else {
                Rectangle().fill(Color.favsSurfaceSecondary)
            }
        }
        .task(id: photo.id) { image = await community.image(for: photo) }
    }
}

/// Full screen guest photo with its comment; report, hide the author, or delete your own.
struct CommunityPhotoViewer: View {
    let photo: CommunityPhoto
    @Environment(CommunityStore.self) private var community
    @Environment(\.dismiss) private var dismiss
    @State private var reporting = false
    @State private var reported = false

    private static let reasons: [LocalizedStringResource] = [
        "Inappropriate content", "Not this place", "Spam or ads", "It's my photo, not theirs",
    ]

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            CommunityImage(photo: photo, contentMode: .fit)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            VStack {
                HStack {
                    Menu {
                        if photo.uid == community.uid {
                            Button("Delete my photo", systemImage: "trash", role: .destructive) {
                                Task { try? await community.delete(photo); dismiss() }
                            }
                        } else {
                            Button("Report", systemImage: "exclamationmark.bubble") { reporting = true }
                            Button("Hide photos by \(photo.authorName)", systemImage: "person.slash") {
                                community.block(authorOf: photo)
                                dismiss()
                            }
                        }
                    } label: {
                        circle("ellipsis")
                    }
                    .accessibilityLabel("More")
                    Spacer()
                    Button { dismiss() } label: { circle("xmark") }
                        .accessibilityLabel("Close")
                }
                .padding()
                Spacer()
                VStack(alignment: .leading, spacing: 4) {
                    Text(photo.authorName).font(.headline)
                    if !photo.comment.isEmpty { Text(photo.comment).font(.subheadline) }
                    Text(photo.createdAt.formatted(.dateTime.day().month(.wide).year()))
                        .font(.caption).opacity(0.7)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .top, endPoint: .bottom))
            }
        }
        .confirmationDialog("Why are you reporting this photo?", isPresented: $reporting, titleVisibility: .visible) {
            ForEach(Self.reasons.indices, id: \.self) { index in
                let reason = Self.reasons[index]
                Button(String(localized: reason)) {
                    Task { await community.report(photo, reason: reason.key); reported = true }
                }
            }
        }
        .alert("Thanks, we'll take a look", isPresented: $reported) {
            Button("OK") { dismiss() }
        } message: {
            Text("The photo is hidden for you. We review reports within 24 hours.")
        }
    }

    private func circle(_ systemImage: String) -> some View {
        Image(systemName: systemImage).font(.headline).foregroundStyle(.white)
            .frame(width: 44, height: 44)
            .background(.ultraThinMaterial, in: Circle())
    }
}

// MARK: Leaderboard

struct LeaderboardView: View {
    @Environment(CommunityStore.self) private var community
    @Environment(CatalogStore.self) private var catalog
    @AppStorage("explore.cityID") private var cityID = ""
    @State private var inCity = true
    @State private var entries: [LeaderboardEntry] = []
    @State private var isLoading = false

    private var cityName: String? { catalog.city(id: cityID)?.name }

    var body: some View {
        List {
            Section {
                HStack {
                    Image(systemName: "star.circle.fill").font(.largeTitle).foregroundStyle(Color.favsSun)
                    VStack(alignment: .leading) {
                        Text("\(community.favs) favs").font(.title3.bold())
                        Text("10 favs for each approved photo, 25 for the first photo of a place.")
                            .font(.footnote).foregroundStyle(Color.favsTextSecondary)
                    }
                }
            }
            if cityName != nil {
                Picker("Leaderboard", selection: $inCity) {
                    Text(cityName ?? "").tag(true)
                    Text("All cities").tag(false)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
            Section {
                if entries.isEmpty && !isLoading {
                    Text("No one here yet. Publish a photo of a place you've been to and be the first.")
                        .foregroundStyle(Color.favsTextSecondary)
                }
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                    HStack(spacing: Spacing.sm) {
                        Text("\(index + 1)").font(.headline.monospacedDigit()).frame(width: 32, alignment: .leading)
                            .foregroundStyle(index < 3 ? Color.favsAccent : Color.favsTextSecondary)
                        Text(entry.name.isEmpty ? String(localized: "Favs guest") : entry.name)
                            .fontWeight(entry.id == community.uid ? .bold : .regular)
                        Spacer()
                        Text("\(entry.favs)").font(.body.monospacedDigit().weight(.semibold))
                    }
                }
            }
        }
        .overlay { if isLoading && entries.isEmpty { ProgressView() } }
        .favsReadableWidth()
        .navigationTitle("Leaderboard")
        .task(id: inCity && cityName != nil) { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        await community.refreshMine()
        entries = (try? await community.leaderboard(cityID: inCity && cityName != nil ? cityID : nil)) ?? []
    }
}

// MARK: Moderation

/// Moderators only: approve or reject new photos, handle reports.
struct ModerationView: View {
    @Environment(CommunityStore.self) private var community
    @State private var showsReports = false
    @State private var pending: [CommunityPhoto] = []
    @State private var reports: [CommunityReport] = []
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.md) {
                Picker("Queue", selection: $showsReports) {
                    Text("New photos (\(pending.count))").tag(false)
                    Text("Reports (\(reports.count))").tag(true)
                }
                .pickerStyle(.segmented)
                if let errorMessage { Text(errorMessage).font(.footnote).foregroundStyle(.red) }
                if showsReports {
                    if reports.isEmpty { empty }
                    ForEach(reports) { report in
                        ReportCard(report: report) { await load() }
                    }
                } else {
                    if pending.isEmpty { empty }
                    ForEach(pending) { photo in
                        ModerationCard(photo: photo) { await load() }
                    }
                }
            }
            .padding(Spacing.md)
        }
        .favsReadableWidth()
        .background(Color.favsCanvas)
        .navigationTitle("Moderation")
        .task { await load() }
        .refreshable { await load() }
    }

    private var empty: some View {
        Text("Nothing to review.").foregroundStyle(Color.favsTextSecondary).padding(.top, Spacing.xl)
    }

    private func load() async {
        do {
            pending = try await community.pending()
            reports = try await community.reports()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct ModerationCard: View {
    let photo: CommunityPhoto
    let onDone: () async -> Void
    @Environment(CommunityStore.self) private var community
    @Environment(CatalogStore.self) private var catalog
    @State private var isWorking = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            CommunityImage(photo: photo, contentMode: .fit)
                .frame(maxWidth: .infinity, minHeight: 200)
                .clipShape(RoundedRectangle(cornerRadius: Radius.sm, style: .continuous))
            Text(catalog.place(id: photo.placeID)?.name ?? photo.placeID).font(.headline)
            Text("\(photo.authorName) · \(photo.createdAt.formatted(date: .abbreviated, time: .shortened))")
                .font(.footnote).foregroundStyle(Color.favsTextSecondary)
            if !photo.comment.isEmpty { Text(photo.comment).font(.subheadline) }
            HStack {
                Button("Approve") { act { _ = try await community.approve(photo) } }.buttonStyle(.favsPrimary)
                Button("Reject") { act { try await community.reject(photo) } }.buttonStyle(.favsTinted)
                Spacer()
                Menu {
                    Button("Reject and ban author", role: .destructive) {
                        act {
                            try await community.reject(photo)
                            try await community.ban(authorOf: photo)
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle").font(.title3)
                }
            }
            .disabled(isWorking)
        }
        .padding(Spacing.md)
        .background(Color.favsSurface, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
    }

    private func act(_ work: @escaping () async throws -> Void) {
        isWorking = true
        Task {
            try? await work()
            await onDone()
            isWorking = false
        }
    }
}

private struct ReportCard: View {
    let report: CommunityReport
    let onDone: () async -> Void
    @Environment(CommunityStore.self) private var community
    @Environment(CatalogStore.self) private var catalog
    @State private var photo: CommunityPhoto?
    @State private var isWorking = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            if let photo {
                CommunityImage(photo: photo, contentMode: .fit)
                    .frame(maxWidth: .infinity, minHeight: 200)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.sm, style: .continuous))
                Text(catalog.place(id: photo.placeID)?.name ?? photo.placeID).font(.headline)
                Text(photo.authorName).font(.footnote).foregroundStyle(Color.favsTextSecondary)
                if !photo.comment.isEmpty { Text(photo.comment).font(.subheadline) }
            }
            Text("Reason: \(report.reason)").font(.subheadline.weight(.semibold))
            HStack {
                if let photo {
                    Button("Remove photo") { act { try await community.remove(photo) } }.buttonStyle(.favsPrimary)
                }
                Button("Keep") { act { try await community.dismiss(report) } }.buttonStyle(.favsTinted)
                Spacer()
                if let photo {
                    Menu {
                        Button("Remove and ban author", role: .destructive) {
                            act {
                                try await community.remove(photo)
                                try await community.ban(authorOf: photo)
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle").font(.title3)
                    }
                }
            }
            .disabled(isWorking)
        }
        .padding(Spacing.md)
        .background(Color.favsSurface, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .task(id: report.photoID) { photo = await community.photo(id: report.photoID) }
    }

    private func act(_ work: @escaping () async throws -> Void) {
        isWorking = true
        Task {
            try? await work()
            await onDone()
            isWorking = false
        }
    }
}

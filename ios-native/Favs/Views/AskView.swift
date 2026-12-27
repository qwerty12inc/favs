import SwiftUI
import CoreLocation
import MapKit

/// "Ask Favs": type what you feel like, get a few places from the catalog with a reason for each.
struct AskView: View {
    @Environment(CatalogStore.self) private var catalog
    @Environment(LocationProvider.self) private var location
    @Environment(PreferencesStore.self) private var preferences
    @State private var showsPreferences = false
    /// Same city as Explore.
    @AppStorage("explore.cityID") private var cityID: String = ""
    /// Set by "Ask about this place" on a place card: asked as soon as the tab opens.
    @AppStorage("ask.prefill") private var prefill = ""

    @State private var request = ""
    @State private var asked: String?
    @State private var answer: PickerAnswer?
    @State private var isThinking = false
    @FocusState private var focused: Bool
    @State private var width = FavsWidth.initial
    /// iPad: the pick highlighted on the map.
    @State private var selection: String?
    /// Number of the current question, so a late answer to an earlier one is dropped.
    @State private var question = 0
    private var isWide: Bool { width >= FavsWidth.twoColumns }

    private var city: City? { catalog.city(id: cityID) ?? catalog.cities.first }

    private var suggestions: [String] { [
        String(localized: "Coffee near me that's open now"),
        String(localized: "A quiet place to work on my laptop"),
        String(localized: "Somewhere nice for breakfast"),
        String(localized: "Dog-friendly cafe with a terrace"),
    ] }

    var body: some View {
        NavigationStack {
            Group {
                if isWide {
                    // iPad (design iPad 07): the answer on the left, its places on the map.
                    HStack(spacing: 0) {
                        conversation.frame(width: min(width * 0.46, 560))
                        GuideMap(places: answer?.picks.map(\.candidate.place) ?? [], selection: $selection, fallback: cityRegion)
                    }
                } else {
                    conversation
                }
            }
            .readsWidth($width)
            .background(Color.favsCanvas)
            .navigationTitle(isWide ? "" : String(localized: "Ask Favs"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(isWide ? .hidden : .automatic, for: .navigationBar)
            .navigationDestination(for: Place.self) { PlaceDetailView(place: $0) }
            .onAppear { location.request(); PlacePicker.prewarm(); askPrefill() }
            .onChange(of: prefill) { askPrefill() }
            .sheet(isPresented: $showsPreferences) {
                NavigationStack { PreferencesForm() }
            }
        }
    }

    private var cityRegion: MKCoordinateRegion? {
        city.map { MKCoordinateRegion(center: $0.center.clLocation,
                                      span: MKCoordinateSpan(latitudeDelta: 0.06, longitudeDelta: 0.06)) }
    }

    private var conversation: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let asked {
                    Text(asked).font(.title3.weight(.semibold))
                }
                if isThinking {
                    HStack(spacing: 8) {
                        ProgressView()
                        if answer == nil {
                            Text("Looking through \(city?.name ?? "the city")…")
                        } else {
                            Text("Choosing the best ones…")
                        }
                    }
                    .foregroundStyle(.secondary)
                    // First candidates while the model picks and explains.
                    if let answer { results(answer) }
                } else if let answer {
                    results(answer)
                } else {
                    intro
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) { inputBar }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !preferences.isAnswered {
                PreferencesCard { showsPreferences = true }
            }
            Text("What are you in the mood for in \(city?.name ?? "the city")?")
                .font(.title3.weight(.semibold))
            ForEach(suggestions, id: \.self) { s in
                Button { send(s) } label: {
                    Label(s, systemImage: "sparkles")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemBackground)))
                }
                .buttonStyle(.plain)
            }
            if let status = PlacePicker.modelStatus {
                Text(status).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private func results(_ answer: PickerAnswer) -> some View {
        if let intro = answer.intro { Text(intro) }
        if answer.picks.isEmpty {
            ContentUnavailableView("Nothing found", systemImage: "magnifyingglass",
                                   description: Text("Try asking differently, or pick another city in Explore."))
        }
        ForEach(Array(answer.picks.enumerated()), id: \.element.id) { i, pick in
            NavigationLink(value: pick.candidate.place) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: Spacing.sm) {
                        if isWide { NumberBadge(number: i + 1) }
                        PlaceRow(place: pick.candidate.place)
                    }
                    if let reason = pick.reason {
                        Text(reason).font(.subheadline)
                    }
                    if case .open(let closes) = pick.candidate.openState {
                        Text("Open until \(closes)").font(.caption).foregroundStyle(.green)
                    }
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemBackground)))
                .overlay {
                    if isWide && selection == pick.candidate.place.id {
                        RoundedRectangle(cornerRadius: 12).strokeBorder(Color.favsAccent, lineWidth: 2)
                    }
                }
            }
            .buttonStyle(.plain)
        }
        if !answer.usedModel, let status = PlacePicker.modelStatus {
            Text(status).font(.footnote).foregroundStyle(.secondary)
        }
    }

    private var inputBar: some View {
        HStack(spacing: 8) {
            TextField("Find me a place for…", text: $request, axis: .vertical)
                .lineLimit(1...3)
                .focused($focused)
                .submitLabel(.send)
                .onSubmit { send(request) }
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(Capsule().fill(Color(.secondarySystemBackground)))
            Button { send(request) } label: {
                Image(systemName: "arrow.up.circle.fill").font(.title)
            }
            .disabled(request.trimmingCharacters(in: .whitespaces).isEmpty || isThinking)
            .accessibilityLabel("Ask")
        }
        .padding(.horizontal).padding(.vertical, 8)
        .background(.bar)
    }

    private func askPrefill() {
        guard !prefill.isEmpty else { return }
        let text = prefill
        prefill = ""
        send(text)
    }

    private func send(_ text: String) {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isThinking, let city else { return }
        focused = false
        request = ""
        asked = text
        answer = nil
        selection = nil
        isThinking = true
        let places = catalog.places(in: city.id)
        let here = location.location
        question += 1
        let current = question
        let work = Task {
            let result = await PlacePicker.answer(text, places: places, cityName: city.name, here: here,
                                                  onDraft: { if question == current, isThinking { answer = $0 } })
            guard question == current, isThinking else { return }
            answer = result
            isThinking = false
        }
        // A busy or cold model can take very long: the places already on screen become the answer.
        Task {
            try? await Task.sleep(for: .seconds(20))
            guard question == current, isThinking, answer != nil else { return }
            isThinking = false
            work.cancel()
        }
    }
}

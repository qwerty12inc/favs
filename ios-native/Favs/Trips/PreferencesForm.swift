import SwiftUI

/// The questions Ask asks once: when your day starts, how many places a day, how you get around,
/// what you like, food restrictions.
struct PreferencesForm: View {
    @Environment(PreferencesStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    /// Shown as the sheet's main button. "Save" from Profile, "Continue" before planning a trip.
    var doneTitle: LocalizedStringKey = "Save"
    var onDone: (() -> Void)?

    var body: some View {
        @Bindable var store = store
        Form {
            Section {
                Text("A few quick questions so Favs can suggest places and plan days that fit you.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Section("When does your day start?") {
                ForEach(TravelPreferences.DayStart.allCases) { option in
                    choice(option.title, subtitle: option.subtitle,
                           selected: store.preferences.dayStart == option) { store.preferences.dayStart = option }
                }
            }
            Section("How many places a day?") {
                Picker("Pace", selection: $store.preferences.pace) {
                    ForEach(TravelPreferences.Pace.allCases) { Text("\($0.title) · \($0.placesPerDay)").tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
            }
            Section("How do you get around?") {
                ForEach(TravelPreferences.Transport.allCases) { option in
                    choice(option.title, selected: store.preferences.transport == option) {
                        store.preferences.transport = option
                    }
                }
            }
            Section("What do you enjoy?") {
                ForEach(TravelPreferences.Interest.allCases) { interest in
                    let on = store.preferences.interests.contains(interest)
                    Button {
                        if on { store.preferences.interests.remove(interest) } else { store.preferences.interests.insert(interest) }
                    } label: {
                        HStack {
                            Text(interest.title).foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: on ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(on ? Color.accentColor : .secondary)
                        }
                    }
                    .tint(.primary)
                }
            }
            Section("Any food restrictions?") {
                Picker("Diet", selection: $store.preferences.diet) {
                    ForEach(TravelPreferences.Diet.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
            }
        }
        .favsReadableWidth()
        .navigationTitle("About you")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(doneTitle) {
                    store.markAnswered()
                    if let onDone { onDone() } else { dismiss() }
                }
            }
        }
    }

    private func choice(_ title: String, subtitle: String? = nil, selected: Bool,
                        action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).foregroundStyle(.primary)
                    if let subtitle { Text(subtitle).font(.caption).foregroundStyle(.secondary) }
                }
                Spacer()
                if selected { Image(systemName: "checkmark").foregroundStyle(Color.accentColor) }
            }
        }
        .tint(.primary)
    }
}

/// Card at the top of Ask until the questions are answered.
struct PreferencesCard: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: "person.text.rectangle").font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Tell Favs about you").font(.headline)
                    Text("Early bird or night owl? 5 quick taps for better picks and trip plans.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.accentColor.opacity(0.12)))
        }
        .buttonStyle(.plain)
    }
}

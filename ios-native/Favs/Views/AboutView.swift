import SwiftUI

/// Links and version shown at the bottom of the Profile tab.
struct AboutSections: View {

    var body: some View {
        Section("About Favs") {
            Text("Favs is a guide to specialty coffee, food and good places in European cities, picked by locals.")
            Link(destination: URL(string: "mailto:info@favs.club?subject=New%20place%20for%20Favs")!) {
                Label("Suggest a place", systemImage: "plus.circle")
            }
            Link(destination: URL(string: "mailto:info@favs.club?subject=Favs%20feedback")!) {
                Label("Send feedback", systemImage: "envelope")
            }
            Link(destination: URL(string: "https://favs.website")!) {
                Label("favs.website", systemImage: "globe")
            }
            Link(destination: URL(string: "https://favs.website/privacy")!) {
                Label("Privacy policy", systemImage: "hand.raised")
            }
        }
        Section {
            Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                .foregroundStyle(.secondary)
        }
    }
}

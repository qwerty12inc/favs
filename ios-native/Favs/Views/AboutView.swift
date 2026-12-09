import SwiftUI

struct AboutView: View {
    @Environment(CatalogStore.self) private var catalog
    @AppStorage("explore.jumpCityID") private var jumpCityID = ""
    @AppStorage("root.tab") private var tab = "explore"

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Favs is a guide to specialty coffee, food and good places in European cities, picked by locals.")
                }
                if !catalog.cities.isEmpty {
                    Section("Cities") {
                        ForEach(catalog.cities.sorted { $0.name < $1.name }) { c in
                            Button {
                                jumpCityID = c.id
                                tab = "explore"
                            } label: {
                                HStack {
                                    Text(c.name).foregroundStyle(.primary)
                                    Spacer()
                                    Text("\(catalog.places(in: c.id).count)").foregroundStyle(.secondary)
                                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                                }
                            }
                        }
                    }
                }
                Section {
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
            .navigationTitle("About")
        }
    }
}

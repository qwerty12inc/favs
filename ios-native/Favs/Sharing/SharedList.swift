import Foundation

/// A list of places sent as a link: https://favs.website/l?n=Paris%20favourites&c=paris&p=<ids>
/// Opens in Favs (Universal Link, or favs://l?… from the web page); the web page offers the app otherwise.
/// Everything is in the link itself, so nothing is stored on a server.
struct SharedList: Identifiable, Equatable {
    var name: String
    var cityID: String?
    var placeIDs: [String]
    var id: String { placeIDs.joined(separator: ",") }

    static let host = "favs.website"
    static let path = "/l"

    var url: URL {
        var c = URLComponents()
        c.scheme = "https"
        c.host = Self.host
        c.path = Self.path
        var items = [URLQueryItem(name: "n", value: name)]
        if let cityID { items.append(URLQueryItem(name: "c", value: cityID)) }
        if let packed = Self.pack(placeIDs) {
            items.append(URLQueryItem(name: "p", value: packed))
        } else {
            items.append(URLQueryItem(name: "ids", value: placeIDs.joined(separator: ",")))
        }
        c.queryItems = items
        return c.url!
    }

    init(name: String, cityID: String?, placeIDs: [String]) {
        self.name = name
        self.cityID = cityID
        self.placeIDs = placeIDs
    }

    init?(url: URL) {
        guard let c = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        let isWeb = (c.scheme == "https" || c.scheme == "http") && c.host?.hasSuffix(Self.host) == true && c.path == Self.path
        let isApp = c.scheme == "favs" && (c.host == "l" || c.path == Self.path)
        guard isWeb || isApp else { return nil }
        let items = c.queryItems ?? []
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }

        var ids: [String] = []
        if let packed = value("p") { ids = Self.unpack(packed) }
        if let plain = value("ids") { ids += plain.split(separator: ",").map(String.init) }
        guard !ids.isEmpty else { return nil }
        self.init(name: value("n") ?? String(localized: "Places"), cityID: value("c"), placeIDs: ids)
    }

    // MARK: Compact ids: place ids are UUIDs, 16 bytes each, sent as base64url (22 characters per place).

    private static func pack(_ ids: [String]) -> String? {
        var data = Data()
        for id in ids {
            guard let uuid = UUID(uuidString: id) else { return nil }
            withUnsafeBytes(of: uuid.uuid) { data.append(contentsOf: $0) }
        }
        return data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func unpack(_ text: String) -> [String] {
        var base64 = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
        guard let data = Data(base64Encoded: base64), data.count % 16 == 0 else { return [] }
        return stride(from: 0, to: data.count, by: 16).map { offset in
            let bytes = Array(data[offset..<offset + 16])
            let uuid = UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                                   bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
            // Catalog ids are lowercase.
            return uuid.uuidString.lowercased()
        }
    }
}

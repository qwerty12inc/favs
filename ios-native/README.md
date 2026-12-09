# Favs for iOS (native SwiftUI)

Native rewrite of the Favs app. No Expo, no own backend, no account required.

- **Content** comes from `catalog.json`: a copy is bundled in the app, and on launch the app downloads a fresher one
  from Firebase Storage (`catalog/catalog.json` in project `favs-85f44`) and caches it.
  New cities, places and guides ship without an App Store update.
- **Saved places** are stored on the device.
- **Screens**: Explore (map / list per city, category filter), place card (photos, description, hours, route, website,
  Instagram, share), Guides, Saved, About.

## Build

Requires Xcode 26+ and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
cd ios-native
xcodegen generate
open Favs.xcodeproj
```

Set your team in Signing & Capabilities (bundle id `website.favs.app`), then run on a simulator or device.

## Content

`scripts/export-catalog.mjs` exports places and cities from Firestore into `catalog.json` and can upload it to Storage.
See the header of the script for usage.

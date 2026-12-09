# Favs for iOS (native SwiftUI)

Native rewrite of the Favs app. No Expo, no own backend. An account is optional.

- **Content** comes from `catalog.json`: a copy is bundled in the app, and on launch the app downloads a fresher one
  from Firebase Storage (`catalog/catalog.json` in project `favs-85f44`) and caches it.
  New cities, places and guides ship without an App Store update.
- **Saved places** are stored on the device. With an account they are also kept in Firestore at `users/{uid}`
  (`{favorites: [placeID], updatedAt}`) and synced between devices; on sign-in the phone's list is merged into the account.
- **Account** (Profile tab): Sign in with Apple or Google via Firebase Auth, sign out, delete account. Deleting removes
  the Firestore document and the Firebase user and revokes the Apple token (needs the Sign in with Apple key in the
  Firebase Apple provider's OAuth code flow settings). Firestore rules are in `docs/firestore.rules`.
- **Screens**: Explore (map / list per city, category filter), place card (photos, description, hours, route, website,
  Instagram, share), Guides, Saved, Profile.

## Build

Requires Xcode 26+ and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
cd ios-native
xcodegen generate
open Favs.xcodeproj
```

Signing uses team qwerty12, inc. (`5CGZT89FJT`), bundle id `website.favs.app`. Xcode fetches Firebase and GoogleSignIn through Swift Package Manager on first open.

## Content

`scripts/export-catalog.mjs` exports places and cities from Firestore into `catalog.json` and can upload it to Storage.
See the header of the script for usage.

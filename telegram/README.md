# Favs Telegram mini app

Mini app for [@favsappbot](https://t.me/favsappbot). Replaces the 2024 app (grusha229/favs-telegram), which used the dead `favs.site/api/v1`.

- Static Vite + React + Leaflet app. Places come from the published catalog (`catalog/catalog.json` in Firebase Storage `favs-85f44`), same as the iOS app.
- `functions/api/catalog.ts` is a Cloudflare Pages Function that proxies the catalog (the bucket sends no CORS headers) and caches it for 10 minutes.
- Saved places: Telegram CloudStorage (keys `fav0`, `fav1`, …), localStorage outside Telegram.
- Deep link to a place: `https://t.me/favsappbot?startapp=p_<place id without dashes>` (needs the bot's Main Mini App set in BotFather).
- Map tiles: OpenStreetMap (attribution required, light use only).

## Develop

```
npm ci
npm run dev      # /api/catalog is proxied to Firebase by vite.config.ts
npm run build    # → dist/
```

## Deploy (Cloudflare Pages)

Pages project `favs-telegram`: root `telegram`, build command `npm ci && npm run build`, output `dist`, env `SKIP_DEPENDENCY_INSTALL=1` (the repo root has a yarn project that Pages would otherwise try to install).

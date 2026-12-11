# favs.website

Static site for favs.website, hosted on Cloudflare Pages (moved off Tilda in December 2026).

- `src/*.html` — page bodies. Edit these, then run `python3 build.py` to regenerate `public/`.
- `public/` — the deployed site (Pages build output directory). Commit it after building.
- `functions/api/subscribe.js` — newsletter form endpoint, writes to the D1 database bound as `DB`.
- `migrations/` — D1 schema.

Cloudflare Pages settings: root directory `website`, build command empty, output directory `public`.
Old Tilda URLs are kept: /privacy (used by App Store Connect), /terms, /eula, /cookie, /refund, /contacts.
The Meta Pixel (ID in `public/assets/consent.js`) loads only after the visitor accepts cookies.

Export subscribers: `npx wrangler d1 execute favs-site --remote --command "SELECT * FROM subscribers"`.

Home page: `tilda/index.html` is the original Tilda design (Tilda export, December 2026) with updated text. `build.py` copies it to `public/index.html`.
Its assets are in `public/t/` (Tilda CSS/JS/images, self-hosted fonts, city photos from Unsplash with credits in `public/t/cities/credits.csv`).
Newsletter forms on it post to `/api/subscribe` via `public/t/favs-forms.js`; cookie banner and Meta Pixel come from `public/assets/consent.js`.

// Pure helpers of the catalog publisher: no network, covered by test/lib.test.mjs.
//
// A patch is a JSON file in catalog-patches/ that says what to change in the live catalog:
// {
//   "version": 1,
//   "description": "75 Moscow places",
//   "approvedBy": "Nikolai, 2026-12-27",     // required for mode "publish"
//   "mode": "publish" | "check",             // "check": look places up in Google, change nothing
//   "addCities":   [ {id, name, center, ...} ],          // skipped if the id exists
//   "updateCities":[ {id, ...fields to set} ],
//   "addPlaces":   [ {id, name, city, category, ...} ],  // skipped if a duplicate exists
//   "updatePlaces":[ {id, ...fields to set; null removes a field} ],
//   "removePlaceIds": [ "id", ... ],
//   "addGuides":   [ {id, ...} ], "updateGuides": [...], "removeGuideIds": [...],
//   "allowShrink": false                     // allow losing more than 2% of places
// }

export const CATEGORIES = ["food", "drinks", "stay", "culture", "shop"];

const norm = (s) =>
  String(s ?? "")
    .normalize("NFKD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase()
    .replace(/[^a-z0-9а-яё]+/g, " ")
    .trim();

export const nameKey = (p) => `${p.city}|${norm(p.name)}`;

function setFields(target, fields) {
  for (const [k, v] of Object.entries(fields)) {
    if (k === "id") continue;
    if (v === null) delete target[k];
    else target[k] = v;
  }
}

function upsertList(list, adds = [], updates = [], removeIds = [], log, kind) {
  const byId = new Map(list.map((x) => [x.id, x]));
  for (const a of adds) {
    if (byId.has(a.id)) { log.push(`skip ${kind} ${a.id}: exists`); continue; }
    list.push(a); byId.set(a.id, a); log.push(`add ${kind} ${a.id}`);
  }
  for (const u of updates) {
    const t = byId.get(u.id);
    if (!t) { log.push(`miss ${kind} ${u.id}: not found`); continue; }
    setFields(t, u); log.push(`update ${kind} ${u.id}`);
  }
  const rm = new Set(removeIds);
  const kept = list.filter((x) => !rm.has(x.id));
  for (const id of rm) log.push(byId.has(id) ? `remove ${kind} ${id}` : `miss ${kind} ${id}: not found`);
  return kept;
}

/** Applies a patch to a copy of the catalog. Returns {catalog, log, added, skipped}. */
export function applyPatch(live, patch) {
  const c = structuredClone(live);
  const log = [];
  c.cities = upsertList(c.cities ?? [], patch.addCities, patch.updateCities, [], log, "city");

  // Places: drop duplicates of live places by id, Google place id, or name within the city.
  const byGid = new Map(), byName = new Map(), ids = new Set();
  for (const p of c.places) {
    ids.add(p.id);
    if (p.googlePlaceId) byGid.set(p.googlePlaceId, p);
    byName.set(nameKey(p), p);
  }
  let added = 0, skipped = 0;
  const remap = new Map(); // id of a skipped duplicate -> id of the place already in the catalog
  for (const p of patch.addPlaces ?? []) {
    const dup = ids.has(p.id) ? "id" : p.googlePlaceId && byGid.has(p.googlePlaceId) ? "googlePlaceId" : byName.has(nameKey(p)) ? "name" : null;
    if (dup) {
      const known = dup === "id" ? null : dup === "googlePlaceId" ? byGid.get(p.googlePlaceId) : byName.get(nameKey(p));
      if (known) remap.set(p.id, known.id);
      skipped++; log.push(`skip place ${p.name} (${p.city}): same ${dup}${known ? ` as ${known.name}` : ""}`);
      continue;
    }
    c.places.push(p); ids.add(p.id); added++;
    if (p.googlePlaceId) byGid.set(p.googlePlaceId, p);
    byName.set(nameKey(p), p);
  }
  log.push(`added ${added} places, skipped ${skipped}`);
  c.places = upsertList(c.places, [], patch.updatePlaces, patch.removePlaceIds, log, "place");
  // Guides point at places: follow the duplicates to the places that stay.
  const fix = (ids) => ids?.map((id) => remap.get(id) ?? id);
  const fixGuide = (g) => ({ ...g, ...(g.placeIDs && { placeIDs: fix(g.placeIDs) }), ...(g.days && { days: g.days.map((d) => ({ ...d, placeIDs: fix(d.placeIDs) })) }) });
  c.guides = upsertList(c.guides ?? [], (patch.addGuides ?? []).map(fixGuide), (patch.updateGuides ?? []).map(fixGuide), patch.removeGuideIds, log, "guide");
  if (!c.guides.length) delete c.guides;
  recomputeCategories(c);
  return { catalog: c, log, added, skipped };
}

/** cities[].categories lists exactly the categories present in the city, keeping existing labels. */
export function recomputeCategories(c) {
  const present = new Map();
  for (const p of c.places) {
    if (!present.has(p.city)) present.set(p.city, new Set());
    present.get(p.city).add(p.category);
  }
  for (const city of c.cities) {
    const have = present.get(city.id) ?? new Set();
    const old = new Map((city.categories ?? []).map((x) => [x.name, x]));
    city.categories = CATEGORIES.filter((k) => have.has(k)).map((k) => old.get(k) ?? { name: k, labels: [] });
  }
}

/** Problems that must stop a publish. */
export function validate(c, live, patch = {}) {
  const errors = [];
  const cityIds = new Set(c.cities.map((x) => x.id));
  const seen = new Set();
  for (const p of c.places) {
    const where = `${p.name ?? "?"} (${p.id ?? "no id"})`;
    if (!p.id || !p.name) errors.push(`place without id or name: ${where}`);
    if (seen.has(p.id)) errors.push(`duplicate id: ${where}`);
    seen.add(p.id);
    if (!cityIds.has(p.city)) errors.push(`unknown city "${p.city}": ${where}`);
    if (!CATEGORIES.includes(p.category)) errors.push(`bad category "${p.category}": ${where}`);
    const ll = p.coordinates;
    if (!ll || !Number.isFinite(ll.latitude) || !Number.isFinite(ll.longitude)) errors.push(`no coordinates: ${where}`);
    if (p.googlePlaceId?.startsWith("places/")) errors.push(`googlePlaceId has "places/" prefix: ${where}`);
  }
  for (const city of c.cities) if (!city.center) errors.push(`city without center: ${city.id}`);
  for (const g of c.guides ?? []) {
    const ids = [...(g.placeIDs ?? []), ...(g.days ?? []).flatMap((d) => d.placeIDs ?? [])];
    const missing = [...new Set(ids)].filter((id) => !seen.has(id));
    if (missing.length) errors.push(`guide ${g.id} points at missing places: ${missing.join(", ")}`);
    if (g.city && !cityIds.has(g.city)) errors.push(`guide ${g.id}: unknown city "${g.city}"`);
  }
  const lost = live.places.length - c.places.length;
  if (!patch.allowShrink && lost > live.places.length * 0.02)
    errors.push(`would lose ${lost} of ${live.places.length} places (over 2%); set "allowShrink": true in the patch if intended`);
  return errors;
}

/** Text Search query for a place to check. */
export const searchQuery = (p, cityName) => [p.name, p.address || cityName].filter(Boolean).join(", ");

/** Metres between two {latitude, longitude}. */
export function distance(a, b) {
  const R = 6371000, rad = Math.PI / 180;
  const dLat = (b.latitude - a.latitude) * rad, dLng = (b.longitude - a.longitude) * rad;
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(a.latitude * rad) * Math.cos(b.latitude * rad) * Math.sin(dLng / 2) ** 2;
  return 2 * R * Math.asin(Math.sqrt(h));
}

/** 0..1 similarity of two names (shared word share). */
export function nameSimilarity(a, b) {
  const A = new Set(norm(a).split(" ").filter(Boolean)), B = new Set(norm(b).split(" ").filter(Boolean));
  if (!A.size || !B.size) return 0;
  let n = 0;
  for (const w of A) if (B.has(w)) n++;
  return n / Math.min(A.size, B.size);
}

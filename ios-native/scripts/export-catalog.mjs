// Exports places and cities from the old Firestore (project favs-85f44) into the
// catalog.json format the iOS app reads (see Favs/Models/Catalog.swift).
//
// Usage (on a machine signed in to the Google account that owns the Firebase project):
//   gcloud auth application-default login
//   cd ios-native/scripts && npm install firebase-admin
//   node export-catalog.mjs > ../Favs/Resources/catalog.json
//
// Add --upload to also publish it to Storage at catalog/catalog.json,
// which is where the app looks for fresh content on launch.
import { initializeApp, applicationDefault } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import { getStorage } from "firebase-admin/storage";

const UPLOAD = process.argv.includes("--upload");
const BUCKET = "favs-85f44.appspot.com";
initializeApp({ credential: applicationDefault(), projectId: "favs-85f44", storageBucket: BUCKET });
const db = getFirestore();
const bucket = getStorage().bucket();

// Only http(s) URLs that Swift's URL decoder accepts: one bad URL would make the whole catalog undecodable.
const url = (s) => {
  if (typeof s !== "string" || !/^https?:\/\//i.test(s.trim())) return undefined;
  try { return new URL(s.trim()).href; } catch { return undefined; }
};
const text = (s) => (typeof s === "string" && s.trim() ? s.trim() : undefined);
const cityID = (s) => s.trim().toLowerCase();

// Photos are referenced by Storage path; keep only the ones whose file really exists.
// The bucket allows public reads, so plain links work and nothing in Storage has to be changed.
const [files] = await bucket.getFiles();
const existing = new Set(files.map((f) => f.name));
const photoURL = (path) => {
  if (!path || !existing.has(path)) return undefined;
  return `https://firebasestorage.googleapis.com/v0/b/${BUCKET}/o/${encodeURIComponent(path)}?alt=media`;
};

const citiesSnap = await db.collection("cities").get();
const cities = citiesSnap.docs
  .map((d) => {
    const c = d.data();
    return {
      id: cityID(c.name ?? d.id),
      name: c.name ?? d.id,
      center: { latitude: c.center.latitude, longitude: c.center.longitude },
      imageURL: photoURL(c.image_url),
      categories: (c.categories ?? []).map((k) => ({ name: k.name.toLowerCase(), labels: k.labels ?? [] })),
    };
  })
  .sort((a, b) => a.name.localeCompare(b.name));

const placesSnap = await db.collection("places").get();
const places = [];
for (const d of placesSnap.docs) {
  const p = d.data();
  const g = p.google_maps_info ?? {};
  const lat = p.coordinates?.latitude;
  const lng = p.coordinates?.longitude;
  if (lat == null || lng == null) { console.error(`skip ${d.id}: no coordinates`); continue; }
  const links = (p.links ?? []).map(url).filter(Boolean);
  const social = /(^|\.)(facebook|instagram|twitter|x|tiktok|youtube|goo|google)\.(com|gl)$/;
  const hours = p.opening_info?.length ? p.opening_info : g.opening_info;
  const photos = (g.photo_ref_list ?? []).map(photoURL).filter(Boolean);
  places.push({
    id: p.id ?? d.id,
    name: p.name.trim(),
    city: cityID(p.city),
    category: (p.category ?? "food").toLowerCase(),
    labels: p.labels ?? [],
    description: text(p.description),
    address: text(p.address) ?? text(g.formatted_address),
    coordinates: { latitude: lat, longitude: lng },
    website: url(p.website) ?? url(g.website) ?? links.find((l) => !social.test(new URL(l).hostname)),
    instagram: text(p.instagram) ?? links.find((l) => /(^|\.)instagram\.com$/.test(new URL(l).hostname)),
    googleMapsURL: url(p.location_url) ?? url(g.location_url),
    openingHours: hours?.length ? hours : undefined,
    photos: photos.length ? photos : undefined,
  });
}

const catalog = { version: Math.floor(Date.now() / 1000), updatedAt: new Date().toISOString(), cities, places, guides: [] };
const json = JSON.stringify(catalog, null, 2);
process.stdout.write(json + "\n");
console.error(`exported ${cities.length} cities, ${places.length} places, ${places.filter((p) => p.photos).length} with photos`);

if (UPLOAD) {
  await bucket.file("catalog/catalog.json").save(json, { contentType: "application/json", metadata: { cacheControl: "no-cache" } });
  console.error("uploaded to catalog/catalog.json");
}

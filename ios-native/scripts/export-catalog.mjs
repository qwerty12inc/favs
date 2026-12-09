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
import { randomUUID } from "node:crypto";

const BUCKET = "favs-85f44.appspot.com";
initializeApp({ credential: applicationDefault(), projectId: "favs-85f44", storageBucket: BUCKET });
const db = getFirestore();
const bucket = getStorage().bucket();

const downloadURL = async (file) => {
  const [meta] = await file.getMetadata();
  let token = meta.metadata?.firebaseStorageDownloadTokens?.split(",")[0];
  if (!token) {
    token = randomUUID();
    await file.setMetadata({ metadata: { firebaseStorageDownloadTokens: token } });
  }
  return `https://firebasestorage.googleapis.com/v0/b/${BUCKET}/o/${encodeURIComponent(file.name)}?alt=media&token=${token}`;
};

const photosFor = async (city, id) => {
  for (const prefix of [`${city}/${id}/`, `places/${city}/${id}/`, `${id}/`]) {
    const [files] = await bucket.getFiles({ prefix });
    const images = files.filter((f) => /\.(jpe?g|png|webp|heic)$/i.test(f.name));
    if (images.length) return Promise.all(images.map(downloadURL));
  }
  return [];
};

const url = (s) => (typeof s === "string" && /^https?:\/\//.test(s) ? s : undefined);

const citiesSnap = await db.collection("cities").get();
const cities = citiesSnap.docs.map((d) => {
  const c = d.data();
  return {
    id: c.name ?? d.id,
    name: c.name ?? d.id,
    center: { latitude: c.center?.latitude ?? c.center?._latitude, longitude: c.center?.longitude ?? c.center?._longitude },
    imageURL: url(c.imageURL),
    categories: (c.categories ?? []).map((k) => ({ name: k.name, labels: k.labels ?? [] })),
  };
});

const placesSnap = await db.collection("places").get();
const places = [];
for (const d of placesSnap.docs) {
  const p = d.data();
  const g = p.googleMapsInfo ?? {};
  const lat = p.coordinates?.latitude ?? p.coordinates?._latitude;
  const lng = p.coordinates?.longitude ?? p.coordinates?._longitude;
  if (lat == null || lng == null) { console.error(`skip ${d.id}: no coordinates`); continue; }
  const id = p.id ?? d.id;
  const photos = (p.photosUrl ?? []).filter(url);
  places.push({
    id,
    name: p.name,
    city: p.city,
    category: p.category ?? "coffee",
    labels: p.labels ?? [],
    description: p.description || undefined,
    address: g.formattedAddress || p.address || undefined,
    coordinates: { latitude: lat, longitude: lng },
    website: url(p.website) ?? url(g.website),
    instagram: p.instagram || undefined,
    googleMapsURL: url(g.locationURL),
    openingHours: g.openingInfo?.length ? g.openingInfo : undefined,
    photos: photos.length ? photos : await photosFor(p.city, id),
  });
}

const catalog = { version: Math.floor(Date.now() / 1000), updatedAt: new Date().toISOString(), cities, places, guides: [] };
const json = JSON.stringify(catalog, null, 2);
process.stdout.write(json + "\n");
console.error(`exported ${cities.length} cities, ${places.length} places`);

if (process.argv.includes("--upload")) {
  await bucket.file("catalog/catalog.json").save(json, { contentType: "application/json", metadata: { cacheControl: "no-cache" } });
  console.error("uploaded to catalog/catalog.json");
}

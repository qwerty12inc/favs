// Applies catalog patches (catalog-patches/*.json) to the live catalog in Firebase Storage.
//   node run.mjs catalog-patches/x.json ...   handle these patches
//   node run.mjs --changed                    handle patches added or changed in the last push (GitHub Actions)
//   --dry-run                                 never upload, only write the report
// A patch is applied once: its report goes to catalog-patches/reports/<name>.report.json, and a patch with a
// successful report is skipped (a failed one is retried when the patch file is pushed again). Needs Google application default credentials (keyless in GitHub Actions).
import { readFileSync, writeFileSync, existsSync, mkdirSync } from "node:fs";
import { basename, join, resolve } from "node:path";
import { execSync } from "node:child_process";
import { Storage } from "@google-cloud/storage";
import { GoogleAuth } from "google-auth-library";
import { applyPatch, validate, searchQuery, distance, nameSimilarity } from "./lib.mjs";

const BUCKET = "favs-85f44.appspot.com";
const OBJECT = "catalog/catalog.json";
const PROJECT = "favs-85f44";
const ROOT = resolve(import.meta.dirname, "../../..");
const REPORTS = join(ROOT, "catalog-patches/reports");

const args = process.argv.slice(2);
const dryRun = args.includes("--dry-run");
let files = args.filter((a) => !a.startsWith("--"));
if (args.includes("--changed")) {
  const before = process.env.BEFORE_SHA;
  const range = before && !/^0+$/.test(before) ? `${before} HEAD` : "HEAD~1 HEAD";
  let out = "";
  try { out = execSync(`git diff --name-only --diff-filter=AM ${range} -- catalog-patches`, { cwd: ROOT }).toString(); }
  catch { out = execSync(`git ls-files catalog-patches`, { cwd: ROOT }).toString(); }
  files = out.split("\n").filter((f) => /^catalog-patches\/[^/]+\.json$/.test(f));
}
files = files.map((f) => resolve(ROOT, f)).filter((f) => !f.includes("/reports/"));
if (!files.length) { console.log("no patches to handle"); process.exit(0); }

const storage = new Storage({ projectId: PROJECT });
const file = storage.bucket(BUCKET).file(OBJECT);
mkdirSync(REPORTS, { recursive: true });
let failed = false;

for (const path of files) {
  const name = basename(path, ".json");
  const reportPath = join(REPORTS, `${name}.report.json`);
  if (existsSync(reportPath) && JSON.parse(readFileSync(reportPath, "utf8")).ok) { console.log(`${name}: already applied, skip`); continue; }
  const patch = JSON.parse(readFileSync(path, "utf8"));
  const report = { patch: `catalog-patches/${name}.json`, mode: patch.mode, startedAt: new Date().toISOString(), dryRun };
  try {
    if (patch.mode === "check") Object.assign(report, await check(patch));
    else if (patch.mode === "publish") Object.assign(report, await publish(patch));
    else throw new Error(`unknown mode "${patch.mode}" (use "publish" or "check")`);
    report.ok = true;
  } catch (e) {
    report.ok = false; report.error = String(e.message ?? e); failed = true;
  }
  report.finishedAt = new Date().toISOString();
  writeFileSync(reportPath, JSON.stringify(report, null, 2) + "\n");
  console.log(`${name}: ${report.ok ? "ok" : "FAILED: " + report.error}`);
  if (report.summary) console.log(report.summary);
}
process.exit(failed ? 1 : 0);

async function readLive() {
  const [meta] = await file.getMetadata();
  const [buf] = await file.download();
  return { live: JSON.parse(buf.toString("utf8")), generation: meta.generation };
}

async function publish(patch) {
  if (!patch.approvedBy) throw new Error('a publish patch needs "approvedBy" (who approved it and when)');
  const { live, generation } = await readLive();
  const { catalog, log, added, skipped } = applyPatch(live, patch);
  const errors = validate(catalog, live, patch);
  const counts = (c) => ({ cities: c.cities.length, places: c.places.length, guides: (c.guides ?? []).length });
  const out = { before: counts(live), after: counts(catalog), added, skipped, log };
  if (errors.length) throw Object.assign(new Error(`validation failed: ${errors.slice(0, 20).join("; ")}`), { out });
  catalog.version = Math.floor(Date.now() / 1000);
  catalog.updatedAt = new Date().toISOString();
  out.version = catalog.version;
  const stamp = catalog.updatedAt.replace(/[:.]/g, "-");
  out.backup = `catalog/backup-${stamp}.json`;
  out.summary = `${out.before.places} -> ${out.after.places} places, ${out.after.cities} cities, ${out.after.guides} guides`;
  if (dryRun) { out.backup = null; return out; }
  await storage.bucket(BUCKET).file(OBJECT).copy(storage.bucket(BUCKET).file(out.backup));
  // Overwrite only if nobody changed the catalog since we read it.
  await file.save(JSON.stringify(catalog), {
    contentType: "application/json",
    metadata: { cacheControl: "no-cache" },
    preconditionOpts: { ifGenerationMatch: generation },
    resumable: false,
  });
  const check = await fetch(`https://firebasestorage.googleapis.com/v0/b/${BUCKET}/o/${encodeURIComponent(OBJECT)}?alt=media`, { cache: "no-store" });
  const served = await check.json();
  out.served = { version: served.version, places: served.places.length };
  if (served.version !== catalog.version) throw new Error(`uploaded, but the public URL serves version ${served.version}`);
  return out;
}

/** Looks places up with Places API (New) Text Search, cheap fields only. Changes nothing. */
async function check(patch) {
  const auth = new GoogleAuth({ scopes: ["https://www.googleapis.com/auth/cloud-platform"] });
  const token = await auth.getAccessToken();
  const { live } = await readLive();
  const cityName = new Map([...(live.cities ?? []), ...(patch.addCities ?? [])].map((c) => [c.id, c.name]));
  const fields = "places.id,places.displayName,places.businessStatus,places.location,places.googleMapsUri,places.formattedAddress";
  const results = [];
  for (const p of patch.addPlaces ?? []) {
    const body = { textQuery: searchQuery(p, cityName.get(p.city)), maxResultCount: 3 };
    if (p.coordinates) body.locationBias = { circle: { center: p.coordinates, radius: 2000 } };
    const r = await fetch("https://places.googleapis.com/v1/places:searchText", {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: `Bearer ${token}`, "X-Goog-User-Project": PROJECT, "X-Goog-FieldMask": fields },
      body: JSON.stringify(body),
    });
    if (!r.ok) throw new Error(`Places API ${r.status}: ${(await r.text()).slice(0, 300)}`);
    const best = ((await r.json()).places ?? [])
      .map((g) => ({ g, sim: nameSimilarity(p.name, g.displayName?.text), dist: p.coordinates && g.location ? distance(p.coordinates, g.location) : null }))
      .sort((a, b) => b.sim - a.sim || (a.dist ?? 1e9) - (b.dist ?? 1e9))[0];
    const row = { id: p.id, name: p.name, city: p.city };
    if (!best) row.verdict = "not_found";
    else {
      Object.assign(row, {
        googleName: best.g.displayName?.text, googlePlaceId: best.g.id, googleMapsURL: best.g.googleMapsUri,
        businessStatus: best.g.businessStatus, address: best.g.formattedAddress, coordinates: best.g.location,
        nameSimilarity: +best.sim.toFixed(2), distanceMeters: best.dist == null ? null : Math.round(best.dist),
      });
      row.verdict = best.sim < 0.5 || (best.dist ?? 0) > 1000 ? "doubtful_match" : best.g.businessStatus === "OPERATIONAL" ? "open" : (best.g.businessStatus ?? "unknown").toLowerCase();
    }
    results.push(row);
  }
  const tally = {};
  for (const r of results) tally[r.verdict] = (tally[r.verdict] ?? 0) + 1;
  return { requests: results.length, tally, results, summary: `${results.length} checked: ${JSON.stringify(tally)}` };
}

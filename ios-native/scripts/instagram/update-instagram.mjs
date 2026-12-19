// Reads the latest posts of the places' Instagram accounts and publishes
// https://storage.googleapis.com/favs-85f44-events/instagram.json for the app.
//   node update-instagram.mjs                 read and upload
//   node update-instagram.mjs --dry-run       same, but writes ./instagram.json instead of uploading
//   node update-instagram.mjs --limit 50      read at most 50 accounts this run (the others keep what they had)
// Needs FAVS_META_TOKEN (a Page token of the Favs page, linked to the favs.club Instagram account) and,
// for the upload, Google application default credentials.
// Meta's Business Discovery returns only business and creator accounts; personal or missing ones go to instagram-broken.csv.
import { writeFileSync } from "node:fs";
import { Storage } from "@google-cloud/storage";
import { accounts, merge, posts, queue } from "./lib.mjs";

const BUCKET = "favs-85f44-events", FILE = "instagram.json", GRAPH = "https://graph.facebook.com/v27.0";
const IG_USER = process.env.FAVS_IG_USER_ID || "17841464765041820"; // favs.club
const CATALOG = "https://firebasestorage.googleapis.com/v0/b/favs-85f44.appspot.com/o/catalog%2Fcatalog.json?alt=media";
const arg = (name, dflt) => { const i = process.argv.indexOf(name); return i > 0 ? Number(process.argv[i + 1]) : dflt; };
const DRY = process.argv.includes("--dry-run"), LIMIT = arg("--limit", Infinity);
const GAP_MS = arg("--gap", 18) * 1000;            // ~200 calls an hour, Meta's limit for one account
const BUDGET_MS = arg("--minutes", 330) * 60_000;  // stop in time to publish inside GitHub's 6-hour job limit
const TOKEN = process.env.FAVS_META_TOKEN;
if (!TOKEN) throw new Error("FAVS_META_TOKEN is not set");

const started = Date.now(), sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const FIELDS = (u) => `business_discovery.username(${u}){username,media.limit(6){id,caption,media_type,media_url,thumbnail_url,permalink,timestamp}}`;

// How long to wait when Meta's usage header says we are close to the limit.
function backoff(headers) {
  let wait = 0;
  for (const h of ["x-business-use-case-usage", "x-app-usage"]) {
    const raw = headers.get(h);
    if (!raw) continue;
    try {
      const j = JSON.parse(raw), rows = Array.isArray(j) ? j : Object.values(j).flat();
      for (const r of rows.length ? rows : [j]) {
        const top = Math.max(r.call_count || 0, r.total_time || 0, r.total_cputime || 0);
        if (top >= 90) wait = Math.max(wait, (r.estimated_time_to_regain_access || 10) * 60_000);
      }
    } catch {}
  }
  return wait;
}

async function read(username) {
  for (let attempt = 0; ; attempt++) {
    const r = await fetch(`${GRAPH}/${IG_USER}?fields=${encodeURIComponent(FIELDS(username))}`, { headers: { Authorization: `Bearer ${TOKEN}` }, signal: AbortSignal.timeout(30_000) });
    const wait = backoff(r.headers), j = await r.json().catch(() => ({}));
    if (wait) { console.log(`near Meta's limit, waiting ${Math.round(wait / 60_000)} min`); await sleep(wait); }
    if (!j.error) return { media: j.business_discovery?.media?.data || [] };
    const { code, error_subcode: sub, message } = j.error;
    if (code === 190 || code === 10 && !/user/i.test(message)) throw Object.assign(new Error(`token: ${message}`), { fatal: true });
    if ([4, 17, 32, 613, 80002].includes(code) && attempt < 3) { console.log(`rate limited (${code}), waiting 15 min`); await sleep(15 * 60_000); continue; }
    if (code === 110 || code === 100 || sub === 2207013) return { broken: message };
    if (attempt < 1) { await sleep(5_000); continue; }
    throw new Error(`${code}: ${message}`);
  }
}

const catalog = await (await fetch(CATALOG, { signal: AbortSignal.timeout(60_000) })).json();
const list = accounts(catalog.places || catalog);
const bucket = DRY ? null : new Storage({ projectId: "favs-85f44" }).bucket(BUCKET), file = bucket?.file(FILE);
let previous = null, generation = 0;
if (file && (await file.exists())[0]) {
  generation = (await file.getMetadata())[0].generation;
  previous = JSON.parse((await bucket.file(FILE, { generation }).download())[0]);
}
console.log(`${list.length} accounts in the catalog`);

const fresh = new Map(), broken = [], failed = [];
for (const a of queue(list, previous)) {
  if (fresh.size + broken.length + failed.length >= LIMIT) break;
  if (Date.now() - started > BUDGET_MS) { console.log("time is up, the rest waits for the next run"); break; }
  try {
    const t = Date.now(), res = await read(a.username);
    if (res.broken) { broken.push([a.username, a.placeIds.join(" "), res.broken]); fresh.set(a.username, { posts: [] }); }
    else fresh.set(a.username, { posts: posts(res.media, Date.now()) });
    await sleep(Math.max(0, GAP_MS - (Date.now() - t)));
  } catch (e) {
    if (e.fatal) throw e;
    failed.push(a.username);
    console.error(`FAIL ${a.username}: ${e.message}`);
  }
}

const data = merge(previous, fresh, list, Date.now());
const withPosts = [...fresh.values()].filter((f) => f.posts.length).length;
writeFileSync("instagram-broken.csv", ["username,placeIds,reason", ...broken.map((r) => r.map((x) => `"${String(x).replace(/"/g, '""')}"`).join(","))].join("\n") + "\n");
console.log(`read ${fresh.size}: ${withPosts} with posts from the last 60 days, ${broken.length} not business accounts or gone, ${failed.length} failed`);
if (DRY) {
  writeFileSync("instagram.json", JSON.stringify(data, null, 2));
  console.log(`dry run: ${data.accounts.length} accounts with posts in ./instagram.json`);
} else {
  await file.save(JSON.stringify(data), { resumable: false, contentType: "application/json", metadata: { cacheControl: "public, max-age=3600" }, preconditionOpts: { ifGenerationMatch: generation } });
  console.log(`published ${data.accounts.length} accounts with posts`);
}
if (failed.length > fresh.size) process.exitCode = 1;

// Pure helpers of the Instagram bot, tested in test/lib.test.mjs.
export const MAX_AGE_DAYS = 60, POSTS = 3, CAPTION = 200;

// "https://instagram.com/syracoffee?igshid=…" → "syracoffee". Not a profile link (a post, a reel, a tag) → null.
export function handle(url) {
  if (!url) return null;
  let u;
  try { u = new URL(/^https?:\/\//i.test(url) ? url : `https://${url.replace(/^@/, "instagram.com/")}`); } catch { return null; }
  if (!/(^|\.)instagram\.com$/i.test(u.hostname)) return null;
  const [first] = u.pathname.split("/").filter(Boolean);
  if (!first || ["p", "reel", "reels", "explore", "stories", "tv", "accounts"].includes(first.toLowerCase())) return null;
  const h = first.toLowerCase();
  return /^[a-z0-9._]{1,30}$/.test(h) ? h : null;
}

// Catalog → [{ username, placeIds }], one entry per account even when several places share it (a chain).
export function accounts(places) {
  const by = new Map();
  for (const p of places) {
    const h = handle(p.instagram);
    if (!h) continue;
    if (!by.has(h)) by.set(h, []);
    by.get(h).push(p.id);
  }
  return [...by].map(([username, placeIds]) => ({ username, placeIds })).sort((a, b) => a.username.localeCompare(b.username));
}

const cut = (s) => {
  const t = (s || "").replace(/\s+/g, " ").trim();
  return t.length <= CAPTION ? t : `${t.slice(0, CAPTION - 1).replace(/\s+\S*$/, "")}…`;
};

// Graph API media → posts for the app: newest first, only fresh ones, only with a picture.
export function posts(media, now) {
  const oldest = now - MAX_AGE_DAYS * 864e5;
  return (media || [])
    .map((m) => ({ id: m.id, permalink: m.permalink, timestamp: m.timestamp, mediaType: m.media_type, imageURL: m.media_type === "VIDEO" ? m.thumbnail_url : m.media_url, caption: cut(m.caption) }))
    .filter((p) => p.permalink && p.imageURL && Date.parse(p.timestamp) >= oldest)
    .sort((a, b) => Date.parse(b.timestamp) - Date.parse(a.timestamp))
    .slice(0, POSTS);
}

// The file for the app. Accounts read in this run replace what we had; the others keep their posts until they age out.
// Accounts no longer in the catalog drop out. "checked" remembers when each account was last read, for the queue.
export function merge(previous, fresh, list, now) {
  const old = new Map((previous?.accounts || []).map((a) => [a.username, a])), at = previous?.checked || {};
  const stamp = new Date(now).toISOString(), checked = {}, out = [];
  for (const { username, placeIds } of list) {
    const f = fresh.get(username);
    if (f) checked[username] = stamp;
    else if (at[username]) checked[username] = at[username];
    const ps = f ? f.posts : (old.get(username)?.posts || []).filter((p) => Date.parse(p.timestamp) >= now - MAX_AGE_DAYS * 864e5);
    if (ps.length) out.push({ username, placeIds, posts: ps });
  }
  return { version: 1, updatedAt: stamp, accounts: out, checked };
}

// Which accounts to read now: never checked first, then the longest unchecked.
export function queue(list, previous) {
  const at = previous?.checked || {};
  return [...list].sort((a, b) => (at[a.username] || "").localeCompare(at[b.username] || ""));
}

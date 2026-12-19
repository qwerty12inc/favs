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

// Posts that are news for a visitor: changed hours, closing or moving, an event, something new.
// Words in the main languages of the catalog's cities; a caption without them may still be asked of the model.
export const KINDS = ["hours", "closed", "event", "new"];
const WORDS = {
  hours: /opening hours|holiday hours|open(ing)? (on|from|until)|we('| a)re open|horaires|ouvert(s)? (le|les|du)|öffnungszeiten|geöffnet|horario|abierto|orari|aperti|otevírací doba|otevřeno|godziny otwarcia|otwarte|nyitvatartás|nyitva|program de lucru|deschis|çalışma saatleri|açığız|години роботи|працюємо/i,
  closed: /\bclosed\b|closing (for|on|down)|we('| a)re closing|last day|moving to|new address|fermé|fermeture|déménage|geschlossen|schließen|umzug|cerrado|cerramos|nos mudamos|chiuso|chiusi|trasloc|zavřeno|zavíráme|stěhujeme|zamknięte|nieczynne|przeprowadz|zárva|bezárunk|költözünk|închis|ne mutăm|kapalı|taşınıyoruz|зачинено|не працюємо|переїжджаємо/i,
  event: /\bevent\b|tonight|this (friday|saturday|sunday|weekend)|workshop|tasting|cupping|live music|\bdj\b|pop[- ]?up|vernissage|soirée|atelier|dégustation|veranstaltung|verkostung|evento|taller|degustación|degustazione|serata|akce|ochutnávka|wydarzenie|degustacja|esemény|kóstoló|eveniment|degustare|etkinlik|tadım|подія|дегустація/i,
  new: /\bnew (menu|season|seasonal|blend|coffee|dish|drink|location|shop|spot|opening)|now open|grand opening|just opened|launch|nouveau|nouvelle|nouveauté|ouverture|neu(e|er|es)? |neueröffnung|nuevo|nueva|novedad|apertura|nuovo|nuova|novità|nové|novinka|otevíráme|nowy|nowe|nowość|otwieramy|új |újdonság|megnyitottunk|nou |noua|yeni|açıldı|новий|нове|новинка|відкрилися/i,
};
export function kindByWords(caption) {
  const c = caption || "";
  for (const k of ["closed", "hours", "event", "new"]) if (WORDS[k].test(c)) return k;
  return null;
}

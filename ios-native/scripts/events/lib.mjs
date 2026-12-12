// Pure helpers of the exhibitions bot: no network, covered by test/lib.test.mjs.
import { createHash } from "node:crypto";

/** Stable UUID-shaped id of a museum in the catalog (scripts/places/museums-draft.mjs uses the same rule). */
export function museumId(city, name) {
  const h = createHash("sha1").update(`museum|${city}|${name}`).digest("hex");
  return [h.slice(0, 8), h.slice(8, 12), "5" + h.slice(13, 16), "8" + h.slice(17, 20), h.slice(20, 32)].join("-");
}

export const exhibitionId = (placeId, url, title) => createHash("sha1").update(placeId + url + title).digest("hex");

const ENTITIES = { amp: "&", quot: '"', apos: "'", nbsp: " ", ndash: "–", mdash: "—", lt: "<", gt: ">" };

/** Page HTML as plain text, every link kept as "[absolute url] text" so that the model can return it. */
export function pageText(html, base) {
  return html
    .replace(/<!--[\s\S]*?-->/g, " ")
    .replace(/<(script|style|svg|noscript)\b[\s\S]*?<\/\1>/gi, " ")
    .replace(/<a\b[^>]*?\bhref=["']([^"']+)["'][^>]*>/gi, (_, href) => {
      const u = absolute(href.replace(/&amp;/g, "&"), base);
      return u ? ` [${u}] ` : " ";
    })
    .replace(/<[^>]+>/g, " ")
    .replace(/&#(\d+);/g, (_, n) => (+n <= 0x10ffff ? String.fromCodePoint(+n) : " "))
    .replace(/&#x([0-9a-f]+);/gi, (_, n) => (parseInt(n, 16) <= 0x10ffff ? String.fromCodePoint(parseInt(n, 16)) : " "))
    .replace(/&(\w+);/g, (m, n) => ENTITIES[n] ?? m)
    .replace(/\s+/g, " ")
    .trim();
}

function absolute(href, base) {
  try {
    const u = new URL(href, base);
    if (!/^https?:$/.test(u.protocol)) return null;
    u.hash = "";
    return u.href;
  } catch {
    return null;
  }
}

const isDate = (s) => typeof s === "string" && /^\d{4}-\d{2}-\d{2}$/.test(s) && new Date(s + "T00:00:00Z").toISOString().slice(0, 10) === s;
const safeIsDate = (s) => { try { return isDate(s); } catch { return false; } };
const squash = (s) => s.normalize("NFKD").replace(/\p{M}/gu, "").toLowerCase().replace(/[^\p{L}\p{N}]+/gu, " ").trim();
const short = (s, n) => (typeof s === "string" && s.trim() ? s.trim().slice(0, n) : undefined);

/**
 * Checks what the model returned against the page it read. The page is untrusted and the model can be wrong, so an item
 * passes only if its title is on the page, its link is on the museum's own site and its dates make sense.
 */
export function validate(items, museum, text, today) {
  const page = squash(text), host = new URL(museum.url).host.replace(/^www\./, ""), seen = new Set(), ok = [], rejected = [];
  for (const x of items) {
    const title = short(x.title, 200), url = absolute(x.url ?? museum.url, museum.url);
    const no = (why) => rejected.push(`${title ?? "(no title)"}: ${why}`);
    if (!title) { no("no title"); continue; }
    const words = squash(title).split(" ");
    if (words.filter((w) => page.includes(w)).length < words.length * 0.8) { no("title is not on the page"); continue; }
    const uh = url && new URL(url).host.replace(/^www\./, "");
    const link = uh && (uh === host || uh.endsWith("." + host)) ? url.replace(/^http:/, "https:") : museum.url;
    const start = x.startDate ?? undefined, end = x.endDate ?? undefined;
    if ((start && !safeIsDate(start)) || (end && !safeIsDate(end))) { no("bad date"); continue; }
    if (start && end && start > end) { no("ends before it starts"); continue; }
    if (!end && !x.permanent) { no("no end date"); continue; }
    if (end && end < today) { no("already over"); continue; }
    const id = exhibitionId(museum.placeId, link, title);
    if (seen.has(id)) continue;
    seen.add(id);
    const titleEn = short(x.titleEn, 200), venueNote = short(x.venueNote, 120);
    ok.push({ id, placeId: museum.placeId, title, ...(titleEn && titleEn !== title ? { titleEn } : {}), ...(start ? { startDate: start } : {}),
      ...(x.permanent ? { permanent: true } : { endDate: end }), url: link, ...(venueNote ? { venueNote } : {}) });
  }
  return { ok, rejected };
}

/** New items replace a museum's old ones; a museum that could not be read this time keeps its old ones until they end. */
export function merge(previous, fresh, museums, today, now) {
  const ids = new Set(museums.map((m) => m.placeId));
  const kept = (previous?.exhibitions ?? []).filter((x) => ids.has(x.placeId) && !fresh.has(x.placeId) && (x.permanent || x.endDate >= today));
  const exhibitions = [...kept, ...[...fresh.values()].flat()].sort((a, b) => a.placeId.localeCompare(b.placeId) || (a.endDate ?? "9999").localeCompare(b.endDate ?? "9999") || a.title.localeCompare(b.title));
  return { version: 1, updatedAt: now, exhibitions };
}

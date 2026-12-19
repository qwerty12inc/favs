import test from "node:test";
import assert from "node:assert/strict";
import { accounts, handle, kindByWords, merge, posts, queue } from "../lib.mjs";

const NOW = Date.parse("2026-12-19T12:00:00Z");
const m = (o) => ({ id: "1", permalink: "https://www.instagram.com/p/x/", timestamp: "2026-12-18T10:00:00+0000", media_type: "IMAGE", media_url: "https://cdn/x.jpg", caption: "Hi", ...o });

test("profile links become handles, other links do not", () => {
  assert.equal(handle("https://instagram.com/syracoffee?igshid=YmM="), "syracoffee");
  assert.equal(handle("https://www.instagram.com/Flying_Roasters/"), "flying_roasters");
  assert.equal(handle("instagram.com/io.cafe"), "io.cafe");
  for (const u of ["https://www.instagram.com/p/Cabc/", "https://facebook.com/x", "https://www.instagram.com/", "", null, "not a url"]) assert.equal(handle(u), null, String(u));
});
test("a chain shares one account", () => {
  assert.deepEqual(accounts([{ id: "a", instagram: "https://instagram.com/dabov" }, { id: "b", instagram: "https://www.instagram.com/dabov/" }, { id: "c" }]), [{ username: "dabov", placeIds: ["a", "b"] }]);
});
test("posts: newest first, three at most, fresh only, video shows its cover", () => {
  const ps = posts([m({ id: "old", timestamp: "2026-09-01T00:00:00+0000" }), m({ id: "v", media_type: "VIDEO", media_url: "https://cdn/v.mp4", thumbnail_url: "https://cdn/v.jpg", timestamp: "2026-12-19T09:00:00+0000" }), m(), m({ id: "2" }), m({ id: "3" }), m({ id: "nopic", media_url: undefined })], NOW);
  assert.deepEqual(ps.map((p) => p.id), ["v", "1", "2"]);
  assert.equal(ps[0].imageURL, "https://cdn/v.jpg");
  assert.equal(ps[0].mediaType, "VIDEO");
});
test("long captions are cut at a word", () => {
  const [p] = posts([m({ caption: "word ".repeat(100) })], NOW);
  assert.ok(p.caption.length <= 200 && p.caption.endsWith("word…"));
});
test("merge keeps unread accounts until their posts age out and drops accounts left the catalog", () => {
  const list = [{ username: "a", placeIds: ["1"] }, { username: "b", placeIds: ["2"] }, { username: "c", placeIds: ["3"] }];
  const prev = { accounts: [{ username: "b", placeIds: ["2"], posts: [{ id: "x", timestamp: "2026-12-01T00:00:00+0000" }, { id: "y", timestamp: "2026-01-01T00:00:00+0000" }] }, { username: "gone", placeIds: ["9"], posts: [{ id: "z", timestamp: "2026-12-10T00:00:00+0000" }] }], checked: { b: "2026-12-18T00:00:00.000Z", c: "2026-12-17T00:00:00.000Z" } };
  const d = merge(prev, new Map([["a", { posts: [{ id: "n", timestamp: "2026-12-19T00:00:00+0000" }] }]]), list, NOW);
  assert.deepEqual(d.accounts.map((a) => [a.username, a.posts.map((p) => p.id)]), [["a", ["n"]], ["b", ["x"]]]);
  assert.deepEqual(Object.keys(d.checked), ["a", "b", "c"]);
  assert.equal(d.checked.a, "2026-12-19T12:00:00.000Z");
});
test("queue: never read first, then the longest unread", () => {
  const list = [{ username: "a" }, { username: "b" }, { username: "c" }];
  assert.deepEqual(queue(list, { checked: { a: "2026-12-18", b: "2026-12-01" } }).map((x) => x.username), ["c", "b", "a"]);
});
test("news words in several languages", () => {
  assert.equal(kindByWords("Hier eine kurze Übersicht zu unseren Öffnungszeiten an den Feiertagen"), "hours");
  assert.equal(kindByWords("Na Vánoce zavíráme kavárnu a budeme se na vás zase těšit"), "closed");
  assert.equal(kindByWords("Cupping this Saturday at 11"), "event");
  assert.equal(kindByWords("Meet our new seasonal Ginger Pumpkin Soup"), "new");
  assert.equal(kindByWords("A cup for the road"), null);
});

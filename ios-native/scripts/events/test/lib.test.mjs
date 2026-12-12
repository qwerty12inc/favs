import test from "node:test";
import assert from "node:assert/strict";
import { merge, museumId, pageText, validate } from "../lib.mjs";

const M = { placeId: "p1", name: "Museum", url: "https://www.museum.org/exhibitions" };
const TEXT = "Stan Douglas. Parallax 20 October 2026 to 10 January 2027 Collection";
const item = (o) => ({ title: "Stan Douglas. Parallax", titleEn: null, startDate: "2026-10-20", endDate: "2027-01-10", permanent: false, url: "/douglas", venueNote: null, ...o });
const run = (...items) => validate(items, M, TEXT, "2026-12-10");

test("links become absolute, scripts go away", () => {
  assert.equal(pageText('<script>x</script><a class="c" href="/a?x=1&amp;y=2#z">Tom &amp; J&#233;r&ocirc;me</a><a href="javascript:x">b</a>', "https://m.org/en/"), "[https://m.org/a?x=1&y=2] Tom & Jér&ocirc;me b");
});
test("a good item passes", () => {
  const [x] = run(item()).ok;
  assert.equal(x.url, "https://www.museum.org/douglas");
  assert.match(x.id, /^[0-9a-f]{40}$/);
  assert.equal("titleEn" in x, false);
});
test("items that are wrong, over or not on the page do not pass", () => {
  for (const o of [{ title: "Buy cheap watches" }, { endDate: "2026-12-01", startDate: null }, { endDate: "2027-02-31" }, { endDate: "soon" }, { startDate: "2027-05-01" }, { endDate: null }]) assert.equal(run(item(o)).ok.length, 0, JSON.stringify(o));
});
test("a link to another site is replaced by the museum page", () => {
  assert.equal(run(item({ url: "https://evil.example/museum.org" })).ok[0].url, M.url);
  assert.equal(run(item({ url: "javascript:alert(1)" })).ok[0].url, M.url);
});
test("permanent displays have no end date, repeats are dropped", () => {
  assert.equal(run(item({ title: "Collection", permanent: true, endDate: null })).ok[0].permanent, true);
  assert.equal(run(item(), item()).ok.length, 1);
});
test("merge keeps unread museums' current items only", () => {
  const prev = { exhibitions: [{ placeId: "p1", title: "old", endDate: "2027-01-01" }, { placeId: "p2", title: "kept", endDate: "2027-01-01" }, { placeId: "p2", title: "over", endDate: "2026-01-01" }, { placeId: "gone", title: "x", permanent: true }] };
  const r = merge(prev, new Map([["p1", [{ placeId: "p1", title: "new", endDate: "2027-03-01" }]]]), [M, { placeId: "p2" }], "2026-12-10", "now");
  assert.deepEqual(r.exhibitions.map((x) => x.title), ["new", "kept"]);
});
test("museum ids are stable", () => assert.equal(museumId("london", "Tate Modern"), museumId("london", "Tate Modern")));

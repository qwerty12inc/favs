import { test } from "node:test";
import assert from "node:assert/strict";
import { applyPatch, validate, nameSimilarity } from "../lib.mjs";

const live = () => ({
  version: 1,
  cities: [{ id: "paris", name: "Paris", center: { latitude: 48.85, longitude: 2.35 }, categories: [{ name: "food", labels: ["Breakfast"] }] }],
  places: [{ id: "a", name: "Café A", city: "paris", category: "food", coordinates: { latitude: 48.86, longitude: 2.35 }, googlePlaceId: "G1" }],
});
const place = (o) => ({ city: "paris", category: "food", coordinates: { latitude: 48.8, longitude: 2.3 }, ...o });

test("adds places and cities, keeps labels, recomputes categories", () => {
  const { catalog, added } = applyPatch(live(), {
    addCities: [{ id: "moscow", name: "Moscow", center: { latitude: 55.75, longitude: 37.62 } }],
    addPlaces: [place({ id: "b", name: "Museum B", category: "culture" }), place({ id: "m", name: "Coffee M", city: "moscow" })],
  });
  assert.equal(added, 2);
  assert.deepEqual(catalog.cities[0].categories, [{ name: "food", labels: ["Breakfast"] }, { name: "culture", labels: [] }]);
  assert.deepEqual(catalog.cities[1].categories.map((c) => c.name), ["food"]);
  assert.deepEqual(validate(catalog, live()), []);
});

test("skips duplicates by id, Google id and name", () => {
  const { catalog, skipped } = applyPatch(live(), {
    addPlaces: [place({ id: "a", name: "X" }), place({ id: "c", name: "Y", googlePlaceId: "G1" }), place({ id: "d", name: "café a" })],
  });
  assert.equal(skipped, 3);
  assert.equal(catalog.places.length, 1);
});

test("updates, removes fields with null, removes places, guards shrink", () => {
  const base = live();
  base.places.push(...Array.from({ length: 60 }, (_, i) => place({ id: `p${i}`, name: `P${i}` })));
  const { catalog } = applyPatch(base, { updatePlaces: [{ id: "a", labels: ["Michelin · 1 star · 2022"], googlePlaceId: null }], removePlaceIds: ["p1", "p2"] });
  assert.deepEqual(catalog.places[0].labels, ["Michelin · 1 star · 2022"]);
  assert.equal("googlePlaceId" in catalog.places[0], false);
  assert.match(validate(catalog, base).join(), /lose 2 of 61/);
  assert.deepEqual(validate(catalog, base, { allowShrink: true }), []);
});

test("validate catches bad data", () => {
  const { catalog } = applyPatch(live(), { addPlaces: [place({ id: "z", name: "Z", city: "nowhere", category: "pizza", googlePlaceId: "places/X" })] });
  const errs = validate(catalog, live()).join("\n");
  assert.match(errs, /unknown city/); assert.match(errs, /bad category/); assert.match(errs, /prefix/);
});

test("guides", () => {
  const { catalog } = applyPatch(live(), { addGuides: [{ id: "3days-paris", title: "Paris" }] });
  assert.equal(catalog.guides.length, 1);
  assert.equal("guides" in applyPatch(live(), {}).catalog, false);
});

test("nameSimilarity", () => {
  assert.equal(nameSimilarity("Café Kitsuné Louvre", "Café Kitsuné"), 1);
  assert.equal(nameSimilarity("Dover Street Market", "Other Shop"), 0);
});

test("guides follow skipped duplicates and must point at real places", () => {
  const { catalog } = applyPatch(live(), {
    addPlaces: [place({ id: "dup", name: "Copy", googlePlaceId: "G1" })],
    addGuides: [{ id: "g", city: "paris", placeIDs: ["dup"], days: [{ placeIDs: ["dup"] }] }, { id: "bad", placeIDs: ["nope"] }],
  });
  assert.deepEqual(catalog.guides[0].placeIDs, ["a"]);
  assert.deepEqual(catalog.guides[0].days[0].placeIDs, ["a"]);
  assert.match(validate(catalog, live()).join(), /bad points at missing places: nope/);
});

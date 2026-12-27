# Catalog patches

Each JSON file here is one change to the live places catalog, applied by `.github/workflows/catalog.yml`
when it is pushed. The format is described at the top of `ios-native/scripts/catalog/lib.mjs`.

- `"mode": "publish"` changes the catalog. It needs `"approvedBy"`. The live file is backed up first
  (`catalog/backup-<time>.json`) and only overwritten if nobody changed it since it was read.
- `"mode": "check"` looks the patch's `addPlaces` up in Google Places (cheap fields) and changes nothing.

The result of each patch goes to `reports/<name>.report.json`. A patch with a successful report is never applied again (to redo one, add a new file); a failed one is retried
when its file is changed and pushed again. This repository is public: only put here what may be public (the catalog is).

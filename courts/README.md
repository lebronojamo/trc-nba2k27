# Offline authentic court build components

These scripts document the verified asset transformation. They do not fetch copyrighted game archives or contain machine-specific source inventories. Run them in a prepared extraction workspace containing `sources.json`, original `.SCNE` and decoded scene JSON, `artwork-inventory.json`, `logo-inventory.json`, and original DDS textures. The approved TRC logo must be supplied separately.

`patch-plan.cjs` records the 35 visually reviewed logo regions. `LogoPatch.cs` composites the supplied logo while preserving surrounding art; its caller supplies the patch bounds and saves `patch-build.json`. Encode candidates with DirectXTex using each original DDS format/dimensions/mip count. `merge-blocks.cjs` replaces only allowed blocks, writes `art-plan.json` and the 110-entry `variant-plan.json`. `build-scenes.cjs` uses the installed supported game manifest to build private TLDs and texture-reference-only scene edits. `verify-preservation.cjs` independently checks every changed block and all scene fields.

The original generic CourtArt renderer has been retired. Do not use old generated style payloads with this catalog. The manager rebuilds packaged, hash-verified recipes; it does not run this art pipeline on users' machines.

The corrected v18.0.1 build is a preview pending its in-game visual check. It does not replace the stable auto-update release. No native gameplay code or payload changed.
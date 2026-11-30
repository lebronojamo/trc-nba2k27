# Authentic court build components

The generic court renderer is retired. This pipeline starts from the supported game's original floor assets, replaces reviewed league-logo regions, and preserves other compressed texture blocks and all scene materials. Game source assets and machine-specific extraction inventories are not committed.

`patch-plan.cjs` defines the reviewed regions. `LogoPatch.cs` composites the approved TRC logo. Encode candidates with the original dimensions, format and mip count; `merge-blocks.cjs` retains original blocks outside the patch bounds. `build-scenes.cjs` changes only texture storage references. `verify-preservation.cjs` audits the result.

v18.0.1 remains a prerelease. The offline Lakers smoke check passed through tipoff and initial play on 2026-11-30. See `RUNTIME-CHECK.json` and `COURTS.md` for limits: small floor-logo lettering and other venues/events were not confirmed in-game. Stable auto-update and the native gameplay payload remain unchanged.

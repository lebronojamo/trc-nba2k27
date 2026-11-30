# Special courts preview

This branch adds court selection to the existing TRC Manager. The stable v17.0.1 auto-update release remains unchanged.

Choose a venue or All modern venues, select a style, and click Apply courts with the game closed. Install all or Scoreboard only must have been applied first. Restore courts reverses the selected venues while retaining the scoreboard and skip mode. Full Restore NBA2K uses the existing pre-installation backup journal.

The collection contains Signature Home, Finals, Playoffs, Rivalry Night, Cup, All-Star, Heritage, City, Champions and Neutral Showcase across all 30 modern NBA team slots and two All-Star venue slots. Home and alternate floor assets are included: 110 source floors and 1,100 combinations. These are selectable cosmetic designs, with no calendar/opponent detection. Heritage and City are new themed artwork, not historical reproductions.

## Implementation

The compact bundle contains verified clean floor archives, shared compressed private textures and recipes for same-length scene patches. The manager verifies source, recipe, decompressed texture, scene and final archive SHA-256 values before installation. It builds only selected variants into a local cache and installs them through the existing recoverable transaction. Existing foreign files are preserved on conflict. Selections survive compatible software updates. Cache files must be excluded from release packaging.

Only court artwork and material colour parameters change. Geometry, shaders, scripts, line materials and all original non-scene archive members are preserved. New textures use private references within individual archives; no global texture overrides are introduced. Existing v16 scoreboard and skip payload bytes are unchanged.

## Evidence

- 1,100 archives passed complete member validation; 36,310 original non-scene members unchanged.
- All 1,100 variants rebuilt through the actual manager to the canonical archive hashes.
- 31 installation/selection/restore/background-worker checks passed.
- 36 corruption, malformed recipe and partial-build checks passed.
- 11 complete software-update checks passed, including court selection retention, replacement and restoration.
- Existing 29 manager/update regression checks passed.
- An offline Lakers Finals court rendered the centre trophy and Finals lettering alongside the TRC scoreboard and reached live possession after tipoff. This was a visual test, not a CPU-v-CPU simulation comparison.

The complete collection has not received in-game visual coverage, especially full-floor atlas variants. Keep it labelled PREVIEW until that coverage is complete. No claim of universal visual correctness or crash-free runtime is made from static validation. The user's pre-test installation state was restored after the visual test; no sliders, speed, fatigue or security settings were changed.

## Development

Run `test-courts.ps1`, `test-updates.ps1` and `test-update-game-path.ps1` with PowerShell 7 on Windows. These use synthetic game files and never launch a match. `CourtArt.cs`, `styles.json` and `teams.json` document the source artwork renderer and collection metadata. The generated game archives and approved TRC logo are distributed in the preview bundle, not this source tree. The renderer is not by itself a full court extraction/build tool.

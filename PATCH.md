# Native patch provenance and v18.2.0

v18.1.2 integrated [MateeTheGod/trc-nba2k27-patched v18.1.1-2k20261207](https://github.com/MateeTheGod/trc-nba2k27-patched/releases/tag/v18.1.1-2k20261207), published December 9, 2026. Credit for the December 7 game-build retarget belongs to MateeTheGod. It addressed the previous DLL's stage-2 native-initialization refusal and restored compatibility for the HD scoreboard and auto-skip. v18.2.0 builds on that compatibility work.

| Item | Pinned value |
| --- | --- |
| Upstream archive | `TRC-Manager-Windows-x64-2k-update-patch.zip` |
| Archive size | 193,342,505 bytes |
| Archive SHA-256 | `0e805151d60bec16761ea4d2b9ccf661fd550e7b5c0470dcc9e4f01db2eb7891` |
| Supported `NBA2K27.exe` SHA-256 | `bc474d06ba1c7f827db5a04b77a926ea90cef0c539e4975f41590b410358f9de` |
| Upstream compatibility DLL SHA-256 | `daf1220fbff28233b7eec027ec1eba11d89138c954d99e849b1941d56cba9283` |

Compared with v18.1.1, the v18.1.2 gameplay bundle changed only `bundle/payload/trc_presentation.dll`, `bundle/catalog.json` and `bundle/courts/catalog.json`. The catalogs bound the new executable hash, and the main catalog bound the patched DLL hash. Manager, launcher, runtime, scoreboard and court artwork were unchanged. That integration also updated release identity, documentation and file manifests, and retired the separate Discord installer while keeping TRC Manager.

The upstream archive retains original files and porting tools under `2k-update-patch/`. Its patch notes describe 143 patched DLL sites, with 42 of 43 function mappings checked against reconstructed prior fingerprints. One diagnostic guard mapping was inferred by function size and address shift; upstream states TRC does not call that guard. These are upstream method claims, not an independent proof from this integration.

Matee reports pregame and between-quarter skipping in offline play. No new full-match test is claimed here. Prior Boston Finals and Lakers court pilots predate the game update and do not certify all venues or frame times on this build. The mod remains for the official offline launch mode, with fatigue off. See `RUNTIME-CHECK.json` for current and historical coverage.

## Rebuildable source and offline presentation

The native source and generated contract have now been retargeted to the December 7 executable. Before adding the HUD change, a compiled source baseline matched the upstream patched DLL's `.text`, `.rdata`, `.data`, `.pdata`, `.tls` and `.reloc` sections exactly. Only 20 build-metadata bytes differed.

v18.2.0 automatically equips the existing in-game shot feedback HUD by setting match-owned preferences for all 16 controller slots to All Shots, timing on and coverage on, together with the legacy presentation flag. It applies in both scoreboard-only and auto-skip modes while offline. It does not add an overlay, write profile saves or alter shooting mechanics. Six new fingerprints check the supported native accessors and All Shots policy before the feature runs.

It also selects the built-in Broadcast camera preset (native ID 8) through the normal selector during offline matches in both modes. Validity and readiness guards leave temporary overrides and presentation cuts alone. Native setter rejection is respected and retried when safe. When disabled offline, the lease restores the previous selection only while it still owns the selected Broadcast ID. Saved preferences and zoom settings are unchanged. Twelve camera fingerprints bring the complete executable contract to 61 fingerprints.

The native timing and coverage panel was observed in a Cleveland-at-Houston CPU-versus-CPU pilot; all 16 match preference slots matched the intended settings. The minimal scoreboard sampler fix was observed in play and accepted as visible and clearer by the user on a GTX 1650 4 GB. Its textures and storage metadata remain byte-identical; see [scoreboard/README.md](scoreboard/README.md). The final combined build automatically selected Broadcast during the CPU match, with camera ID 8 read back. Package and synthetic checks remain separate from runtime results in `RUNTIME-CHECK.json`. Packaging uses the pinned upstream archive for the base assets/runtime and the newly built DLL through `package-patched-manager.ps1 -NativeDll`; see [DEVELOPING.md](DEVELOPING.md). Any later game update requires fresh native validation.

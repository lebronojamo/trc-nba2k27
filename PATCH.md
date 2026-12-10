# v18.1.2 compatibility patch

This release integrates [MateeTheGod/trc-nba2k27-patched v18.1.1-2k20261207](https://github.com/MateeTheGod/trc-nba2k27-patched/releases/tag/v18.1.1-2k20261207), published December 9, 2026. Credit for the December 7 game-build retarget belongs to MateeTheGod. It addresses the previous DLL's stage-2 native-initialization refusal and restores compatibility for the HD scoreboard and auto-skip.

| Item | Pinned value |
| --- | --- |
| Upstream archive | `TRC-Manager-Windows-x64-2k-update-patch.zip` |
| Archive size | 193,342,505 bytes |
| Archive SHA-256 | `0e805151d60bec16761ea4d2b9ccf661fd550e7b5c0470dcc9e4f01db2eb7891` |
| Supported `NBA2K27.exe` SHA-256 | `bc474d06ba1c7f827db5a04b77a926ea90cef0c539e4975f41590b410358f9de` |
| Patched `trc_presentation.dll` SHA-256 | `daf1220fbff28233b7eec027ec1eba11d89138c954d99e849b1941d56cba9283` |

Compared with v18.1.1, the gameplay bundle changes only `bundle/payload/trc_presentation.dll`, `bundle/catalog.json` and `bundle/courts/catalog.json`. The catalogs bind the new executable hash, and the main catalog binds the patched DLL hash. Manager, launcher, runtime, scoreboard and court artwork are unchanged. This integration updates release identity, documentation and file manifests, and retires the separate Discord installer while keeping TRC Manager.

The upstream archive retains original files and porting tools under `2k-update-patch/`. Its patch notes describe 143 patched DLL sites, with 42 of 43 function mappings checked against reconstructed prior fingerprints. One diagnostic guard mapping was inferred by function size and address shift; upstream states TRC does not call that guard. These are upstream method claims, not an independent proof from this integration.

Matee reports pregame and between-quarter skipping in offline play. No new full-match test is claimed here. Prior Boston Finals and Lakers court pilots predate the game update and do not certify all venues or frame times on this build. The mod remains for the official offline launch mode, with fatigue off. See `RUNTIME-CHECK.json` for current and historical coverage.

The checked-in native source and generated contract remain historical. Recompiling them will not recreate the imported patched DLL. Use the pinned patch archive for this release; any later game update requires fresh native validation.

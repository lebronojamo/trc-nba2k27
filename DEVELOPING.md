# Development

Use Windows x64, PowerShell 7 and Zig 0.15.2. Run `pwsh -NoProfile -File build.ps1 -Zig C:\path\to\zig.exe` to compile the launcher/native components and run native and synthetic manager tests, including the shot feedback and camera suites. All 14 native suites pass, including 150 camera policy and 720 native camera guard checks. Tests do not start the game. The checked-in native source and contract now target the December 7, 2026 executable, SHA-256 `bc474d06ba1c7f827db5a04b77a926ea90cef0c539e4975f41590b410358f9de`. Do not guess offsets for another game patch.

Before adding the HUD feature, the retargeted source produced `.text`, `.rdata`, `.data`, `.pdata`, `.tls` and `.reloc` sections identical to MateeTheGod's patched DLL. Only 20 build-metadata bytes differed. This establishes the source baseline; it does not validate the new HUD behavior in a match.

v18.2.0 sets the current match's native GameData preferences for all 16 controller slots: visibility `ALL_SHOTS` (4), timing on, coverage on, and the legacy shot-timing presentation flag on. It runs in scoreboard-only and auto-skip modes while offline. A lease records original values and releases only values it still owns; replacement GameData pointers are forgotten without dereferencing the old object. Profile saves, global preferences, shot input, timing windows and CPU shot calculation are outside this change. Six additional executable fingerprints bind the native accessors and visibility policy to the supported build.

The camera lease requests native Broadcast ID 8 through the normal selector in either offline mode. It checks object validity and readiness, respects native setter rejection, and skips temporary overrides and presentation cuts. It restores a previous camera only on offline disable while the same lease still owns the selected Broadcast ID. No profile or zoom fields are written. Twelve additional camera fingerprints make 61 total. Keep pure lease checks separate from native integration and live rendering evidence; the final combined build also has the limited offline camera rendering check recorded in `RUNTIME-CHECK.json`.

The pinned upstream archive still supplies the full base assets and runtime. [PATCH.md](PATCH.md) and `PATCH-SOURCE.json` retain MateeTheGod's compatibility-patch credit and hashes. Original files and porting tools remain under `2k-update-patch/`. Python 3's standard library builds the minimal scoreboard sampler fix; it preserves every DDS byte and all texture-storage metadata. To assemble the release with the newly built native DLL, download that archive and run:

```powershell
pwsh -NoProfile -File package-patched-manager.ps1 `
  -SourceArchive C:\path\to\TRC-Manager-Windows-x64-2k-update-patch.zip `
  -NativeDll .\build\trc_presentation.dll `
  -OutputDirectory C:\path\to\release-output `
  -Version v18.2.0
```

The package binds the supplied native DLL and sampler-patched scoreboard hashes in its catalog, preserving the supported executable hash in both catalogs and the other 338 bundle files. Set `release.json` to format 1, the release tag and repository `lebronojamo/trc-nba2k27`; include `broadcastCamera: true` and `broadcastCameraPreset: "Broadcast"`. Distinguish upstream runtime reports and historical court checks from tests performed for this release. The retired Discord installer is not included. Live coverage is limited to the HUD, scoreboard and Broadcast camera checks recorded in `RUNTIME-CHECK.json`. The publication workflow requires its explicit `releaseReady` flag after checks pass. If the Windows Python alias is unavailable, pass `-Python C:\path\to\python.exe`.

Generate `SHA256SUMS.json` as a JSON object mapping every package-relative file path (forward slashes) to its lowercase SHA-256 digest, excluding the manifest itself. ZIP the contents without a containing directory as `TRC-Manager-Windows-x64.zip`, create its checksum, and verify extraction with `Expand-TrcUpdate` before publishing. Exercise old-to-new managed installation, preserved modes/courts, original-backup restoration and the existing synthetic manager suites. These checks do not validate native behavior in a live match. See README for the release contract. Do not include settings, logs, saved games, private captures, credentials, recovery directories or game executables. Retain runtime licenses and third-party notices.

The updater trusts HTTPS metadata and the asset digest from this exact GitHub repository. It is an integrity check against corruption or unexpected assets; it is not an independent publisher signature. Keep repository access secured. No tokens or GitHub credentials are shipped to users.

The `.github/workflows/release-patched.yml` workflow builds and checks the package before publication with the repository token. Its published asset name and release identity must match the updater contract above; successful synthetic checks alone do not establish live HUD or camera coverage.

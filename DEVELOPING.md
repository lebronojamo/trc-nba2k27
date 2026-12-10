# Development

Use Windows x64, PowerShell 7 and Zig 0.15.2. Run `pwsh -NoProfile -File build.ps1 -Zig C:\path\to\zig.exe` to compile the historical launcher/native components and run native and synthetic manager tests. Tests do not start the game. **The checked-in native contract and source target the pre-December 7 executable. Rebuilding them does not produce the v18.1.2 compatibility-patched DLL.** Do not package those native outputs for the updated game or guess replacement offsets.

The current release imports MateeTheGod's pinned binary patch. [PATCH.md](PATCH.md) and `PATCH-SOURCE.json` record its origin and hashes. Its original files and porting tools remain in the package under `2k-update-patch/`. To package it, download the pinned archive and run:

```powershell
pwsh -NoProfile -File package-patched-manager.ps1 `
  -SourceArchive C:\path\to\TRC-Manager-Windows-x64-2k-update-patch.zip `
  -OutputDirectory C:\path\to\release-output `
  -Version v18.1.2
```

Retain the patched native DLL and both patched catalogs. Keep manager/runtime, scoreboard and court assets unchanged unless separately validated. Set `release.json` to format 1, the stable version tag and repository `lebronojamo/trc-nba2k27`. Distinguish upstream runtime reports and historical court checks from tests performed for this release. The retired Discord installer is not included.

Generate `SHA256SUMS.json` as a JSON object mapping every package-relative file path (forward slashes) to its lowercase SHA-256 digest, excluding the manifest itself. ZIP the contents without a containing directory as `TRC-Manager-Windows-x64.zip`, create its checksum, and verify extraction with `Expand-TrcUpdate` before publishing. Exercise old-to-new managed installation, preserved modes/courts, original-backup restoration and the existing synthetic manager suites. These checks do not validate native behavior in a live match. See README for the release contract. Do not include settings, logs, saved games, private captures, credentials, recovery directories or game executables. Retain runtime licenses and third-party notices.

The updater trusts HTTPS metadata and the asset digest from this exact GitHub repository. It is an integrity check against corruption or unexpected assets; it is not an independent publisher signature. Keep repository access secured. No tokens or GitHub credentials are shipped to users.

The `.github/workflows/release-patched.yml` workflow builds and checks the pinned package before publishing v18.1.2 with the repository token. Its published asset name and release identity must match the updater contract above.

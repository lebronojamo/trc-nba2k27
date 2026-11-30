# TRC NBA 2K27

TRC Manager installs the HD scoreboard and shortened offline presentation breaks from one application.

For Discord sharing, use **TRC-Discord-Installer.zip** from the latest release. It is a small online installer, well below 20 MB, which downloads and verifies the full package on first run. Extract it and open Install TRC.exe. Internet access is required; the full download is about 198 MB. It installs the same manager under local application data and does not install game overrides until you choose Install all.

## Download and install

1. Download **TRC-Manager-Windows-x64.zip** from [the latest release](https://github.com/lebronojamo/trc-nba2k27/releases/latest).
2. Extract the entire ZIP to a writable folder. Keep the included runtime, scripts and bundle with **TRC Manager.exe**.
3. Close NBA 2K27, open **TRC Manager.exe**, select your game installation folder and click **Install all**. This installs the scoreboard and enables auto-skip together.
4. Launch using the game's official **without EAC / offline** option. Keep fatigue OFF in your game setup. TRC does not change that setting for you.

Use TRC Manager on its own; do not apply Sigil scoreboard or presentation packs alongside it. Unknown conflicting files are preserved and installation stops with an explanation. An existing journal-managed TRC installation can be upgraded directly; its original restore backups are retained.

**Restore NBA2K restores pre-TRC backups, not a certified clean installation.** Those backups may already contain another mod. After restoration, the manager lists potential files left in common mod/loader locations and never labels the game verified stock. It preserves unrelated files for review. Proving a clean installation requires checking all original game files against a trusted clean-install manifest and accounting for extra files; this manager does not ship such a full-game manifest.

## Updating

Close the game and click **Update software**. The manager checks the latest stable GitHub release, verifies its GitHub SHA-256 digest, size and package file manifest, then opens the new software. An existing mod installation is updated with its auto-skip/scoreboard-only mode preserved. A fresh installation still requires **Install all**.

No GitHub login is required for downloads. Updates require an internet connection and enough free space for the download, extracted package and retained previous version. A failed or interrupted game installation keeps a recovery journal; Install all or Restore NBA2K recovers it before continuing. Externally edited files are preserved rather than overwritten.

Software releases live in the manager's `releases` folder. The original launcher remains your entry point. Previous software and game backups are retained. If a game update fails after software updates, the manager explains the failure; correct the game folder/conflict and retry Install all. The supported executable is hash-checked, so an unsupported game patch is refused.

## Included

- Core 28 scoreboard styling, restored fonts and higher-resolution 1-, 2- and 3-point scoring animations.
- Improved native foul/violation details and review panel handling.
- Shortened pregame, quarter, halftime and timeout presentation paths.
- Existing free-throw presentation reductions.
- Install all, scoreboard-only mode, auto-skip toggle, installation inspection and restoration.

The custom TRC transition screen was abandoned and is absent. The problematic broad logo/ball replacements are absent. Some free-throw referee/player waits and camera cuts remain; this release does not claim to remove every free-throw delay. It does not modify gameplay speed, sliders or Windows security.

## Release 17.0.1 validation and limits

17.0.1 fixes an updater path-scoping bug: installed-mod updates now use the selected game folder rather than the manager folder. Eight complete workflow tests cover separate paths, both modes, updated payloads, restoration of original backups, preservation of a restored game, and conflict reporting. Updating from 17.0.0 delivers this fixed manager; gameplay payloads remain unchanged.

v17 changes the manager only. Native DLL, FLOW and scoreboard payloads are byte-identical to v16. The retained native code passed its offline harnesses. A controlled v16 CPU-versus-CPU test reached the fourth quarter with the scoreboard visible and no observed crash. Recorded presentation-state durations included pregame 0.093 s, halftime 1.391 s, first quarter break 0.188 s, third quarter break 0.797 s and timeouts approximately 2.11–2.14 s. These are FLOW-state durations, not total waits until inbound readiness. Complete frame-time/FPS certification and universal crash freedom are not claimed.

Manager tests cover installation, upgrade, preservation of original backups, modes, rollback, interruption recovery, corrupted payloads, external edits, running-game refusal and unsafe update archives. Release downloads are verified before activation. This is an offline mod for the validated Windows x64 game executable.

## Source and releases

Manager and native source are in this repository. Compiled distributables and mod assets are attached to GitHub Releases. Original game executables, crash dumps and private diagnostic captures are not included in the source repository. The bundled PowerShell runtime retains its own license and third-party notices.

For future releases, use a stable tag such as `v17.0.1`, attach exactly one `TRC-Manager-Windows-x64.zip` and its checksum, and publish it as the latest non-prerelease. The ZIP must have the application files at its root, a matching `release.json` version/repository and a complete `SHA256SUMS.json`. GitHub must finish computing the asset SHA-256 digest before the updater accepts it.

## Modern courts v18.1.1

Close NBA 2K27 and use **Update software** in TRC Manager to install [v18.1.1](https://github.com/lebronojamo/trc-nba2k27/releases/tag/v18.1.1). The modern court collection is now included in the normal release; no beta code is needed. This promotes the verified v18.1.0 assets without changing their court or gameplay bytes.

The court selector supports the 30 modern NBA home teams. Choose a team or All NBA team venues, then force its Regular, Cup 2025, Cup 2026 or Finals floor. Available alternates depend on the team. Cup and Finals floors include native trophy artwork and cleaned floor sponsors. Finals use native script lettering with a proportionate TRC badge. All-Star and historical courts are excluded.

The existing scoreboard, HD animations and auto-skip payloads are unchanged. All 90 event archives pass file reconstruction checks; runtime coverage includes Boston Finals and earlier Lakers Finals/Cup 2025 pilots, not every venue. Read [COURTS.md](COURTS.md) and [RUNTIME-CHECK.json](RUNTIME-CHECK.json) for coverage and limits.


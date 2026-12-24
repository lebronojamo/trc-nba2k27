# TRC NBA 2K27

TRC Manager installs the HD scoreboard, modern courts and shortened offline presentation breaks from one portable application.

## v18.2.1  ·  TRC Engine compatibility

**Upgrading from v18.2.0 or earlier?** Close NBA 2K27 and exit TRC Engine normally, then choose **Update software** in TRC Manager. Reopen Engine after the update. If you previously used Restore NBA2K, choose **Install all** before reopening Engine.

- **Inspect** recognizes Engine watermarks over both stock and custom scoreboards. It checks the underlying scoreboard and displays the last Engine coaching report when available.
- **Enable auto-skip** can leave Engine running. Keep NBA 2K27 closed for changes.
- For changes that need the scoreboard, Manager offers to close Engine normally and reopen the same copy afterward. Check the executable path in the prompt. If Manager is running as administrator, close and reopen Engine manually.
- **Restore NBA2K** restores Manager backups only. Keep Engine’s data folder with its executable, including the priority recovery files. Engine handles its own coaching overrides.

This release updates Manager scripts and documentation only. The v18.2.0 scoreboard, courts, native DLL and gameplay assets are unchanged. TRC Engine is a separate download.

**Testing status** — The new Manager changes are untested. Previous runtime reports cover v18.2.0 only.

## Included gameplay features

**v18.2.0** automatically selects the native Broadcast camera, equips the shot-feedback HUD and improves scoreboard logo/footer clarity. It builds on [MateeTheGod's compatibility patch](https://github.com/MateeTheGod/trc-nba2k27-patched/releases/tag/v18.1.1-2k20261207) for the December 7, 2026 game update. See [PATCH.md](PATCH.md) for supported-build details and provenance.

The separate Discord installer has been retired. Share the release link or the full portable manager ZIP instead.

## Automatic shot feedback

TRC automatically equips the game's own shot feedback HUD with **All Shots**, **Timing** and **Coverage** enabled. Coverage shows the shot contest. This includes CPU shots and CPU-versus-CPU games, in both **Scoreboard only** and **Enable auto-skip** modes.

The change applies to the current offline match. It does not edit profile saves or change shot timing or scoring mechanics. No new control needs to be equipped manually. The native timing and coverage panel was observed in an offline Cleveland-at-Houston CPU-versus-CPU pilot. See `RUNTIME-CHECK.json` for its limited coverage.

## Automatic Broadcast camera

TRC selects the game's built-in **Broadcast** preset during offline matches in both scoreboard-only and auto-skip modes. It uses the normal camera selector, keeps zoom settings unchanged and does not write saved camera preferences. Temporary camera overrides and presentation cuts retain control while active.

Automatic Broadcast selection was observed in the final combined build during the Cleveland-at-Houston CPU match. The camera ID read back as Broadcast (8), with the scoreboard visible and all 16 HUD slots still enabled. See `RUNTIME-CHECK.json` for the limited first-quarter coverage.

## Scoreboard clarity on low-VRAM systems

The scoreboard's native texture samplers now use their full-resolution mip level. Its logo and footer were checked in play on a GTX 1650 4 GB, and the user confirmed that the scoreboard was visible and clearer. All texture pixels, mip chains, geometry, fonts and animations remain unchanged. This fixes the scoreboard's sampling clarity; it does not reduce total GPU memory use or hide the game's low-VRAM warning. See [scoreboard/README.md](scoreboard/README.md).

## Download and install

1. Download **TRC-Manager-Windows-x64.zip** from [the latest release](https://github.com/lebronojamo/trc-nba2k27/releases/latest).
2. Extract the entire ZIP to a writable folder. Keep the included runtime, scripts and bundle with **TRC Manager.exe**.
3. Close NBA 2K27, open **TRC Manager.exe**, select your game installation folder and click **Install all**. This installs the scoreboard and enables auto-skip together.
4. Launch using the game's official **without EAC / offline** option. Keep fatigue OFF in your game setup. TRC does not change that setting for you.

Use TRC Manager on its own; do not apply Sigil scoreboard or presentation packs alongside it. Unknown conflicting files are preserved and installation stops with an explanation. An existing journal-managed TRC installation can be upgraded directly; its original restore backups are retained.

**Restore NBA2K restores pre-TRC backups, not a certified clean installation.** Those backups may already contain another mod. After restoration, the manager lists potential files left in common mod/loader locations and never labels the game verified stock. It preserves unrelated files for review. Proving a clean installation requires checking all original game files against a trusted clean-install manifest and accounting for extra files; this manager does not ship such a full-game manifest.

## If TRC Manager does not open

The launcher is unsigned, so Windows may display an unknown-publisher SmartScreen prompt. Windows can also mark extracted PowerShell scripts as downloaded files, causing startup to stop under `RemoteSigned` even after that prompt.

Check the ZIP with `Get-FileHash .\TRC-Manager-Windows-x64.zip -Algorithm SHA256` and compare it with the checksum on the same release. If you trust this verified download, right-click the **ZIP**, open **Properties**, select **Unblock** if available, and apply it **before extracting to a fresh folder**. Then open TRC Manager.exe there. Keep Windows security protections and the system execution policy enabled.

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

## Validation and limits

Matee reports successful pregame and between-quarter skipping in offline play with the patched build. The v18.2.0 native shot feedback panel was observed in an offline CPU-versus-CPU pilot, and all 16 match preference slots were read back with the intended settings. Automatic Broadcast selection was observed in the final combined build. No new full-match runtime test is claimed. Prior Boston Finals and Lakers court checks predate the December 7 game update; they remain historical coverage, not certification of every venue on the new build.

Package integrity and synthetic manager checks cover a different scope from live gameplay. Neither those checks nor the upstream report establish universal crash freedom or frame-time/FPS certification. See [RUNTIME-CHECK.json](RUNTIME-CHECK.json) for current and historical coverage.

Manager tests cover installation, upgrade, preservation of original backups, modes, rollback, interruption recovery, corrupted payloads, external edits, running-game refusal and unsafe update archives. Release downloads are verified before activation. This is an offline mod for the validated Windows x64 game executable.

## Source and releases

Manager and native source are in this repository. The native contract now targets the December 7 executable. Before adding shot feedback, the retargeted source build matched the imported v18.1.2 DLL's code and data sections; only build metadata differed. v18.2.0 adds the match-only HUD preferences and native Broadcast selection on that base. See [DEVELOPING.md](DEVELOPING.md) and [PATCH.md](PATCH.md). Compiled distributables and mod assets are attached to GitHub Releases. Original game executables, crash dumps and private diagnostic captures are excluded. The bundled PowerShell runtime retains its own license and third-party notices.

For future releases, use a stable tag such as `v18.1.2`, attach exactly one `TRC-Manager-Windows-x64.zip` and its checksum, and publish it as the latest non-prerelease. The ZIP must have application files at its root, a matching `release.json` version/repository and a complete `SHA256SUMS.json`. GitHub must finish computing the asset SHA-256 digest before the updater accepts it.

## Modern courts

The modern court collection remains included in the normal release; no beta code is needed. Its artwork is unchanged from v18.1.1.

The court selector supports the 30 modern NBA home teams. Choose a team or All NBA team venues, then force its Regular, Cup 2025, Cup 2026 or Finals floor. Available alternates depend on the team. Cup and Finals floors include native trophy artwork and cleaned floor sponsors. Finals use native script lettering with a proportionate TRC badge. All-Star and historical courts are excluded.

Scoreboard artwork and HD animations are unchanged. The native auto-skip DLL is retargeted to the updated game build. All 90 event archives retain their prior file reconstruction checks; historical runtime coverage includes Boston Finals and earlier Lakers Finals/Cup 2025 pilots, not every venue. Read [COURTS.md](COURTS.md) and [RUNTIME-CHECK.json](RUNTIME-CHECK.json) for coverage and limits.


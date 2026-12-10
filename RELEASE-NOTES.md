Compatibility update for the **7 December 2026 NBA 2K27 build**, incorporating [MateeTheGod's patch](https://github.com/MateeTheGod/trc-nba2k27-patched/releases/tag/v18.1.1-2k20261207).

- Fixes the old native loader's **"Native initialization refused at stage 2"** failure on that build, restoring its supported scoreboard and auto-skip paths.
- Retains TRC Manager, the existing scoreboard artwork, scoring animations and modern court collection.
- Removes the small Discord installer. Download **TRC-Manager-Windows-x64.zip**, extract the entire folder and open **TRC Manager.exe**.

Existing users: close NBA 2K27 and click **Update software**. New users: choose the game folder and click **Install all**. Use the game's official offline launch option and keep fatigue off.

The launcher is unsigned. If Windows blocks a download you trust, verify its SHA-256, open the ZIP's **Properties**, select **Unblock** if shown, and extract again. Downloaded script blocks can otherwise stop the interface after the SmartScreen prompt.

The exact supported game executable SHA-256 is `bc474d06ba1c7f827db5a04b77a926ea90cef0c539e4975f41590b410358f9de`. An unsupported build is refused.

Validation: pinned upstream archive and all package hashes verified; updater archive contract checked; 29 installation/update, 11 full update workflow, 23 beta/removal and 56 court checks passed. Another 64 synthetic checks used actual old/patched payloads to verify both modes, Boston Finals courts, backup preservation and restoration. Upstream reports offline pregame and quarter-break skipping. This repack does not claim a new full-game test. Historical court runtime coverage applies to the earlier build; see **PATCH.md** and **RUNTIME-CHECK.json**.

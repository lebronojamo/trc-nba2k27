TRC automatically selects the native **Broadcast camera** and equips the **in-game shot feedback HUD** with **All Shots**, **Timing** and **Coverage**. Coverage displays the shot contest. Both features apply during offline matches in scoreboard-only and auto-skip modes.

- Uses the native HUD and the game's shot results, including CPU shots.
- Selects the built-in Broadcast preset through the normal camera selector, respects temporary cuts and overrides, and keeps saved camera preferences and zoom unchanged.
- Fixes soft scoreboard logo/footer sampling, checked as visible and clearer on a GTX 1650 4 GB. Original textures and animations are retained.
- Keeps the existing scoreboard, animations, courts and presentation skipping.
- Applies match-owned preferences without editing profile saves or shooting mechanics.
- Retains [MateeTheGod's December 7 compatibility retarget](https://github.com/MateeTheGod/trc-nba2k27-patched/releases/tag/v18.1.1-2k20261207), now reproduced from source. Six HUD and twelve camera fingerprints extend the supported executable contract to 61 fingerprints.

Existing users: close NBA 2K27 and click **Update software**. New users: choose the game folder and click **Install all**. Use the game's official offline launch option and keep fatigue off.

The launcher is unsigned. If Windows blocks a download you trust, verify its SHA-256, open the ZIP's **Properties**, select **Unblock** if shown, and extract again. Downloaded script blocks can otherwise stop the interface after the SmartScreen prompt.

The exact supported game executable SHA-256 is `bc474d06ba1c7f827db5a04b77a926ea90cef0c539e4975f41590b410358f9de`. An unsupported build is refused.

Validation: 14 native suites, including 72 native HUD guard, 150 camera policy and 720 native camera wrapper checks, plus 29 installation/update, 11 full workflow and 56 court checks passed. The timing/coverage panel and scoreboard were observed in offline play, and the user accepted the scoreboard's clarity. The final combined build automatically selected Broadcast in the CPU match, with camera ID 8 read back and all 16 HUD slots still enabled. Coverage is limited to the recorded first-quarter pilots; see **RUNTIME-CHECK.json**.

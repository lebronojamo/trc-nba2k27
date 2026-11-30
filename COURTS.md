# Authentic courts with TRC league logos

This collection supersedes the rejected v18 generated court designs. It starts from 110 verified original modern-era floor assets across 30 teams and two All-Star venue slots. Team centre marks, arena/sponsor lettering, wood, paint, court patterns and real Cup/Finals/Playoffs artwork remain stock. All scene materials, geometry, shaders, objects and scripts are unchanged.

Only league branding is replaced: 35 bounded regions in 27 source texture references (20 unique output textures). This includes badges embedded in apron and All-Star atlases, Finals/Playoffs lockups, and the All-Star league wordmark. The existing TRC logo and its actual lettering are reused. The legacy All-Star star retains its outline with TRC lettering inside. Historical team anniversary artwork, memorial marks and all team logos are preserved.

Each replacement retains the original texture dimensions, compression type and mip count. At every mip, original compressed blocks outside the replacement bounds plus a two-pixel filtering margin remain byte-identical. Only private hashed court textures and the scene's texture storage references are added to each floor archive. There are no shared global texture overrides.

## Manager behaviour

Choose **Original NBA courts — TRC logos** and a venue or **All modern venues**, then use **Apply courts** with 2K closed. The set includes native home, Cup 2025/2026, Statement, Classic, Magic Association/Icon, Celtics event and All-Star assets present in this game build. 2K still selects which native variant/event artwork to display. This option does not force a Cup/Finals/All-Star event into a normal Play Now match. There are no invented rivalry/city/championship layouts.

The previous preview's ten style IDs migrate explicitly to this authentic collection during a compatible update/reinstall, retaining the selected venues and scoreboard/skip mode. Unknown IDs still fail safely. **Restore courts** restores selected venues; **Restore NBA2K** restores all managed files to their pre-TRC state, which can include previous mods.

The game-closed guard checks NBA2K27 and the protected launch process. A shared EasyAntiCheat_EOS background service alone no longer falsely reports that 2K is open. The manager does not stop or modify that service, and process-enumeration failures block installation. Use the official offline launch option.

## Verification

All 110 archives passed member-by-member verification. All 110 reproduce their canonical hashes through the manager's compact builder. Every non-texture scene field and every material matches stock. More than 16.9 million compressed blocks outside logo regions were preserved. Apply, individual/all selection, restore, migration, update, corruption/failure recovery, and worker behaviour are tested in isolated fixtures.

The v16 gameplay payload is byte-identical to stable v17.0.1: Core 28 scoreboard styling, HD scoring animations and native skip behaviour are retained. No sliders, speed, fatigue, simulation or Windows security settings are changed. In-game coverage is recorded separately in the package's VALIDATION.json; asset checks do not imply every court has been viewed in game.

## Build sources

`LogoPatch.cs` composites only reviewed logo regions. `patch-plan.cjs` records those regions; `merge-blocks.cjs` preserves original DDS blocks outside them. `build-scenes.cjs` refuses any non-storage scene mutation. Inputs must be extracted from the supported installed game and the approved TRC logo; source game assets and machine-specific extraction paths are not committed to GitHub.

## Offline runtime check, 2026-11-30

Offline CLE at LAL, regular modern Play Now, OBSERVE mode, home controller assigned. Original centre mark, wood, paint, sponsor lettering and reflections rendered; TRC scoreboard remained visible through tipoff and first-quarter play to 6:25. No crash observed. Small floor badge lettering was too distant to verify. Other venues, native event activation, auto-skip, fatigue setting and all scoring animation types were not revalidated in this check. No settings were changed. Test installation restored afterward.

This remains a prerelease. A successful smoke check is not exhaustive runtime validation of 110 courts or a guarantee against intermittent crashes.

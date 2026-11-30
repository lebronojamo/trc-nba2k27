# Modern NBA court selector

The selector covers the 30 modern NBA home teams. All-Star and historical court slots are excluded. Choose a home team or All NBA team venues, choose a supported style, and apply with NBA 2K27 closed.

Automatic / original courts leaves variant selection to the game. Regular, Cup 2025, Cup 2026, and Finals force the selected home team's floor into its supported modern floor slots. Team-specific alternate styles appear only where that source exists. This changes the selected home venue's floor, not the teams or the arena.

Cup floors retain their native Cup trophy artwork. Finals floors use the game's native Finals trophy artwork and native scripted Finals lettering with an upright, proportionate TRC badge. Sponsor removal applies to floor artwork in the forced Cup and Finals variants. Arena displays, equipment and uniforms are outside this court feature.

Floor geometry, shaders and simulation data are unchanged. Three private court-rendering scripts change ten centre-logo scale constants so Boston, New York and Miami retain the intended proportions; their other bytes are unchanged. The artwork update changes private court textures and the material parameters needed to place them. Some teams require a larger texture canvas to fit trophies while retaining the original centre-logo pixels. Those cases require in-game placement checks; matching archive hashes alone does not prove visual correctness.

## Installing and restoring

Use this manager alone and the game's official offline launch option. Install all enables the scoreboard and auto-skip. Court selection preserves the current scoreboard/skip mode. Keep fatigue off for the intended league setup; the court selector does not change fatigue, sliders or game speed.

Restore courts restores the selected venues. Restore NBA2K restores all managed files to their pre-TRC backups, which may contain earlier mods. Remove beta returns to the stable release and removes beta court overrides while retaining the scoreboard/skip mode. Updates retire the old All-Star selections and restore their files. Unknown or externally changed files cause installation to stop instead of silently overwriting them.

All 60 Finals trophy footprints match Boston in the common floor coordinate frame. Miami uses wider trophy spacing to preserve its Pat Riley dedications. The included preview guides use a common scale; they show decal placement, not native floor shading or geometry clipping.

## Validation and limits

The collection contains 103 modern floor paths and 90 forced event variants (30 Finals, 30 Cup 2025 and 30 Cup 2026). All 90 event archives reproduce their canonical checksums through the compact builder. Archive verification checks every member, including unchanged geometry and shaders, retained native script members, and the ten allowed constants in three private floor scripts. The manager passes 56 installation, switching, migration, recovery and restoration checks in isolated fixtures.

The 12 non-court bundle files remain byte-identical to the existing beta package. This update retains its scoreboard, HD scoring animations and auto-skip implementation. It does not establish new runtime evidence about intermittent crashes or every animation type.

See RUNTIME-CHECK.json for exact in-game coverage and remaining checks. File validation does not confirm that every venue has been inspected in game.


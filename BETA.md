# Beta testing

Update software checks stable releases only. Beta test requests the organizer’s access code each time and selects the newest published prerelease. It verifies the archive checksum and complete file manifest before activation. The code is an opt-in gate; GitHub release assets remain public.

Remove beta requires no code. It downloads the latest stable release even when its version is lower, restores its managed game payloads, removes selected beta court overrides, and preserves the installed scoreboard/auto-skip mode and original pre-TRC backups. An externally edited managed file stops removal before manager activation. Old software downloads are retained for recovery and are no longer active.

Close NBA 2K27 before updating. This change does not alter game speed, sliders, native skip code, or scoreboard animation assets. Stable v17.0.3 has the v17.0.1 gameplay bundle. Beta v18.0.3 has the v18.0.1 corrected court bundle and the same limited runtime coverage.

Validation: 29 installer/update checks, 11 full update workflow checks, 23 beta channel/access/removal checks, both UI renders, archive manifest verification, byte-for-byte base bundle comparison, actual REST array emission, and live GitHub discovery/worker verification.

Versions 17.0.3 and 18.0.3 correct the prerelease discovery bug found in the initial .2 builds. If running 18.0.2, use Remove beta to return to current stable, then Beta test to install the fixed beta.

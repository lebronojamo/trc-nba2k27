# Beta testing

Update software checks stable releases only. Beta test requests the organizer's access code and selects the newest published prerelease. It verifies the archive checksum and complete file manifest before activation. The code is an opt-in gate; release assets are public.

Remove beta requires no code. It returns to the latest stable release, removes beta court overrides, and preserves the installed scoreboard/auto-skip mode and original pre-TRC backups. Externally edited managed files stop removal. Previous software downloads remain available for recovery.

## Modern courts promoted in v18.1.1

Thirty modern NBA home teams, 103 floor slots, and 90 forced event variants. All-Star and historical courts are excluded. Choose Regular, Cup 2025, Cup 2026, Finals or a supported team alternate. Apply with NBA 2K27 closed. Finals use the game's native trophy and script Finals mark with a correctly proportioned TRC badge. Cup floors retain native trophies. Floor sponsors are removed in the forced event variants.

The Boston/New York/Miami expanded centre textures retain their original centre-logo pixels. Three private floor scripts adjust ten rendering-scale constants to prevent the native scripts from shrinking that artwork. Geometry, shaders, simulation settings, native skip code and all 12 non-court bundle files are unchanged from v18.0.3.

Validation: 90 canonical archive reconstruction matches, 56 court manager checks, 11 complete update workflow checks, 23 beta/removal checks and six malformed private-script rejection cases. Boston's corrected scale loaded in live play, the scoreboard remained visible after tipoff, and the user accepted its appearance. Earlier Lakers Finals and Cup 2025 pilots also passed. Other venues have file/artwork review, not individual runtime certification. See COURTS.md and RUNTIME-CHECK.json.

Versions 17.0.3 and 18.0.3 corrected prerelease discovery. Users of 18.0.2 can use Remove beta, then Beta test from current stable. Stable is now v18.1.1 and includes the modern courts. Existing v18.1.0 users can click Update software to move to stable. Remove beta clears selected court overrides while returning to stable; the court selector remains available in the stable software.



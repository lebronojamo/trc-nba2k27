# Scoreboard sampling fix

This change keeps the existing scoreboard artwork at its intended sampling level. The user confirmed the matching asset was **visible and clearer** in an offline test on a **GeForce GTX 1650 with 4 GB VRAM**.

Only four properties are added to the two scoreboard `Effect → Resource → BaseTexture` samplers: `MINMIPLEVEL_FLOAT = 0.0` and `MAXMIPLEVEL_FLOAT = 0.0` for each. The game's resource parser accepts both properties. Existing linear filtering and `AllowTextureLod = 0` settings remain unchanged.

Every DDS byte, mip chain, texture dimension, compression field and storage offset is preserved. Fonts, geometry, UI bindings, native DLLs and global graphics settings are also unchanged. The short bars beneath the team abbreviations are normal timeout indicators, not damaged font glyphs.

This is a sampling fix, not a memory reduction. The combined BC7 payload remains **35,395,376 bytes** before and after. This payload estimate is not a measurement of total GPU allocation or residency, and the game's low-VRAM warning can remain because of its overall memory budget.

## Reproduce

`optimize-scoreboard.py` uses Python 3's standard library only. Pillow, DirectXTex and other image tools are not build or runtime dependencies.

```powershell
python .\scoreboard\optimize-scoreboard.py `
  --input .\base\bundle\payload\mods\gooey_scenes\scorebug_broadcast.iff `
  --output .\build\scorebug_broadcast.iff
```

The output must not already exist. The script pins the input, inserts four property lines and the two required JSON commas into the original scene text, and asserts that reversing only those insertions restores the original scene byte-for-byte. No whole-scene JSON reserialization is performed. It verifies the completed ZIP and writes `scorebug_broadcast.iff.validation.json` alongside it.

Only `scorebug_broadcast.SCNE` changes. The other **141 archive entries remain byte-identical**, including all 15 DDS textures. The script requires the output to match the exact sampler-only asset checked in live play.

| Asset | SHA-256 |
| --- | --- |
| Pinned v18.1.2 input | `cf96bb8e8816c157a0ab8f0364253cec49d17e8f847601793c7f215c292259ed` |
| Live-checked sampler-only output | `1030d7c5761e202210e71ad792cdbc7f97f2181f2206811b5fa4b9f8cbd0b772` |

The accepted sampler-only result is limited to the observed offline test. The structural assertions and that visual result do not establish universal GPU or frame-time certification.

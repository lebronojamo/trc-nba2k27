"""Apply the live-checked scoreboard sampler fix to the pinned TRC asset.

Only four sampler properties and the two JSON commas required for them are
added. Every DDS byte and all texture-storage metadata remain unchanged.
Python's standard library is the only build dependency.
"""
import argparse
import copy
import hashlib
import json
import re
import struct
import zipfile
from pathlib import Path

SOURCE_SHA256 = 'cf96bb8e8816c157a0ab8f0364253cec49d17e8f847601793c7f215c292259ed'
OUTPUT_SHA256 = '1030d7c5761e202210e71ad792cdbc7f97f2181f2206811b5fa4b9f8cbd0b772'
SCENE = 'scorebug_broadcast.SCNE'
EFFECTS = ('unlit.fx#75301fdb975f74bc', 'unlit.fx#eda59a387568c2f')

def sha(data):
    return hashlib.sha256(data).hexdigest()

def require(condition, message):
    if not condition:
        raise ValueError(message)

def parse_scene(data):
    document = json.loads('{' + data.decode('utf-8-sig') + '}')
    require(list(document) == ['scorebug_broadcast'], 'Unexpected scene root')
    return document

def patch_scene(original):
    document = parse_scene(original)
    expected = copy.deepcopy(document)
    seen = []
    for name, effect in expected['scorebug_broadcast']['Effect'].items():
        base = (effect.get('Resource') or {}).get('BaseTexture')
        if base is None:
            continue
        require(name in EFFECTS and base.get('Sampler') == 'BaseSampler', 'Unexpected texture sampler')
        require(base.get('MAXANISOTROPY') == 4, 'Unexpected anisotropic filter setting')
        require(base.get('MINFILTER') == 'LINEAR' and base.get('MAGFILTER') == 'LINEAR' and base.get('MIPFILTER') == 'LINEAR', 'Unexpected texture filters')
        require('MINMIPLEVEL_FLOAT' not in base and 'MAXMIPLEVEL_FLOAT' not in base, 'Sampler clamp already exists')
        base['MINMIPLEVEL_FLOAT'] = 0.0
        base['MAXMIPLEVEL_FLOAT'] = 0.0
        seen.append(name)
    require(tuple(seen) == EFFECTS, 'Expected exactly two scoreboard samplers')
    pattern = rb'(?m)^([ \t]*)"MAXANISOTROPY": 4(\r?\n)'
    require(len(re.findall(pattern, original)) == 2, 'Unexpected sampler text layout')
    def insert(match):
        indent, newline = match.group(1), match.group(2)
        return (indent + b'"MAXANISOTROPY": 4,' + newline +
                indent + b'"MINMIPLEVEL_FLOAT": 0.0,' + newline +
                indent + b'"MAXMIPLEVEL_FLOAT": 0.0' + newline)
    patched, count = re.subn(pattern, insert, original)
    require(count == 2, 'Expected four inserted sampler-property lines')
    # Undo exactly the four inserted lines and the two added commas. No full
    # JSON serialization is used, so every unrelated original byte survives.
    reverse = (rb'(?m)^([ \t]*)"MAXANISOTROPY": 4,(\r?\n)'
               rb'\1"MINMIPLEVEL_FLOAT": 0\.0,\2'
               rb'\1"MAXMIPLEVEL_FLOAT": 0\.0\2')
    restored, reversed_count = re.subn(reverse, lambda m: m.group(1) + b'"MAXANISOTROPY": 4' + m.group(2), patched)
    require(reversed_count == 2 and restored == original, 'Unrelated scene bytes changed')
    require(parse_scene(patched) == expected, 'Unexpected semantic scene change')
    return patched

def bc7_bytes(files):
    total = 0
    count = 0
    for name, data in files.items():
        if not name.endswith('.dds'):
            continue
        require(data[:4] == b'DDS ' and data[84:88] == b'DX10' and len(data) >= 148, 'Unexpected DDS header')
        require(struct.unpack_from('<I', data, 128)[0] == 98, 'Unexpected DDS format')
        total += len(data) - 148
        count += 1
    require(count == 15 and total == 35395376, 'Unexpected scoreboard texture payload')
    return total

def build(input_path, output_path):
    require(sha(input_path.read_bytes()) == SOURCE_SHA256, 'Unsupported scoreboard source hash')
    require(not output_path.exists(), 'Output already exists')
    with zipfile.ZipFile(input_path) as archive:
        infos = archive.infolist()
        names = [info.filename for info in infos]
        require(len(names) == 142 and len(names) == len(set(names)), 'Unexpected archive entry list')
        original = {name: archive.read(name) for name in names}
    files = dict(original)
    files[SCENE] = patch_scene(original[SCENE])
    require([name for name in files if files[name] != original[name]] == [SCENE], 'Unexpected archive entry change')
    texture_bytes = bc7_bytes(original)
    require(bc7_bytes(files) == texture_bytes, 'Texture payload changed')
    output_path.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(output_path, 'w') as archive:
        for info in infos:
            archive.writestr(info, files[info.filename], compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)
    with zipfile.ZipFile(output_path) as archive:
        actual = {name: archive.read(name) for name in archive.namelist()}
    require(actual == files, 'Output archive verification failed')
    output_hash = sha(output_path.read_bytes())
    require(output_hash == OUTPUT_SHA256, 'Output does not match the live-checked sampler-only asset')
    report = {
        'status': 'PASS_SAMPLER_ONLY_ASSET',
        'input': str(input_path), 'inputSHA256': SOURCE_SHA256,
        'output': str(output_path), 'outputSHA256': output_hash,
        'changedEntries': [SCENE], 'otherEntriesByteIdentical': 141,
        'insertedSamplerPropertyLines': 4, 'addedJSONCommas': 2,
        'reversingInsertionsRestoresOriginalSceneBytes': True,
        'ddsEntriesByteIdentical': True, 'textureMetadataUnchanged': True,
        'bc7TextureBytesBefore': texture_bytes, 'bc7TextureBytesAfter': texture_bytes,
        'bc7TextureBytesSaved': 0,
        'samplerClamp': {'effects': list(EFFECTS), 'minLOD': 0.0, 'maxLOD': 0.0},
        'runtimeCoverage': 'The matching asset was visible and clearer in the user\'s offline test on a GTX 1650 4 GB. The builder performs structural checks only.',
        'limits': 'This changes scoreboard sampling only. It does not reduce texture memory, establish overall GPU residency, or remove the game\'s low-VRAM warning.'
    }
    output_path.with_suffix(output_path.suffix + '.validation.json').write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    print(json.dumps(report, indent=2))

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--input', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    build(args.input, args.output)

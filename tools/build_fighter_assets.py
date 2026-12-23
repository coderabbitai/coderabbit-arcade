"""Pack Fighter-only key poses and SpriteFrames. Requires Pillow; sources stay unchanged."""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "hoppys-adventure-arcade/Assets"
PACK = ASSETS / "fighter"
SOURCE = "res://Assets/Character/Hoppy/2D/hoppy-sprite-pack/hoppy/"
# (sheet, clip, frame indexes, fps, loop). Named states are presentation only.
CLIPS = {
    "idle": ("platformer", "idle", list(range(6)), 8, True),
    "move": ("platformer", "run", list(range(6)), 12, True),
    "light_1": ("brawler", "jab", list(range(6)), 16, False),
    "light_2": ("platformer", "attack", list(range(6)), 14, False),
    "light_3": ("brawler", "spin_kick", list(range(6)), 14, False),
    "heavy": ("fighter", "", [0, 1, 2, 3], 7, False),
    "special_1": ("fighter", "", [4, 5, 5, 3], 10, False),
    "special_2": ("fighter", "", [6, 6, 7, 7, 3], 8, False),
    "block_enter": ("fighter", "", [8, 9], 12, False),
    "block_hold": ("fighter", "", [9], 1, True),
    "block_exit": ("fighter", "", [8, 3], 12, False),
    "guard_break": ("fighter", "", [10], 1, False),
    "dodge": ("fighter", "", [11, 11, 3], 10, False),
    "hit": ("platformer", "hurt", list(range(6)), 12, False),
    "ko": ("platformer", "death", list(range(6)), 9, False),
    "respawn": ("fighter", "", [12, 13], 6, False),
    "victory": ("fighter", "", [14, 15], 4, True),
}


def main() -> None:
    master = Image.open(PACK / "sources/platformer_fighter_master.png").convert("RGBA")
    assert master.width == master.height
    cell = master.width / 4
    atlas = Image.new("RGBA", (384, 384))
    # Uniform scale preserves crouches and anticipations. Baseline aligned per cel.
    factor = 68 / 234
    windows = []
    for index in range(16):
        tile = master.crop((round(index % 4 * cell), round(index // 4 * cell),
                            round((index % 4 + 1) * cell), round((index // 4 + 1) * cell)))
        bbox = tile.getchannel("A").point(lambda a: 255 if a > 48 else 0).getbbox()
        assert bbox is not None
        crop = tile.crop(bbox)
        crop = crop.resize((round(crop.width * factor), round(crop.height * factor)), Image.Resampling.NEAREST)
        assert crop.width <= 92 and crop.height <= 88
        atlas.alpha_composite(crop, (index % 4 * 96 + (96 - crop.width) // 2,
                                     index // 4 * 96 + 88 - crop.height))
        windows.append({"cell": index, "window": list(bbox), "packed_size": list(crop.size)})
    atlas.save(PACK / "characters/platformer_fighter.png")
    manifest = json.loads((ASSETS / "Character/Hoppy/2D/hoppy-sprite-pack/hoppy/manifest.json").read_text())
    lines = ['[gd_resource type="SpriteFrames" format=3]', '']
    for i, sheet in enumerate(["platformer", "brawler", "fighter"], 1):
        path = SOURCE + sheet + ".png" if sheet != "fighter" else "res://Assets/fighter/characters/platformer_fighter.png"
        lines.append(f'[ext_resource type="Texture2D" path="{path}" id="{i}"]')
    frames, resources, metadata = [], {}, {}
    for name, (sheet, clip, indexes, fps, loop) in CLIPS.items():
        sequence = []
        for frame in indexes:
            index = frame if sheet == "fighter" else manifest[sheet]["animations"][clip]["frames"][frame]
            resource = f"{sheet}_{index}"
            if resource not in resources:
                columns = 4 if sheet == "fighter" else 6
                texture = {"platformer": 1, "brawler": 2, "fighter": 3}[sheet]
                resources[resource] = f'\n[sub_resource type="AtlasTexture" id="{resource}"]\natlas = ExtResource("{texture}")\nregion = Rect2({index % columns * 96}, {index // columns * 96}, 96, 96)\n'
            sequence.append('{"duration": 1.0, "texture": SubResource("' + resource + '")}')
        frames.append('{"name": &"' + name + '", "speed": ' + str(float(fps)) + ', "loop": ' + str(loop).lower() + ', "frames": [' + ', '.join(sequence) + ']}')
        metadata[name] = {"source_sheet": sheet, "source_clip": clip, "frames": indexes, "fps": fps, "loop": loop}
    lines.extend(resources.values())
    lines.append('\n[resource]\nanimations = [\n' + ',\n'.join(frames) + '\n]\n')
    (PACK / "characters/platformer_fighter.tres").write_text('\n'.join(lines))
    (PACK / "characters/platformer_manifest.json").write_text(json.dumps({"frame_size": [96, 96], "pivot": [48, 88], "height_m": 2.0, "clips": metadata, "packing": windows}, indent=2) + '\n')
    print("Packed 16 poses and 17 named animation states.")


if __name__ == "__main__":
    main()

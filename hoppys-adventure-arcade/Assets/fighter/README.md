# Fighter — first playtest asset slice

Open `res://scenes/fighter/asset_review.tscn` in Godot 4.7.1 and press **F6**. The scene opens on the Bay Area pier. P1 uses A/D, W, S, F and P2 uses Left/Right, Up, Down, Slash for move, jump, duck and aerial dive respectively. Down + jump drops through raised platforms. R resets both players. Tab switches to four-slot pose review, where Space cycles 17 states, Left/Right cycles eight facing directions, and A pauses pose playback. The four HUD panels show sample values. This scene auditions assets; it has no combat, controller slots, match timer, CPU or networking.

## Delivered

| Asset | Entry point | Status |
|---|---|---|
| Platformer Hoppy | `platformer_hoppy.tscn` | Shared original idle/run/light/hit/KO frames plus 16 new Fighter key poses; mirrored side art |
| Runner Hoppy | `runner_hoppy.tscn` | Original skinned model and materials; isolated Fighter AnimationLibrary with five new combat sketches |
| Two transparent portraits | `characters/*_portrait.png` | 256 × 256 captures of the actual adapters |
| Bay Area plaza | `bay_plaza.tscn` | 22 × 5 m pier, three one-way decks, four markers for pose review, six respawn candidates, shared skyline and lamps |
| Player identification | `player_marker.tscn` | P1 circle/orange, P2 diamond/cyan, P3 square/pink, P4 triangle/lime; independent facing arrow |
| Ten effect variants | `combat_effect.tscn` | Seekable ground/guard geometry; no damage logic |
| HUD layout | `res://scenes/fighter/assets/hud.gd` | Four identity panels, portraits, HP, stocks, guard, special labels and centered timer |
| Audio reference catalog | `audio_catalog.json` | Ten distinct existing CC0 cue candidates and the unmodified Bay Area music reference; listening/mix QA pending |
| Optional item references | `manifest.json` | Existing coffee, shield and LGTM sprites; items remain off |

New files use the repository's case-sensitive `Assets/` convention. Existing microgame sources are referenced read-only. `manifest.json` records their SHA-256 checksums. This follows the GDD's first slice; six other arenas and the expanded cast remain roadmap candidates.

## Animation contract

Both adapters expose `set_pose(state, progress, direction)` with progress clamped to 0–1 and a normalized X/Z facing vector. `(0, -1)` means world forward; `(1, 0)` means right. The visual root sits at ground contact. Target upright height is approximately two meters including ears; both use a 0.65 m identity marker. These are presentation scales, not competitive hurtboxes.

States: `idle`, `move`, `light_1`, `light_2`, `light_3`, `heavy`, `special_1`, `special_2`, `block_enter`, `block_hold`, `block_exit`, `guard_break`, `dodge`, `hit`, `ko`, `respawn`, `victory`.

Platformer specials represent **Commit Dash** and **Review Burst**. Runner specials represent **Lane Switch** and **Momentum Kick**. The caller owns travel, hit windows and authoritative timing. No animation has method tracks or root motion driving a gameplay body. Instantiate a separate adapter per fighter and change its `slot` before adding it to the tree.

The side-view design supersedes the original flat plaza. A perspective camera looks slightly down the pier. Movement uses X/Y at Z=0; depth is visual only. `bay_plaza.gd` defines the landing spans as (left, height, right) in `SURFACES`, used by both the mesh builder and `movement.gd`. These are swept foot contacts, not StaticBody3D colliders. The two active players reset to their own starts after a fall. Future match code must check occupancy before using the six candidate markers. Eight-way facing is only for pose inspection.

## Deliberate prototype limits

- The new 2D sheet contains key poses, not finished in-between animation. Heavy and specials are newly generated. Light 1 uses the existing brawler jab; light 2 uses the platformer swipe; light 3 borrows the brawler spin kick pending the proposed swipe finisher.
- Up/down and diagonal sprite attacks still use side art with an independent ground arrow. Front/back attack poses remain a readability decision for the first playtest.
- Runner light/heavy/kick clips are additive keyframe sketches over its neutral imported pose. Guard, dodge, hurt, KO, respawn and victory adapt existing Runner clips; dedicated competitive animation polish remains. The frozen guard pose and idle-based guard exit are placeholders.
- Slot identity currently uses numbers, shapes, colors and portraits. Costume palette variants are deferred; the original character colors are preserved.
- Effects are geometry sketches. Preview effects demonstrate the vocabulary rather than simulating hit contact. Audio references load, but are not played by the review scene; cue selection, priority ducking and four-player mix need listening tests. No music remix or final-minute layer is claimed: reusable stems have not been verified.
- This pack does not establish playability, balance, controller isolation, networking, export correctness or target-hardware performance.

## Rebuild and inspect

From the repository root, with Python + Pillow and Godot 4.7.1 available:

```sh
python3 tools/build_fighter_assets.py
godot --headless --path hoppys-adventure-arcade --script res://scenes/fighter/assets/build_assets.gd
godot --headless --path hoppys-adventure-arcade --editor --import
godot --path hoppys-adventure-arcade --always-on-top --script res://scenes/fighter/assets/capture_portraits.gd
godot --headless --path hoppys-adventure-arcade --editor --import
godot --headless --path hoppys-adventure-arcade --script res://tests/fighter_assets.gd
godot --path hoppys-adventure-arcade --always-on-top --script res://tests/fighter_assets.gd
```

The last command captures the pier and seven review states into `docs/previews/fighter/`. The asset check exercises all 17 states in eight directions across four adapters, checks nonempty atlas regions and animation contracts, and loads the audio references. The repository test runner discovers this suite automatically (its Python requirement is 3.11+).

## Provenance

The built-in image generator produced `sources/platformer_fighter_master.png` from the original Hoppy sheet. The complete prompt is in `sources/PROMPTS.md`. Packing uses uniform nearest-neighbor scale and ground-aligned 96 × 96 cells with pivot `(48, 88)`; source pixels are not replaced. The original sheet is retained alongside the derived atlas.

The runner model, original sprite sheets, Bay Area backdrop and street lamps retain their existing project-original asset terms and brand-signoff status. New generated poses inherit the unresolved project asset terms; this pass makes no new license grant. Procedural Godot code follows the repository MIT license. Audio remains under the existing source licenses with notices alongside the shared source files. See root `ASSETS_LICENSES.md`.

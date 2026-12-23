# Fighter — Bay Area pier movement test

Open `res://scenes/fighter/asset_review.tscn` and press **F6**. Two people can share one keyboard. Movement stays on one side-view plane; the 3D pier, rails and supports provide depth.

![Bay Area pier movement test](previews/fighter/pier.png)

| Player | Move | Jump | Duck | Dive in air |
|---|---|---|---|---|
| P1 · Platformer | A / D | W | S | F |
| P2 · Runner | ← / → | ↑ | ↓ | / |

Hold **Down + Jump** to drop through a raised platform. **R** resets both players. Falling off resets just that fighter.

Try a standing jump to a side platform, then jump inward to the high platform. Have the second player approach underneath. Compare dropping straight down with diving past them. Check how easily you can read the landing, change direction, and tell the players apart when they cross. The deck is 22 m across and the tiers are 2.8 m apart. There are no hazards, attacks, hurtboxes or damage yet; ducking lowers the pose and slows movement.

**Tab** switches to the four-slot asset review. **Space** cycles 17 poses, **Left/Right** changes facing, and **A** toggles playback. HUD values and hit effects are samples. See the [asset guide](../hoppys-adventure-arcade/Assets/fighter/README.md) for rebuilding, animation contracts, audio references and provenance.

![Four-slot pose review](previews/fighter/heavy.png)

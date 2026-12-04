# Models

Drop a model here and it replaces the matching procedural model or coloured placeholder. No code change is needed.

## File names

`res://src/assets/models/<name>.glb` or `<name>.tscn`, where `<name>` is the placeholder name with `/` replaced by `_`.

| Placeholder name | File name |
|---|---|
| `king_white`, `king_black` | `king_white`, `king_black` |
| `hand/<action>-lvl<N>` | `hand_<action>-lvl<N>`, for example `hand_sweep-lvl1`, `hand_punch-lvl2`, `hand_void-removal-lvl1` |
| `hand/guiding-missile` | `hand_guiding-missile` |
| `tile_light`, `tile_dark` | same |
| `pillar`, `clock` | same |
| `silhouette_left`, `silhouette_right` | same |
| `piece_<name>` | same |

Actions: `sweep`, `punch`, `swipe`, `void-removal`, `smash`. The opening cutscene's hand that takes the pieces is `hand_snatch`.

## Conventions

- The model origin is the centre of its base on the ground. Hands stand on the ground at their origin; top-down hands drop in from above when they attack.
- Physics shapes are not part of the models. Gameplay volumes come from the attack definitions.
- If a file is missing or fails to load, the procedural model (king, pieces, board tiles, hands) or the coloured placeholder is used.

## Procedural models

`procedural/` builds low-poly models in code. `Placeholders` uses them for the king, the opening cutscene's pawns, the board tiles (each with a random wear seed per run) and every visible hand. It scales a hand evenly to fit its attack footprint and turns its leading side (`front` in `HandRig.POSES`) the way it moves; still hands reach towards the camera.

- `MeshBuilder` adds surfaces of revolution, boxes, tapered limbs and extruded outlines to one flat-shaded mesh.
- `KingMesh.build()` and `PawnMesh.build()` turn chess pieces.
- `TileMesh.build(seed)` makes a worn tile: chipped corners, edge bites, sometimes a cut, and a slight random darkening per piece in its vertex colours (use a material with `vertex_color_use_as_albedo`).
- `HandRig.build(pose, level)` builds a hand as a tree of joints (`Index1` to `Index3`, `Middle…`, `Ring…`, `Little…`, `Thumb…`, each with a `Bone` mesh), so animations can bend each finger by rotating its joints. Poses are in `HandRig.POSES` (swipe uses the sweep pose); level 2 is larger, with longer, clawed fingers (`HandRig.LEVELS`). `hands/` holds one scene per pose and level, named like the real models (`hand_sweep-lvl1.tscn`, `hand_snatch.tscn`), using `ProceduralHand`, which also builds the hand in the editor.

Open `procedural/model_preview.tscn` and run it with F6 to inspect everything on a board of procedural tiles: Space pauses the turning models, O toggles the in-game outline, R rolls new tiles.

## Animations

Put an `AnimationPlayer` in the model with these clip names; missing clips are skipped.

- Hands: `emerging`, `dropping` (top-down hands falling in), `active`, `recovering` (loop `idle` is not used).
- King: `idle`, `move` (Phase 1), `walk`, `jump` (Phase 2).

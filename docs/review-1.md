# Review 1

Code review of the whole game from three perspectives: game developer, game designer and game stylist, measured against the [design plan](plan/README.md). Findings come from reading the code; the performance causes are likely causes and have not been profiled. Items that [T-25](tasks/T-25-playtest-round-3.md) already covers are marked with it.

Date: 2026-12-04, branch `AI-assets`.

## Game developer

### Bugs

1. **King and pieces sink 10 cm into the board** (T-25: models phased into the board). Board tiles have their top at y 0.1: `Placeholders.board()` places them at y −0.1 and they are 0.2 tall. The king stands at y 0 (`Phase1King.tile_to_world`, [phase1_king.gd](../src/phase1/phase1_king.gd)), and so do the cutscene props ([cutscenes.gd](../src/ui/cutscenes.gd)). The hands already use 0.1 ([phase1.gd](../src/phase1/phase1.gd), `_hands.surface_y`). The comment in `board()` that the tile tops are at y 0 is wrong.
2. **The escape ending's staging is never visible.** `Phase2._finish_with_fade` ([phase2.gd](../src/phase2/phase2.gd)) fades to black, and nothing fades back in before the ending cutscene, so the clock and the king dropping onto it play on a black screen. Only `GameFlow.start_run` resets the fade.
3. **Debug text during the board-collapse transition.** The TRANSITION state is a `StubState` ([stub_state.gd](../src/ui/stub_state.gd), [game_flow.gd](../src/core/game_flow.gd)) whose label "transition_black_hold" sits on canvas layer 120, above the faded pixel layer (100), so it shows for 1.2 seconds.
4. **Debug output in normal play.** The DEBUG labels in both phases are visible by default, and the keys F2, F3, F5 to F10, R and `[` `]` work in every build. They belong behind `OS.is_debug_build()`.
5. **`config/field.cfg` has `size=50`**, while the design asks for 500. The escape edge is 25 tiles away, about four seconds of walking. It looks like a test value left in place.

### Performance (T-25: optimisation)

6. **The 3D scene renders at full window resolution** and is pixelated afterwards: a full-screen screen-texture read plus every effect, each frame, at any resolution. `scaling_3d_scale` of about 1 / pixel size, or a low-resolution SubViewport, would cut the GPU cost; the [shader plan](plan/style/shaders.md) already describes a low-resolution render target.
7. **Every hand attack rebuilds its procedural hand**: about 17 meshes, and their vertices are read back three times to measure bounds (`HandRig.build`, `Placeholders._procedural_hand`). Phase 2 runs up to seven hands with the cooldown falling to zero. Caching the built hand per pose and level and duplicating it avoids this.
8. **Many draw calls per model.** Each hand is about 34 meshes (one per bone plus its outline hull), and each of the 64 board tiles has its own mesh. Minor on its own, it adds to the cost of point 7.

### Robustness

9. **Hands move in `_process`, collisions happen in physics.** `Hands.tick` and the hand positions run per rendered frame; the `IMPACT_SECONDS` workaround in [hand.gd](../src/actors/hand.gd) exists because of that. Ticking hands in `_physics_process` makes crushes and pushes independent of the frame rate.
10. **No automated tests**, even for the deterministic parts: field generation, the guaranteed route, reading the schedule and ramps.

## Game designer

1. **The guiding hand is too fast** (T-25). `GuidingHand.MAX_SPEED` ([guiding_hand.gd](../src/actors/guiding_hand.gd)) is base speed × 2 × 3 = 60 m/s, five times the king's 12 m/s; the design asks for three times. At its minimum turn rate of 0.68 rad/s it turns in a circle about 88 m (44 tiles) across, while the visible island has a radius of 8 tiles, and it reaches that speed in about eight seconds. It then makes long passes that leave the screen instead of pursuing, so the "sharp turns beat it" counterplay barely applies. Because the threat value is squared, the screen effects spike in short bursts as it passes, which likely adds to the proximity effect feeling too strong.
2. **The hands do not coordinate.** `Hands.MAX_COMBO_HANDS` is never used. Phase 2 punches land at random within ±8 × ±5 tiles of the king (`Phase2._place`), so most do not threaten him. The planned combinations in [enemy mechanics](plan/gameplay/enemy_mechanics.md#planned-coordination) (blocking routes, a punch on the predicted exit, a swipe through the remaining gap) do not exist yet.
3. **Phase 2 punches and smashes ignore holes.** A punch can stand as a wall over the void, and a smash can land where there is nothing to destroy.
4. **The guaranteed route can be cut.** Void removal and smash can remove tiles of the safe route (`PillarField.remove_area`). Jumping may make this acceptable, but the [Phase 2 design](plan/gameplay/phase_2_beyond_the_board.md#terrain) promises the route.
5. **Phase 1 sweeps also come from the top and bottom edges** (`Hands._place_on_board`), while the [Phase 1 design](plan/gameplay/phase_1_board_cleanup.md#hand-visual-language) only has sweeps from the left and right. A sweep from the players' side or the camera's side reads differently; either the code or the design should change.
6. **Phase 1 hands do not come from the players** (T-25: hand entry). `Silhouettes.origins()` exists, but no hand uses it.

## Game stylist

1. **The textbox and debug text bypass the pixel look** (T-25: font and dialogue). They sit on canvas layers 130 and 120, above the pixel and palette shader (layer 100), so they show as smooth, off-palette text. `src/assets/fonts/pixel.ttf`, which [textbox.gd](../src/ui/textbox.gd) loads if present, does not exist, so the default font is used. The box either belongs below the pixel layer, or needs a real pixel font at whole-number scale in palette colours.
2. **Grain and static are added after the palette mapping** ([screen.gdshader](../src/fx/screen.gdshader)). They add neutral gray snow and over-bright streaks outside the green palette. The mapping itself is a smooth gradient rather than four steps. Applying the noise before the mapping, and possibly quantising with dithering, keeps the image within the palette.
3. **Pixel size depends on the window resolution.** The pixel size is fixed in screen pixels and the project has no stretch settings, so the look is much finer at 4K than at 1080p. A fixed virtual resolution keeps it consistent.
4. **The pixel grid likely shimmers.** The camera follows the king smoothly by fractions of a pixel cell, so the pixelated image crawls while moving. Snapping the camera to the pixel grid avoids that.
5. **Hands do not light their surroundings.** They are emissive but cast no light, so the [visual direction](plan/style/visual_direction.md#hands) idea that their light affects nearby terrain is missing. A small OmniLight per hand would add it.
6. **Flat stages and plain pillars.** Cutscenes without the board stand on a gray box (`CutsceneRunner`, [cutscene_runner.gd](../src/ui/cutscene_runner.gd)), and the Phase 2 pillars are plain boxes that do not match the worn Phase 1 tiles.

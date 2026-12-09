# AGENTS.md

Godot 4 (3D) cosmic-horror survival game: a chess king survives hands that clear the board. The game is a live 3D scene with a full-resolution pixelation shader on top. Design: [docs/plan](docs/plan/README.md). Tickets: [docs/tasks](docs/tasks/README.md).

`tests/mvp/` is an untouched 2D proof of concept used for gameplay testing. Do not change it.

## Directory map

| Path | Purpose |
|---|---|
| `src/main.tscn` | Main scene; its script is `GameFlow` |
| `src/core/` | `GameFlow` (state machine), `GameContext`, `RunConfig`, `Constants`, `Layers` (physics layers), `Palette`, `CameraRig`, `InputSetup`, `GameConfig` (reads `config/`), `AttackToggles`, `DebugTools` (debug keys and text exist only in debug builds) |
| `src/actors/` | `Hand` (single-action command executor), `Hands` (organiser), `GuidingHand` |
| `src/attacks/` | `AttackDefinition` and `AttackCatalogue` (all attack data), `HandCommand` |
| `src/models/` | `Placeholders` (the single model factory), `ModelAnimator`, the void-fade shader (pillars, players) and the shadow shader |
| `src/phase1/` | Phase 1 scene, king, director, silhouettes |
| `src/phase2/` | Phase 2 scene, king, director, `PillarField` |
| `src/fx/` | `screen.gdshader`, `PixelationLayer`, `ScreenEffects`, `Presets` |
| `src/ui/` | `Textbox`, `GameFont` (the pixel font), cutscenes, `CutsceneRunner`, `BlackHold` (silent pause on black) |
| `src/assets/models/` | Real models (see its README for names) |
| `src/assets/models/procedural/` | Code-built models that `Placeholders` uses for every model: `MeshBuilder`, `KingMesh`, `PawnMesh`, `TileMesh` (board tiles and pillars), `SilhouetteMesh`, `ClockMesh`, the jointed `HandRig` with one scene per pose and level in `hands/`, `ProceduralAnimations` (king and hand clips), and `model_preview.tscn` to inspect them (run it with F6) |
| `src/assets/fonts/` | The pixel font (VT323) and its licence |
| `config/` | Editable settings, re-read at every run start (R): `attacks.cfg` switches attacks on or off per phase, `field.cfg` sets the Phase 2 field size, `schedule.cfg` sets when hands and each attack appear and upgrade, `timing.cfg` sets the cooldown, telegraph and attack-speed ramps and the guiding hands' speed and turning |
| `docs/plan/` | Product design | 
| `docs/tasks/` | Tickets; move finished ones to `done/` |
| `tests/unit/` | Headless unit tests (`run_tests.gd`) |
| `tests/mvp/` | Untouched 2D prototype |
| `tools/blender/` | Legacy sprite renderer (not used) |

## Architecture rules

- **Hand vs Hands:** `Hand` runs one `HandCommand` at a time and has no scheduling logic. `Hands` owns the hand count, action queue, cooldowns, placement, and every coordination rule. Directors (`Phase1Director`, `Phase2Director`) decide what to request.
- **Attack data** lives only in `AttackCatalogue`. Sizes and timings are not hard-coded elsewhere.
- **Physics drives logic.** Use the layers in `Layers`. Danger volumes are Area3D on `HAND_DANGER`, landed punch hands are bodies on `WALL`, pillars on `PILLAR`.
- **All models come from `Placeholders`.** Never build meshes in gameplay code; procedural models live in `src/assets/models/procedural/`. Placeholders: hands red, king green, tiles and pillars white or gray. No name labels; the only in-world text is the clock's time and the background dialogue.
- **Camera and pixel size are runtime values** (`CameraRig`, `PixelationLayer`, `Presets`). Do not hard-code angles outside `CameraRig` and `Constants`.
- State changes go through `GameFlow.change_state`.

## Entry points

- Add or change an attack: `src/attacks/attack_catalogue.gd`, then request it from a director and, if it needs special placement, handle it in `Hands._place_on_board` or Phase 2's `_place`. Combinations of hands: `Hands.request_combo`, with the roles placed in Phase 2's `_place`.
- Change a phase schedule: the timings in `config/schedule.cfg`; the logic (intervals, speed ramp, defaults) in `src/phase1/phase1_director.gd` or `src/phase2/phase2_director.gd`.
- Add a screen effect: a uniform in `src/fx/screen.gdshader`, then drive it in `src/fx/screen_effects.gd`.
- Add a cutscene: `src/ui/cutscenes.gd`.
- Replace a placeholder or procedural model: drop a model into `src/assets/models/` (naming in its README). Change a procedural model or hand pose: `src/assets/models/procedural/`, checked in `model_preview.tscn`.

## Commands

- Run: open the project in Godot 4.3 or newer and press Run (main scene is `src/main.tscn`).
- Tests: `godot --headless --path . -s tests/unit/run_tests.gd` (prints PASS/FAIL per test; the exit code is the number of failures). Add a test as a `test_` method in `tests/unit/run_tests.gd`.
- Syntax check without Godot: `pip install gdtoolkit` then `gdparse src/*/*.gd`.
- Tune without code: edit a file in `config/`, then restart the run (R). Attack on/off in `attacks.cfg`, field size in `field.cfg`, hand and attack timings in `schedule.cfg`, cooldown, telegraph, speed and the guiding hands in `timing.cfg`.
- Debug keys (debug builds only): R restart, F2 jump to Phase 2, F3 skip time, F10 hide debug text, `[`/`]` pixel size, F5 to F8 toggle vignette, grain and static, fisheye, bloom, F9 toggles the green palette.

## Style

GDScript with tabs, typed variables and functions, `class_name` per file, doc comments with `##`.

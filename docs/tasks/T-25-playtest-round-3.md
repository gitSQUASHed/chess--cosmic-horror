# T-25 Playtest round 3 fixes

## Scope
- **Animations:** the models have no animations yet (clip names in `src/assets/models/README.md`).
- **Models:** the humans (silhouettes) in the intro and the clock still use placeholders.
- **Phase 1 hand entry:** there is no transition from behind the board, where the players sit, to a hand's attack position.
- **Attack indicators:** the warnings feel too game-like in all phases.
- **Guiding hand:** it is too fast, and its proximity shader effect is too strong.
- **Jump:** the Phase 2 jump might need an additional dash again.
- **Clipping:** models might sink into the board.
- **Performance:** the game is slow and needs optimisation.
- **Text:** the font needs to be a pixel font, and the dialogue must look like part of the game's style.

## Acceptance criteria
- Hands and king play their animations.
- The intro humans and the clock have their own models.
- A Phase 1 hand visibly travels from behind the board to where it attacks.
- Attack warnings in both phases read as part of the world rather than as a game interface.
- The guiding hand can be outrun with sharp turns, and the screen stays readable as it closes in.
- Whether the jump gets a dash again is decided, and implemented if so.
- No model cuts into the board or the pillars.
- The game runs smoothly in both phases.
- All text uses a pixel font, and the dialogue box matches the game's look.

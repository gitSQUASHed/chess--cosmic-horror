# Movement

## Phase 1 — King movement

- The king moves exactly one board tile per move in any of eight directions.
- Board edges and landed punch hands block movement.
- Movement is intentionally rigid: the player reads attacks and chooses a legal chess-like escape square.

## Phase 2 — Free movement

- The king moves freely across existing pillar surfaces at 1.2 times the base speed (`Constants.PHASE2_KING_SPEED_MULTIPLIER`), while the hands move at twice the base speed. The hands outpace him, which makes the phase hectic.
- Entering a missing tile while on the ground causes the void ending.
- The player can jump from a solid tile. The jump is a short, low hop with a dash: it adds a burst of speed in the direction the king faces (`Phase2King.DASH_SPEED`), which fades once he lands.
- A jump clears void gaps of about four tiles at walking speed and gets the king out of a hand's path, but it may also carry him into a hole, against a landed hand, or next to a hand. The player must choose the landing space.

## Counterplay intent

- Sharp regular movement changes exploit the slow high-speed turning of guiding missile hands.
- Jumps create a short answer to space denial, but introduce route risk.
- Landed punches, holes, and persistent tile destruction should make prior movement choices affect later routes.

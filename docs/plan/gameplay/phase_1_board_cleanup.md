# Phase 1 — The Board Cleanup

## Goal

Survive for two minutes as the players try to clear the chessboard.

## Player movement

- The board uses clear light and dark chess squares.
- The king moves one square at a time in eight directions, exactly as a chess king can.
- The board edge blocks movement.
- The player's king colour matches the randomly selected side: a light king for white or a darker, rim-lit king for black.

## Background and lore layer

The board is seen from a clean, angled top-down view, not rotated. Behind it are two large, dark chess-player silhouettes. They only use restrained idle animation: breathing, posture changes, head turns, or a small arm movement.

A large, faint two-minute chess clock stands behind the board, between the two players, shifted slightly toward one side. It is readable if the player looks for it but is not a conventional HUD. The side it leans toward secretly records the escape direction for Phase 2. The game does not explain this connection.

The silhouettes occasionally speak short, mundane lines. They establish that the silhouettes are living people and that the king is hearing the conversation around his world. Examples are intentionally placeholders:

> “Did you put the pieces back?”

> “Not yet. Just one second.”

> “Don’t forget the clock.”

The dialogue should be sparse rather than continuous, and should not explain the cosmic horror directly.

## Hand visual language

Every hand is a glowing white celestial entity, never naturalistic human skin. Each hand comes from one of the players: it travels from the player's resting hand at the far edge of the board to its place, and goes back after its attack. A punch rises out of the frame instead of settling on the board. Before an attack the hand waits on the board (or, for a punch, only its shadow shows) and waits at least one second before acting, as described in [attack warnings](enemy_mechanics.md#attack-warnings).

Each hand is a distinct entity. A hand can perform exactly one action at a time: it cannot begin a sweep or punch until its current action has resolved and recovered.

| Approach and pose | Meaning |
|---|---|
| Hand waits at one board edge, palm facing across | Sweep from that edge across the board; any of the four edges |
| Fist falling from above | Punch: crushes while falling, then blocks the tiles |

The player should understand which attack is coming from the waiting hand's position and pose, or the punch's shadow, without coloured ground markers or HUD icons.

## Escalation schedule

| Time | Attack changes |
|---|---|
| 0:00–0:30 | One hand performs single-tile sweeps and 1×1 punches. |
| 0:30–1:00 | A second hand enters. |
| 1:00–1:30 | Sweeps widen to three tiles, and punches become 2×2 squares. |
| 1:30–2:00 | A third hand enters. Cooldowns keep decreasing and attacks keep getting faster; the telegraph stays at one second. |

At 2:00 the board begins to break apart, initiating the transition cutscene.

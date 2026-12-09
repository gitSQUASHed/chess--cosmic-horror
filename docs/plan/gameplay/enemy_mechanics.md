# Enemy Mechanics

This document defines the product enemy vocabulary. Exact values are balancing parameters; the action rules and progression relationships are product rules.

## Hand entity model

- Every enemy hand is an independent entity.
- A hand owns at most one action at a time. It cannot begin a second action until its current action ends.
- Hands may act concurrently. Planned coordination may combine at most three hands in one deliberate setup.
- A hand's action cooldown decreases as its phase progresses and never drops below zero.
- Every action except the guiding missile hand has a telegraph of one second between the warning appearing and the attack. The telegraph does not shrink; instead, the attacks themselves get faster as the phase progresses (movement, the fall of top-down hands, strikes and recovery; a landed punch keeps its blocking time). Phase 1 attacks start slow (0.6 times the base speed) and reach 1.4 times by its end; Phase 2 attacks go from 2 to 3 times.
- Cooldown, telegraph and attack speed each ramp linearly from a start to an end value over a set time per phase, configured in `config/timing.cfg`. The values above are its defaults.
- In Phase 2, simultaneous action centres may not occupy the same tile. Their effect areas may overlap, except that in both phases two top-down hands (punch, smash) never land on overlapping tiles: one that would waits and is placed again.

## Action catalogue

| Action | Availability | Basic form | Upgrade |
|---|---|---|---|
| Side sweep | Phase 1 | A 1-tile-wide hand sweeps across one board lane. | 3 tiles wide. |
| Top-down punch | Both phases | A 1×1 hand falls from above. It crushes the king while falling, then stays on the tile as a temporary wall. | 2×2 square. |
| Flat swipe | Phase 2 | A 1×1 hand appears just inside the camera frame, slides in any direction or angle, and persists until it leaves the frame. | 3×1 swipe. |
| Void removal | Phase 2 | Removes one tile pillar. | Removes a 2×2 tile area. |
| Smash | Phase 2 | A hand falls from above and destroys one tile beneath the impact point. | Destroys a 3×3 tile area. |

## Attack warnings

These are the only warnings. There are no ground markers, labels or glow changes.

- Hands stand directly on the field, never floating above it.
- **Ground hands** (side sweep, flat swipe) appear on the field where they will act, wait for the telegraph, then act.
- **Top-down hands** (punch, smash) are not on screen before the attack. During the telegraph only their soft shadow shows on the field where they will land, growing darker and sharper as the hand comes; then the hand falls from above the top of the screen onto it. The shadow stays until the hand lands. A punch crushes the king while it falls and blocks once it has landed; a smash destroys its tiles when it lands.
- **Void removal** has no visible hand. The pillars it will remove start to give way for one second, sinking a little and darkening, then are pulled down.
- **Phase 1 hands** come from the players: each travels from a player's resting hand at the far board edge to its place before its warning, and back after its attack.
- Every hand gives off light that falls on the field around it.
- In both phases the king and every hand, including guiding hands, have a solid white outline that light and shadow do not affect.

## Deaths

There is no separate capture animation. The king dies the way the attack works:

- **Punch and smash:** the falling hand flattens the king under it. A landed punch only blocks.
- **Sweep and swipe:** the moving hand shoves the king along with it. He is not killed by the touch and can still move out of its path. In Phase 2 a swipe can push him off the pillars into the void; in Phase 1 a sweep shoves him one tile at a time and pushes him off the board, or crushes him against a landed punch.
- **Guiding hand:** it closes on the king and flies on, carrying him off screen.
- **Void:** the king falls through a gap.

Every hand death leads to the captured ending; the void fall to the void ending.

## Guiding missile hands

- A guiding missile hand is a continuous pursuit entity, not a normal action.
- It accelerates to a maximum speed equal to three times the king's walking speed. Speed, acceleration and turn rates are set in `config/timing.cfg` (`[guiding]`); at top speed its tightest turn still fits inside the revealed island, so it pursues rather than flying past.
- Its turn rate is highest at low velocity and falls toward a defined minimum as velocity rises.
- Sharp movement changes are therefore the intended counterplay; an uninterrupted straight escape is not.

## Planned coordination

The product should turn independently readable actions into combinations without violating the one-action-per-hand rule:

- Land punches to block viable dodge routes.
- Send a swipe through the remaining open route.
- Drop a punch on a predicted exit point.
- Destroy pillars beside or behind a jumping player.
- Use guiding missile pressure to steer the player toward active areas.

In Phase 2, half of the top-down attacks and void removals aim at where the king will be when they strike (his position moved on by his velocity), the rest at the ground around him to close routes, and all of them land on a pillar when one is near. From 0:40, about every 14 to 22 seconds and once three attack hands exist, the hands run a pincer: two punches land beside the king's path while a swipe comes at him along it, all starting together (`Hands.request_combo`, `Phase2Director`).

The system must avoid unavoidable traps: action telegraphs, hand ownership, and the three-hand coordination ceiling preserve a skillful response window.

# Manual test checklist

Status key: **A** = covered by `tests/run_tests.tscn`, **B** = seen working in the browser build, **—** = not yet checked by hand.
Status as of 2026-11-23.

## Boot and menus
| Check | Status |
|---|---|
| Title screen shows logo, tagline and Play/New Game/Settings/Credits (no Quit on web) | B |
| Play → difficulty choice → opening cinematic with captions | B |
| Holding Esc skips the cinematic; Space advances it | — |
| Continue appears once a save exists and loads the latest slot | — |
| New Game on a used slot asks before overwriting | — |
| Settings: volumes apply live; difficulty, reduce shake/flash and text size persist after reload | — |
| Controls page: rebind a key, the new key works in game, Reset restores defaults | — |
| Credits scroll and return to the menu | — |

## Movement (every region)
| Check | Status |
|---|---|
| Run reaches full speed and stops cleanly | A |
| Full jump clears 3 tiles; a tapped jump is lower | A |
| Coyote time: a jump just after walking off a ledge works | — |
| Jump buffer: pressing jump just before landing jumps | — |
| Wall slide and wall jump up a shaft (Depths chimney) | — |
| Dash covers ground; 8-way Rebound Dash after the Depths shrine | A (basic dash) |
| Perfect rebound on landing (glow, sound, extra height) | — |
| Super Bounce, Slam, Air Recovery and Overcharge each work after unlocking | — |

## Combat
| Check | Status |
|---|---|
| Every enemy in every region can be killed | A |
| 3-hit combo, charged attack, up/down/air attacks hit | — |
| Parry reflects glowing shots; perfect parry refunds more energy | — |
| Damage numbers, hit-stop, knockback and invulnerability flash | — |
| Guardian/warden block frontal light hits; heavy attacks break guards | — |
| Contact damage from enemies (seen: crawler in the Depths) | B |

## Regions
| Check | Status |
|---|---|
| All four regions build and spawn the player in open space | A |
| Region opens with its arrival dialogue (Depths, Wilds and Core seen) | B |
| Every checkpoint, collectible, shrine, NPC and exit is reachable (generator check) | A* |
| Fallen City played start to the Sentinel | — |
| Iron Depths played start to the Titan (crushers, rail platform, slam switch gate) | — |
| Lost Wilds played start to the Stag (crumbling roots, the leap, the pad to the heart vessel) | — |
| Gravity Core played start to the Heart (gravity fields, ricochet stones) | — |
| Dying respawns at the last checkpoint with collectibles kept | A (save layer) |

\*The generator's reachability check is deliberately generous; it doesn't replace a play-through.

## Bosses
| Check | Status |
|---|---|
| Each boss spawns, goes through every phase, and can be defeated | A |
| Boss intro (camera pan, title, dialogue), health bar and music change | — |
| Defeat sequence grants the reward, saves, and opens the exit | — |
| Fractured Heart: shards drop the shield, gravity flips, then the escape starts | — |
| Escape: the chase wall starts behind Kael, even after a checkpoint respawn | — |

## Ending
| Check | Status |
|---|---|
| Choice scene → both endings → credits → completion screen with stats | — |

## Saves
| Check | Status |
|---|---|
| Save round-trip, corrupt file falls back to backup, garbage values sanitised | A |
| Reload keeps progress | A |
| Web: progress survives a page reload | — |

## Accessibility and performance
| Check | Status |
|---|---|
| Gamepad play-through of one region | — |
| Reduce shake / reduce flash visibly tone effects down | — |
| Steady frame rate in the browser during the busiest boss phase | — |

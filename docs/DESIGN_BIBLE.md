# REBOUND — visual design bible

**One line:** a painterly, sunlit ruin-world. The gameplay layer is crisp and warm, and the world behind it is soft and hazy.

## 1. Pillars
1. **Depth through value.** Backgrounds are light, hazy and low-contrast. The gameplay layer has the strongest contrast and a lit top edge. Foreground silhouettes are the darkest values on screen.
2. **Believable places.** Every structure has a purpose and a history: windows, roofs and doors in the city; machinery that is connected and moving in the depths. Nothing is a bare primitive.
3. **Readable first.** Whatever the mood, a player can always tell at a glance what is solid, what is dangerous, what is interactive, and where Kael is.
4. **Painted, not plastic.** Soft gradients, hand-feel noise in materials, rim light on edges, atmospheric fade into distance. No flat single-colour fills, and no bloom or particles used to hide empty scenes.

## 2. Scale
| Thing | Size (world units; 1 tile = 32) |
|---|---|
| Kael (art) | ~46 tall including hood; collision box 16×28, deliberately smaller than the art so contact feels forgiving |
| Doorway | 2×3 tiles |
| Building storey | 3 tiles |
| Camera | zoom 1.5, so about 20×11 tiles are visible; Kael is about 13% of the screen height |
| Jump | 3.4 tiles up, about 5 across; Super Bounce 5.4 up |

Art is rendered at 2× (64 px per tile), so it stays sharp on large windows.

## 3. Layer stack (back to front)
| Layer | Parallax | Content | Value |
|---|---|---|---|
| Sky | 0 | gradient, sun or moon, painted cloud banks | lightest |
| Far range | 0.04 | eroded mountains, atmospheric fade | very light |
| Far islands | 0.10 | floating islands with waterfalls | light |
| Mid architecture | 0.22 | region landmarks (towers, factories, temples, machines) | mid-light |
| Near backdrop | 0.40 | closer ruins and trees | mid |
| Fog band | — | soft haze between back layers and play | — |
| **Gameplay terrain** | 1.0 | painted terrain, props, enemies, Kael | full contrast, lit top edges |
| Foreground | 1.3 | dark silhouettes (vines, branches, pillars, chains) kept to screen edges | darkest |

## 4. Region palettes and materials
| Region | Light | Palette (key hexes) | Materials | Architecture |
|---|---|---|---|---|
| Fallen City | late-afternoon gold sun from the upper right; cool lilac shadows | sky `#f3c79a` → `#8e7fb8`; stone `#d9c7a7` / `#8a7a6a`; copper roofs `#5f9c8a`; grass `#9cc46a` | weathered limestone blocks, verdigris copper, moss, ivy | arched windows, balconies, bell towers, buttresses, broken bridges; roots trailing from floating fragments |
| Iron Depths | furnace glow from below; cold blue ambient above | iron `#3b3f4a`; brass `#b8864a`; molten `#ff8a3a` | riveted plate, brass, soot, rust streaks | drive shafts linking gear trains, pistons in cylinders, pipe runs from furnaces to boilers, catwalks on chains |
| Lost Wilds | moonlight with bioluminescence | night `#16233f`; moss `#3d6b4f`; glow `#7ff0d8`; blossom `#e58fb5` | bark, moss, wet rock, old carved temple stone | giant root-bridges, moon temples, caves, waterfalls |
| Gravity Core | storm light, violet lightning | basalt `#1c1726`; gold inlay `#e8c46a`; energy `#b48cff` | black basalt, gold conduit inlay, crystal | broken rings, floating architecture, conduits feeding the Heart |

## 5. Readability rules
- Solid ground always has a lit top edge (grass, moss, metal lip or gold trim) that contrasts with the backdrop.
- Hazards are warm red-orange (spikes, lava) or violet-white (core) and are always shape-coded, never colour alone.
- Rebound energy is cyan `#5ce1ff`. Anything parryable glows gold-pink `#ffb36b`. These two colours are reserved.
- Interactive objects (shrines, switches, NPCs, checkpoints) carry a soft pulse and a prompt.
- Foreground silhouettes never cover the central 60% of the screen.

## 6. Character
- **Kael** (they/them): a hooded explorer in a deep-blue travelling cloak with an amber-orange scarf, a satchel strap and wrapped boots, with the Rebound Engine as a brass ring on the chest that glows cyan when charged.
- **Proportions:** head about ¼ of the body height, large readable eyes inside the hood, long cloak tail for motion.
- **Animation:** procedural at 60 fps.
  - Squash and stretch on take-off and landing; anticipation before attacks.
  - Follow-through on the cloak and scarf (verlet), and a two-to-four-frame hold on impacts (hit-stop).
  - Idle breathing; a run cycle with arm swing; distinct poses for jump, fall, wall slide, dash, slam, hurt and death.

## 7. UI
- Dark slate panels `#141826` at 92% opacity with thin gold `#d9b46a` filigree rules.
- Titles in Fraunces, body text in Nunito.
- At 960×540 logical size: body text at least 16 px, HUD hearts 30 px, ability icons 30 px.
- Everything sits inside a 24 px safe margin and is anchored, so it scales with the window.

## 8. Effects
Effects support an action and never decorate an empty screen.
- Rebound: cyan ring plus streak.
- Hit: white flash, a short spark burst and hit-stop.
- Ambience: per-region motes such as dust, embers, fireflies and crackling energy, kept sparse.

## 9. Assets and licences
All art is generated by original code in `tools/paint/` (Python, numpy and PIL), and no AI image generation is used.
Any third-party human-made asset added later must be recorded in `docs/CREDITS.md` with its source and licence, and must fit this bible.

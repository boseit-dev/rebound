# REBOUND overhaul — staged plan and status

Backup of the stable prototype: git tag `v0.1-prototype`.

## Audit (2026-11-23)
**Working, and kept:** player physics (coyote time, jump buffer, wall jump, dash, the six abilities), combat and hit-stop, 8 enemies, 4 bosses with phases, saves with backup recovery, settings and rebinding, audio system and synthesised tracks, menus, cutscene framework, 39 headless tests.

**Problems:**
| Area | Problem |
|---|---|
| Scale | Kael is about 32 px tall on a 540 px screen (≈6%); the camera shows about 25 tiles |
| Terrain | grid boxes with flat fills and thin edge lines; no material, light or organic shape |
| Backgrounds | single-colour polygons: triangle islands, rectangle towers, repeated plain gears |
| City layout | long flat runs, little verticality, one route |
| Depths / Wilds / Core | same flat-polygon art; machinery and gears have no purpose; the core is mostly a gradient |
| Character | small, simple shapes, few poses |
| HUD | small hearts and icons, plain text |
| Cutscenes | static polygons sliding with captions |

## Phases
| Phase | Scope | Status |
|---|---|---|
| 1 Visual foundation | camera zoom 1.5 and new Kael; offline painter (`tools/paint/`): painted parallax layers, painted terrain chunks, props, foreground silhouettes; lighting and fog | mostly done (props and foreground still to do) |
| 2 Fallen City vertical slice | new vertical city layout with multiple routes and secrets, full set dressing, HUD redesign, Sentinel arena polish | in progress |
| 3 Gameplay polish | movement and combat feel, animation transitions, feedback | pending |
| 4 Remaining regions | Depths, Wilds and Core rebuilt to the Phase 2 standard | art done (backdrops + terrain); props and layout passes pending |
| 5 Cinematics and audio | animated opening and ending scenes, layered music transitions | pending |
| 6 Final testing | full play-through on web, fixes | pending |

## Progress log
**2026-11-23, Phase 1 (in progress).**

Done:
- Design bible written; backup tagged.
- Camera zoom is 1.5.
- Kael redrawn at 1.45× (outline, hood and face, two-tone cloak, satchel, boots, brass Engine ring); collision box unchanged.
- Offline painter `tools/paint/`:
  - `pk.py` toolkit;
  - `city_bg.py`: 6 painted parallax layers;
  - `terrain.py`: painted terrain chunks, 48 px per tile, deep chunks drawn as flat fills.
- `Background` and `Level` load painted art when it exists and fall back to code-drawn art otherwise.
- Seen in the web build: the Fallen City start renders with painted sky, layers, terrain and the new Kael.

Next:
- Phase 2: redesign the Fallen City layout in `tools/build_maps.py` with verticality, multiple routes and secrets, then rerun `terrain.py city`.
- Props and foreground silhouettes, and better trees.
- HUD redesign (bigger hearts and icons).
- Sentinel arena dressing.

Known issues:
- The trees in the near layer still look blobby.
- Old code-drawn decor (lamps, landmarks) clashes with the painted art and needs replacing.
- The other three regions still use the old art (Phase 4).

**2026-11-23, Phase 2 (in progress).**

Done:
- New Fallen City layout (`city()` in `tools/build_maps.py`): high waking ledge with a broken-stair drop; a wall-jump chimney between two towers, with a cracked wall hiding a balcony; a rooftop dash gap above a courtyard pit; the plaza with a ledge ladder to a shard; Orrin's vault cave beneath the plaza; a bell-tower Super Bounce shaft to a heart vessel; the bell-yard with Mara and a bounce-pad ledge; terraces with a cracked-cliff secret and the parry shrine; the crumbling bridge over an abyss; the Sentinel arena. The reachability check reports every marker reachable.
- Terrain repainted for it. Map edges are now treated as solid, so the bottom corners no longer erode.
- HUD: hearts 1.5× (about 30 px), larger cells and glyphs, slate plate with a gold edge.
- Fixed a cloak polygon that could self-intersect (triangulation errors).
- `tools/paint/overview.py` stitches a region's terrain into one overview image.
- Checked: 64 scripts and 39 tests pass. The web build loads; the start area and new HUD were seen in screenshots, and the whole layout in the overview image.

Not yet checked: a hand play-through of the new layout. The browser pane was hidden, which throttles the game to about 1 fps.

Props pass (same day):
- `tools/paint/city_props.py` paints 13 props: lamp, broken statue, pillar, rubble, handcart, crates, fallen bell, banner, shrub, broken gear, the First Gate arch, and foreground foliage and rubble silhouettes. An auto-dresser places them on flat surfaces away from gameplay markers, with hand-placed story pieces (statue on the plaza, the bell in the bell-yard, banners, pillars and the broken gate arch around the Sentinel arena). Everything goes into `props.json`.
- `Level._load_props()` adds them as sprites. Foreground pieces use `FgSprite` (parallax 1.25, z 40) and sit below the floor line.
- City lamps now draw the painted lamp sprite.
- Terrain fix: windows with no air made scipy's distance transform return small values, which painted pale bands in buried rock. Fixed.
- Seen in the web build: painted lamp, shrub and foreground foliage at the start. Seen only in the overview image: arena dressing and the props further in.

Known issue: one hard vertical edge where a painted chunk meets a flat deep chunk beside the chimney.

Next: hand play-test the new layout (needs the browser pane visible); better trees in the near parallax layer; a Sentinel intro beat.

Polish pass (same day):
- Terrain seam fixed: a chunk is drawn as a flat deep fill only when its whole 3-tile margin is rock, and painted chunks fade into neighbouring deep fills. Seen in the overview image, smooth.
- Near-layer trees repainted: branching trunks with separate leaf masses lit from the upper right (no more blobs). Seen in the web build at the start.
- Foreground foliage repainted as a leafy dark silhouette. It now scrolls with horizontal parallax only (vertical parallax lifted a piece into the playfield during the arena pan) and is kept off cliff edges.
- Sentinel waking intro: it starts knelt and dormant with its eye and core dark, then its eye kindles and it rises with a dust burst and a core flare before the roar and title card. New headless tests check that it starts dormant and that entering the arena wakes it (41 tests pass).
- Not seen: the waking animation itself. The browser pane was hidden (about 1 fps), so movement input did not register and the arena intro could not be watched.

Next: hand play-test with the pane visible (layout plus the Sentinel intro); then Phase 3 movement/combat feel and painted Sentinel art.

Play-test fixes (same day, browser pane visible):
- Performance: the web build ran at about 1 fps on an M4 Pro, which had been blamed on the hidden pane. The cause was the PointLight2D lights; in the Compatibility renderer each one redraws everything it touches. They are now additive glow sprites (`GlowLight`). Measured: about 1.3 fps before, 120 fps after (the display's refresh cap).
- The left map edge was open air, so walking left at the start fell out of the world and respawned at the edge, over and over. Both map sides now have invisible walls, with a test (42 pass; it fails without the fix).
- The scarf no longer stretches a streak across the screen after a teleport or respawn.
- Foreground silhouettes are placed only over deep rock under a floor and have a soft bottom edge (one looked like a dark box on a cliff face).
- Seen: the start area, the camera pan to the arena, and the Sentinel fight (boss bar, arena dressing). Not seen by me: the waking beat itself, because the user had taken over input by then.

Clarity, boss and combat pass + edge-case tests (same day):
- A "How to play" page (goal, controls with the current key bindings, what to dodge, what to find, the heart rule) opens once on first play and is always in the pause menu. Esc on the auto-opened page returns to the game. An always-on key strip sits at the bottom right; ability keys appear when unlocked.
- Running out of hearts now restarts the whole level from the beginning (found items stay found). The pause option is now "Restart level".
- Iron Sentinel redrawn: inked outlines, shaded stone and iron, carved bands, rivets, crack, moss, glowing core and visor, contact shadow, steam vents, hot fist on the stomp wind-up. Seen in game, including the full waking beat (dormant, then rising, eye and core light, flare).
- Combat feel: the slash sweeps open with a bright cutting edge; hits throw white sparks and a ring; the dash adds speed lines and a ring; Kael leans into each swing.
- Edge-case tests (7 new, 49 total): right edge; jumping at the left wall; repeated upward Super Bounce; being above the map; 120 random huge launches and dashes (no embedding in rock); falling out the bottom (respawn on solid ground); out of hearts restarts the level.
- Bug the tests found and fixed: being more than 200 px above the map counted as out of bounds and cost a heart even under normal gravity. Now only "past the floor in the direction of gravity" counts, and the side walls are tall enough that no launch clears them.
- Not covered: a scripted wall-climb to the top (the test only checks jumping at the wall), and the new slash/dash effects, which have not been seen in motion.

Clarity and enemy feedback (same day):
- First-time tips appear as a banner the first time the player meets spikes, a cracked wall or an enemy, and on reaching the last heart. Each shows once per save and names the current keys. A test checks the enemy tip.
- After losing every heart, the restarted level opens with "Out of hearts: the level starts again from the beginning".
- Enemies: contact shadow, a squash on every hit, and a small health bar once damaged.
- Seen in browser: Escape on the first-run help page returns to the game. Not seen: the tip banners, enemy shadows and health bars in motion (covered by the headless test and script checks only).

Small pass (same day):
- The first-run help page now opens right after Kael's wake-up dialogue instead of over the opening, and the "seen" flag is saved immediately. A headless probe checked the order: walk, wake dialogue, skip, help, Esc, walk on to the next tutorial line.
- Every boss gets a soft ground shadow from the Boss base class (it fades as a boss rises; the Sentinel draws its own).
- Sentinel phase 2: glowing heat cracks across the torso and an orange-red visor.
- Not seen in the browser: the boss shadows on the other three bosses and the Sentinel's phase-2 look.

User play-test fixes and combat feel (same day, user playing in Chrome):
- Cracked walls broke only to a fully charged slash, though the help said "hit them". Any swing or a dash now breaks them (small hit-stop and shake). They are redrawn pale with glowing cracks so they read as breakable. A new test checks both a plain swing and a dash (53 tests pass).
- The help page ran off the bottom of the screen with no way to scroll. It is now wider, with a scrolling body (mouse wheel, drag or keys). Seen in the browser: it fits, and the wheel scrolls it.
- Banner text overflowed its box ("Out of hearts"). The box now grows to fit and wraps long text. Not seen in the browser (no quick way to trigger a banner there).
- Combat feel: the camera kicks in the direction of each hit, harder on the third combo hit, charged slash and dash attack, and those finishers knock enemies 1.8× further. Kills freeze for 0.1 s with a small zoom pulse, a white ring and sparks. An attack pressed during a swing is buffered for 0.18 s instead of dropped. Not seen in motion yet.

Forge Titan and HUD pass (same day):
- The Sentinel's drawing kit (`_slab`, `_limb`, `_ball`, `_glow`, inked outlines) moved into the `Boss` base class for every boss.
- Forge Titan redrawn with it: contact shadow, plated legs, a riveted furnace hull, heat seams that brighten each phase and go white-hot on overheat, chimneys with ember mouths, a grilled helm with burning eyes, a framed furnace door that swings open, a resting off-arm, and a jointed hammer arm with a glowing strike face. Seen in captured frames (normal zoom and a wide shot).
- HUD:
  - Boss bar: gold frame, diamond end caps, gold phase markers, the name between gold rules, and a pale trail that drains after damage.
  - The quest line sits on a dark plate with a gold tick, in the upright body font.
  - The key strip is keycap chips; during boss fights it moves under the quest line (it overlapped the boss bar).
  - Seen in a captured frame; the damage trail has not been seen in motion.
- New `tests/capture.tscn` renders a boss fight to a PNG in an off-screen, unfocused window: region, output path, phase and wait time, plus an optional zoom for a wide shot. Use it when the browser pane is hidden.
- Not yet: Hollow Stag and Fractured Heart redraws.

Cutscene pass (2026-11-24, Phase 5 start):
- Cutscene shots now use the painted city layers, drifting slowly as parallax, instead of flat gradients and polygon islands. Each shot is tinted for its mood: golden for the opening, blood-red for the Sundering, dark red for the fall, night blue for Kael and the restored-night ending.
- In the Sundering and the fall, the near layers drop out of frame; in the restore ending they rise.
- Cinematic framing: letterbox bars, a side vignette, a fade through black when the shot changes, and typewritten captions over a soft gradient band.
- Kael's silhouette is redrawn: hooded cloak, rim light, a blowing scarf and the Engine's glow.
- `tests/capture.tscn` can now render a cutscene beat (`-- cut <kind> <beat> <secs> <out.png>`). Seen in captured frames: opening beats 0, 3, 4 and 5.
- Not seen: the heart, cradle and ending shots, and the motion itself (drift, fades, typing). The cradle shot keeps its own sky because it is in the Core.

Phase 4 start: Iron Depths painted (2026-12-03):
- New `tools/paint/depths_bg.py`: 5 parallax layers. A foundry cavern lit from below by molten iron, with distant rock walls and stalactites, blast furnaces with glowing arched mouths, shadowed gears, girders and hanging chains, and big flanged pipes up close. `preview_stack.py` now knows each region's layers.
- `terrain.py` has an iron style for the Depths: riveted plates with rust bleeding from the seams over dark rock, a steel deck edge instead of grass, a hot rim light, and no grass blades or flowers. 33 painted chunks, 18 deep.
- The old flat landmark gear is redrawn: inked teeth, spoke holes, a hub and a hot rim light.
- Boss bar moved to the top centre: arena floors sit at the screen bottom, so it covered Kael.
- Seen in captured frames: the Depths start and the Titan arena. Not seen: the rest of the Depths layout, and painted props for the Depths (none yet). Wilds and Core still use the old art.

Phase 4: Wilds and Core painted; last two bosses redrawn (2026-12-03):
- New `tools/paint/region_bg.py`:
  - Wilds: a moonlit night forest with stars, layered blue ridges, ancient branching trees (the city tree painter, recoloured) and vines with glowing seed pods.
  - Core: a violet nebula void around the Heart's glow, floating crystal shards, and crystal spires with soft pink halos hanging above.
- `terrain.py` gains a Wilds style (mossy blue-grey stone, teal grass, glowing violet flowers) and a Core style (violet stone with a crystalline cap, no grass).
- Old flat code-drawn landmark trees and pylons are hidden in regions that have painted backdrops.
- Hollow Stag redrawn with the boss kit: jointed legs with glowing hooves, a shaded barrel body, corruption cracks that fade as it is purified, a ruffed neck and head, and an inked, luminous branching antler crown that flares on the charge.
- Fractured Heart redrawn: a faceted crystal heart shaded facet by facet, a glowing core, fractures that spread and leak light with damage, a turning hexagonal ward when shielded, and faceted shards with glow tethers.
- Seen in captured frames: the Wilds start and Stag arena, the Core start and Heart arena. Not seen: the rest of either layout, or the bosses in motion.
- All four regions and all four bosses now use the new art. Still missing: painted props for the Depths, Wilds and Core, and a full play-through.

Each phase ends with: launch, error check, gameplay test, visual comparison with `DESIGN_BIBLE.md`, notes here, and a Git checkpoint.

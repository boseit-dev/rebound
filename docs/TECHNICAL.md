# REBOUND — technical notes

## Shape of the project

Everything is built in code from `class_name` scripts. The only scene file is `scenes/main.tscn`, which holds the router.
All visuals are procedural `_draw()` calls, and all audio is synthesised offline. No imported art.

```
scenes/main.tscn          router node (scripts/main.gd)
scripts/
  main.gd                 menu → opening → regions → choice → ending → credits → completion, with fades
  systems/game.gd         autoload "Game": settings, key binds, difficulty, save slots, progress helpers, hit-stop
  systems/audio.gd        autoload "Audio": SFX pool, cross-faded music, ambience, volume buses
  systems/fx.gd           pooled code-drawn particles (one additive, one normal layer per world)
  data/                   palettes, story text, region list, generated region maps
  world/                  Level (grid, collision, chunks), GameWorld (builds a region), camera, background, objects
  player/                 Player controller, procedural art, scarf, Echo companion
  combat/                 projectiles, ground shockwaves
  enemies/                Enemy base + 8 types
  bosses/                 Boss base + 4 bosses
  ui/                     HUD, dialogue, menus, settings, rest/upgrade menu, completion screen
  cutscenes/cutscene.gd   opening, ending choice, ending, credits
tools/                    build_maps.py + mapkit.py (levels), gen_audio.py (audio)
tests/                    check_scripts.tscn (parse all), run_tests.tscn (gameplay)
```

## Levels

Regions are painted in Python (`tools/build_maps.py`) with a small DSL (`tools/mapkit.py`).
Each region is a grid of 32 px tiles plus markers with parameters. The builder:

1. runs a reachability search that uses the player's real movement limits: jump ≈3 tiles up and ≈5 across,
   perfect rebound 5 up, Super Bounce 7 up, pads, wall clings, air dash, gravity fields and moving platforms;
2. fails if any checkpoint, collectible, shrine, NPC, switch, exit or boss marker can't be reached;
3. writes `scripts/data/region_<id>.gd` as a constant dictionary.

The checker is deliberately generous. It proves nothing is sealed off, not that a jump feels good, so every
change still needs a play-through.

`Level` turns the grid into merged rectangle collision shapes. One-way platforms use a separate collision layer.
Hazards (spikes, lava) are checked against the grid rather than with physics areas, which is cheaper.
Rendering is split into 16×16-tile chunks, so off-screen chunks cost nothing.

## Player

`Player` is a `CharacterBody2D` state machine: NORMAL, DASH, SLAM, BOUNCE, HURT, DEAD, LOCKED. Physics is fixed at
60 Hz and frame-rate independent. Difficulty never changes movement constants, only damage, health, parry window,
energy gain and invulnerability frames (`Game.DIFF`).

Rebound Engine energy is stored as cells of 100. Perfect rebounds, parries and hits refill it.
Super Bounce, Air Recovery and Overcharge spend it.

## Combat

Hit detection uses rectangles. Anything in the `hurtable` group implements `hit_rects()` and
`take_hit(dmg, dir, kind, at)`. The `kind` string (light, charged, slam, reflect, shock, dash, dev…) lets enemies
and bosses react differently: wardens' shields break only to heavy kinds, and the Sentinel kneels to reflected shots.
Enemies only think inside an activation range around the player.

## Saves

- Three slots in `user://save_N.json`, written atomically through a `.tmp` file; the previous version is kept as `.bak`.
- `read_slot` falls back to the `.bak` copy when the main file is missing or corrupt, and renames a corrupt file to `.corrupt`.
- `sanitize` rebuilds every save from defaults and only accepts values of the right type and range, so a
  hand-edited or damaged file can't crash the game.
- Restarting from a checkpoint reloads the region from the saved state; it never deletes progress.
- Settings and key binds are saved separately in `user://settings.json`. On the web, `user://` is browser storage (IndexedDB).

## Audio

`tools/gen_audio.py` builds:
- 63 sound effects as WAV, which Godot compresses to QOA on import;
- 13 music loops and 4 ambience beds as Ogg Vorbis, using ffmpeg's built-in `vorbis` encoder.

Music is a small step sequencer with pads, bass, arpeggios, FM bells and drums. Reverb tails wrap onto the start,
so every loop is seamless. Everything is seeded per sound, so reruns are identical.

## Web build

- Single-threaded template (`thread_support=false`), so no cross-origin isolation headers are needed.
- GL Compatibility renderer. 2D MSAA is off because WebGL can't do it.
- Debug builds accept `?region=0..3` (and `?zoom=`) in the URL to jump straight into a region with that
  region's abilities. They also enable F1–F4 (jump to a region), F5 (all abilities and full energy),
  F6 (25% boss damage) and F7 (teleport to the boss arena). Release builds ignore all of these.

## Known limits

- Desktop export templates were not downloaded (by choice, to save 1.2 GB), so only the web build has been produced.
- Performance has been checked by eye in Chromium only; there's no frame-time profiling yet.

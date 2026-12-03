# REBOUND

*Every impact is an opportunity to rise again.*

A cinematic fantasy 2D action-platformer built in **Godot 4.7** (GDScript, GL Compatibility renderer).
Kael, a young explorer in the shattered sky-world of Aetherfall, finds the Rebound Engine: a device that
turns every fall, hit and collision into upward force. Recover four fragments of the lost Heart of Gravity
across the Fallen City, the Iron Depths, the Lost Wilds and the Gravity Core, then decide what to do with it.

## Controls (defaults, all rebindable in Settings → Controls)

| Action | Keyboard | Gamepad |
|---|---|---|
| Move | A / D or ← / → | D-pad |
| Jump (hold for height) | Space / W / ↑ | A |
| Dash | Shift | B |
| Attack (hold to charge) | J or left mouse | X |
| Parry | K or right mouse | RB |
| Super Bounce | L | Y |
| Overcharge | F | LB |
| Interact | E | Back |
| Pause (hold to skip scenes) | Esc / P | Start |

Aim Super Bounce and the Rebound Dash with the direction keys; hold Down and attack in mid-air to Slam.
Land on the ground or a foe with good timing for a **perfect rebound**.

## Running it

```bash
~/Applications/Godot.app/Contents/MacOS/Godot --path ~/Claude/Games/rebound
```

## Building the web version

```bash
cd ~/Claude/Games/rebound && ~/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --export-release "Web" exports/web/index.html
```

Serve `exports/web/` over HTTP (e.g. `python3 -m http.server 5280 -d exports/web`). The build is single-threaded,
so it needs no special COOP/COEP headers and works on itch.io as an HTML5 upload (zip the contents of `exports/web`).

## Tests

```bash
cd ~/Claude/Games/rebound && ~/Applications/Godot.app/Contents/MacOS/Godot --headless --path . res://tests/check_scripts.tscn
```

```bash
cd ~/Claude/Games/rebound && ~/Applications/Godot.app/Contents/MacOS/Godot --headless --path . res://tests/run_tests.tscn
```

The first test parses every script. The second runs gameplay tests: saves and corruption recovery, every region
building, enemies dying, boss phases, and run/jump/dash. See `docs/TEST_CHECKLIST.md` for the manual pass.

## Regenerating content

- Levels: `python3 tools/build_maps.py` (writes `scripts/data/region_*.gd` and fails if any key marker is unreachable).
- Audio: `python3 tools/gen_audio.py` (needs numpy, scipy and ffmpeg; writes `assets/audio`).

More detail is in `docs/TECHNICAL.md`. Credits and licences are in `docs/CREDITS.md`.

## AI use

REBOUND was built with Claude (Anthropic), an AI coding assistant. Claude wrote the game code,
the level data, and the Python scripts in `tools/` that paint the backgrounds and terrain
(`tools/paint`) and synthesise the music and sound effects (`tools/gen_audio.py`). No
image-generation or audio-generation AI model was used: every picture and sound comes from
those scripts running locally. The fonts are Fraunces and Nunito (SIL Open Font License 1.1).

## Licence

Code and generated assets: MIT (see `LICENSE`). Fonts: SIL OFL 1.1 (`assets/fonts`).

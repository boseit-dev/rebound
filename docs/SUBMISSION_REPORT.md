# REBOUND: Harvest submission report (2026-12-03)

Rules source: https://itch.io/jam/harvest (read 2026-12-03).
Deadline: **4 Dec 2026, 11:59 PM EST** (5 Dec 04:59 UTC, about 3:59 PM Sydney time on 5 Dec). No grace period.

## Ready

| Item | State |
|---|---|
| Web build | Release export in `exports/web`, threads off, so it runs on itch without special headers. Loads in a browser with no console errors. |
| Upload ZIP | `dist/rebound-web.zip` (36 MB, 9 files, `index.html` at the root). |
| Tests | 53 automated tests pass and all 67 scripts compile. |
| Menus | Every panel fits the screen or scrolls. Checked at about 1000×570. |
| Licences | `LICENSE` (MIT, code and generated assets). Fonts are under OFL 1.1, with the licence text in `assets/fonts`. No third-party art, music or samples. |
| Disclosure | A separate AI-use document goes to the organisers directly (kept out of the repo at their request). |
| Theme | Matches "Bounce Back!": Super Bounce, parry returns, the Rebound Dash, and a story about rising again. |

## Rule check

| Rule | Meets it? |
|---|---|
| Runs in the browser on itch | Yes, once uploaded. |
| Open source on GitHub | Yes: https://github.com/boseit-dev/rebound (public). |
| Team of 3 or fewer, age 13–18 | Your call. |
| No NSFW, hateful or graphic content | Yes. |
| "No more than 1/3 of your project can be written using AI" | Organisers gave permission to use AI (per the developer, 2026-12-03). Disclosed in the README and on the itch page. |
| "AI-generated assets (art, music, etc.) are not allowed" | Covered by the same permission. No image or audio model was used; the art and audio come from scripts in the repo. |
| "You may not write your game description using AI" | Drafted in `docs/ITCH_PAGE.md` under the same permission. Edit it into your own words if in doubt. |

## You need to do

1. On itch, create a new project:
   - Kind of project: HTML.
   - Upload `dist/rebound-web.zip` and tick "This file will be played in the browser".
   - Viewport: 960 × 540, with the fullscreen button on.
   - Paste the text from `docs/ITCH_PAGE.md` (description, controls, AI note, GitHub link).
   - Submit to the jam before the deadline.

## Not done

- **No full code rewrite or simplification pass.** The 53 tests cover the mechanics, and a big rewrite a day before the deadline is the riskiest option.
- **No full browser play-through of all four regions.** The regions and bosses were checked through captured frames and the tests.
- **Sound effects are not compressed.** The 63 sound effects are still WAV files. The total download is about 36 MB zipped.

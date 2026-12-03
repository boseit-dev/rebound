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
| Disclosure | The README has an "AI use" section, and the in-game credits say the game was made with Claude. |
| Theme | Matches "Bounce Back!": Super Bounce, parry returns, the Rebound Dash, and a story about rising again. |

## Rule check

| Rule | Meets it? |
|---|---|
| Runs in the browser on itch | Yes, once uploaded. |
| Open source on GitHub | **Not yet.** There is no remote. You need to create the repo and push it. |
| Team of 3 or fewer, age 13–18 | Your call. |
| No NSFW, hateful or graphic content | Yes. |
| "No more than 1/3 of your project can be written using AI" | **No.** Claude wrote almost all of the code. |
| "AI-generated assets (art, music, etc.) are not allowed" | **At risk.** No image or audio model was used, but the art and audio come from scripts that Claude wrote. Organisers may count that as AI-generated. Ask in #harvest-jam. |
| "You may not write your game description using AI" | The itch description is **left for you to write**. I did not draft one. |

Bottom line: as the project stands, REBOUND does not meet the one-third AI rule. Submitting it as it is risks disqualification. To enter honestly, either ask the organisers in #harvest-jam with the full disclosure, or make the game substantially your own work first.

## You need to do

1. Decide whether to enter, given the AI rules above.
2. Create a public GitHub repo and push: `git remote add origin <url> && git push -u origin main`.
3. On itch, create a new project:
   - Kind of project: HTML.
   - Upload `dist/rebound-web.zip` and tick "This file will be played in the browser".
   - Viewport: 960 × 540, with the fullscreen button on.
   - Write the description yourself. Put the controls, the GitHub link and the AI disclosure from the README on the page.
   - Submit to the jam before the deadline.

## Not done

- **No full code rewrite or simplification pass.** The 53 tests cover the mechanics, and a big rewrite a day before the deadline is the riskiest option.
- **No full browser play-through of all four regions.** The regions and bosses were checked through captured frames and the tests.
- **Sound effects are not compressed.** The 63 sound effects are still WAV files. The total download is about 36 MB zipped.

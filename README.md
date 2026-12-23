# Twelve frames

A quiet photography and editing puzzle, set across one day in Lagos. Pick a feeling, take twelve black and white photos in three of six places, then put five in order for an audience and five critics. What people feel about a photo depends on the one before it, after the Kuleshov effect in film editing.

The whole game is `index.html`. There is no build step: open it in a browser.

## Hosting

GitHub Pages serves the `main` branch as it is. `preview.jpg` is the picture shown when someone shares the link. The address in the `og:` tags of `index.html` is written in by hand, so change it if the site moves. The address on the photo strip follows the site by itself.

## Tests

Need Node and Playwright with Chromium. Screenshots go to `tests/out/`.

- `node tests/game.js`: every place across many seeds, scoring, sound, and a full verdict
- `node tests/phone.js`: phone layout and frame rate on a slowed processor
- `node tests/site.js`: the game as a hosted website, with saved rolls, the pace prompt, the space bar and the photo strip

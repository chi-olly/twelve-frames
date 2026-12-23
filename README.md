# Twelve frames

A quiet photography and editing puzzle, set across one day in Lagos. Pick a feeling, take twelve black and white photos in three of six places, then put five in order for an audience and five critics. What people feel about a photo depends on the one before it, after the Kuleshov effect in film editing.

The whole game is `index.html`. There is no build step: open it in a browser.

## Tests

Need Node and Playwright with Chromium. Screenshots go to `tests/out/`.

- `node tests/game.js`: every place across many seeds, scoring, sound, and a full verdict
- `node tests/phone.js`: phone layout and frame rate on a slowed processor

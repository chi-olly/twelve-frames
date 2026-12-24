# Twelve frames

A quiet photography and editing puzzle, set across one day in Lagos. Pick a feeling, take twelve photos in three of six places (Obalende, Balogun Market, Makoko, a barber shop in Yaba, Ojuelegba in the rain, a compound in Mushin), then put five in order for an audience and five critics. What people feel about a photo depends on the one before it, after the Kuleshov effect in film editing.

The whole game is `index.html`. There is no build step: open it in a browser.

## Hosting

GitHub Pages serves the `main` branch as it is. `preview.jpg` is the picture shown when someone shares the link. The address in the `og:` tags of `index.html` is written in by hand, so change it if the site moves. The address on the photo strip follows the site by itself.

## Judging by people

A player can send their five photos to real people, who say what they feel before they see what was meant. This runs only on the hosted site. The answers live in a Supabase project, set up by `supabase/migrations`. The browser can call three functions there and read no tables, so the key in `index.html` is safe to publish.

The daily feeling gives everyone the same feeling and place each day, from the list in the `daily_feeling` migration. A player judges two photos first, and only then does the server send the feeling, so nobody judges knowing the answer. The page then gives up to three clues to guess it from (`CLUES` in `index.html`), which stay on screen while the player takes the photo, with a tip on what to look for (`TIP`). If there are too few photos to judge, the day opens anyway. Days change at midnight in Lagos.

Each player has a character of their own who stands somewhere in every place and is the one person they can direct. A look is ten digits stored in the photo as `c`, so anyone who opens the photo sees the same person. The name stays in the player's browser and is never sent. Unlocks are listed in `LOCKS` in `index.html`.

## Lessons

Each lesson teaches one skill: notice it, try it, then say what it did to you. Lesson 1 is distance. The place is cleared of everyone but one person (`solo`), and time stops after the first photo, so distance is the only thing that changes. The page checks only facts, such as whether there is a face in the frame. The player says what they feel. Lesson 2 is eyes: the frame locks too, and only where the person looks can change. Lesson photos stay on the page and are never saved or sent.

## Changing scenes

Photos are stored as numbers and redrawn, so changing how a scene moves or looks also changes photos already sent out. Free Supabase projects pause after about a week without use and must be woken from the dashboard.

## Tests

Need Node and Playwright with Chromium. Screenshots go to `tests/out/`.

- `node tests/game.js`: every place across many seeds, scoring, sound, and a full verdict
- `node tests/phone.js`: phone layout and frame rate on a slowed processor
- `node tests/site.js`: the game as a hosted website, with saved rolls, the pace prompt, the space bar and the photo strip
- `node tests/judge.js`: sending photos out and answering, against a stand-in for the server
- `node tests/daily.js`: the daily feeling, against a stand-in for the server
- `node tests/character.js`: the player's own character
- `node tests/lesson.js`: the two lessons

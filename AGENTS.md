# Day 23: Daily life after stroke

Day 23 of 40 for 40, Wednesday 2 December 2026, built live on Twitch. Shared context for every repo lives in `../AGENTS.md`.

**Status:** building the MVP. A web app at `build40for40.com/day23/` (Vue 3 and Vite, served by one Worker with a D1 database), from the kit's `templates/web-app`. One `package.json`, so npm.

## What we're building

The family writes the day as a list. The person sees one thing at a time, does it, and taps a card to tick it. Any NFC card works (an old Oyster, a bank card, the Day 11 nail chip): an iPhone Shortcuts automation per card opens that card's tap link.

- **Items repeat every day,** and ticks are kept per UK date. Each item has a title the family writes and a **card** (`medicine`, `water`, `food`, `walk`, `wash`, `dress`, `out`, `other`). A tap ticks the next undone item with that card, whatever the title says. The family view guesses the card from the title and the family can change it.
- **Pages** (hash routes under `/day23/`): `#/l/<listId>` is the person's one-thing view, `#/l/<listId>/family` the family view (add, tick, undo, remove, and the card links for Shortcuts), `#/l/<listId>/tap/<card>` is what a card opens. The home page makes a demo list with a made-up day.
- **API** under `/day23/api/v1/lists/<listId>/`: `GET today`, `POST tap {card, by}`, `POST items {title, card?, time?, note?, addedBy?}`, `PATCH items/<id> {done}`, `DELETE items/<id>`, `POST seed`. The shared types and rules (`nextItem`, `tapTarget`, `guessCard`) are in `src/shared/list.ts`, used by both sides.
- **Medicine needs a real tap.** `POST tap` with `by: "mum"` and `card: "medicine"` answers 409 `medicine_needs_tap`.
- **Mum,** Spectrum's (Day 21) voice handler, is being taught to read this list and tick by conversation, on a branch in the `day21` repo. She calls this API.
- **No accounts yet.** A list is whoever knows its id. Fine for the demo, not for real people's data.

## Commands

- `npm run dev`: applies the D1 migrations locally, then Vite on 5173 and the Worker on 8787. Open http://localhost:5173/day23/.
- `npm test`, `npm run build`.
- Before the first deploy: `npm run wrangler -- d1 create day23`, put its id in `wrangler.jsonc`, and apply `migrations/` with `npm run wrangler -- d1 migrations apply day23 --remote`.

## The problem

From the site, submitted by "as":

> People recovering from stroke or brain injury (attention, memory and sequencing difficulties) moving to supported independent living need help holding daily life together. Build an open-source, modular companion app for iPad/iPhone: a very simple one-task-at-a-time user view plus an admin view for family/carers. Start with: daily planner, appointments, cooking (guided recipes, shopping, food expiry alerts) and a weekly/monthly budget tracker. Needs: no typing, big buttons, UK/EU data with export, GDPR-aware. The first user will help test the initial build and shape its development going forward.

## Open

- Name: TBC. The repo gets renamed once the app has one, and is served at `build40for40.com/<app>/`.

## Rules

Use obviously fake people and data in fixtures and tests. Nothing about the real problem owner or their family goes in this repo.

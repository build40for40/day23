# Tick

Tick is Day 23: daily life after stroke.

Day 23 of 40 for 40, Wednesday 2 December 2026, built live on Twitch. Shared context for every repo lives in `../AGENTS.md`. The app is called **Tick** and its website is build40for40.com/tick. The code still uses the slug `day23` (repo, routes, folders, app ID) until the rename lands.

**Read `brand/brand.json` before building any UI or writing anything users will see.** `brand/tokens.css` has the same values as CSS custom properties; the Flutter app takes them into its theme.

**Status:** a basic first build. A to-do list for someone recovering from a stroke: one thing at a time, alarms that bring them back to it, and a way for family to set up the list and see what got done. It started as a copy of the Day 21 repo (`build40for40/day21`), keeping its alarms, test clock, JSON store and Worker plumbing and dropping everything else.

- **Form factor:** a Flutter phone app for Android and iOS, plus two plain web pages. Setup, commands and CI are in `README.md`.
- **Layout:** a monorepo. The Flutter app lives in `apps/mobile/` (run Flutter commands from there). `workers/api` is the Cloudflare Worker: the API under build40for40.com/day23/api/v1 (until the rename), and the web pages at build40for40.com/tick as static files from `workers/api/landing/tick/`. CI workflows are filtered by path, so each runs only when its component changes.
- **JavaScript and TypeScript dependencies:** pnpm, as one workspace. `pnpm-workspace.yaml` lists the packages (`workers/*`, `packages/*`), the only lockfile is the root `pnpm-lock.yaml`, and the pnpm version is pinned in the root `package.json`. Run `pnpm install` from the root and `pnpm --filter <package> add <dep>` to add a dependency. Never npm or yarn, and never a `package-lock.json`.

## The problem

From the site, submitted by "as":

> People recovering from stroke or brain injury (attention, memory and sequencing difficulties) moving to supported independent living need help holding daily life together. Build an open-source, modular companion app for iPad/iPhone: a very simple one-task-at-a-time user view plus an admin view for family/carers. Start with: daily planner, appointments, cooking (guided recipes, shopping, food expiry alerts) and a weekly/monthly budget tracker. Needs: no typing, big buttons, UK/EU data with export, GDPR-aware. The first user will help test the initial build and shape its development going forward.

## From the definition session

Notes are on the Superthread page "Day 23 - Stroke Recovery Companion App" (https://app.superthread.com/40for40/page-192-day-23-stroke-recovery-companion-app).

- **The reframe:** help someone with a broken internal to-do list feel independent while their family worries less. An all-in-one app is likely to overwhelm, so we pick one lane and make it really good.
- **Who it's for:** the stroke survivor first. The family or carer view comes second, mainly so they can see that things got done.
- **When it bites:** after support ends. Therapy at home, then community rehab, then nothing. The move to independent living is the moment the help drops away.
- **Reassurance without nagging.** Families spend a lot of time checking in ("did you eat?") and reminders feel like nagging. Being managed feels infantilising, so the person stays in charge even when someone else sets things up.

### What the user is dealing with

- **Fatigue:** the biggest complaint, and rest doesn't fix it. A busy morning can wipe out the afternoon.
- **Attention:** losing track halfway through a task. Noise and clutter make it worse.
- **Memory:** forgetting what comes next (did I take my pills, is the hob on), not the past.
- **Sequencing:** each step is doable, ordering them isn't. Cooking is the classic failure.
- **Aphasia:** about one in three have trouble with words, reading or typing.
- **Neglect and vision loss:** some people ignore one side of the screen or the room.
- **One hand:** weakness on one side is common.
- **Mood:** depression and lost confidence are common, and a failed task feels like proof they can't cope.
- **Good and bad days are unpredictable,** so everything has to work on a bad day.

## Design rules

- **One thing at a time.** The person only ever sees the next thing: an icon, a few words and one big Done.
- **Same layout every day.** Nothing moves when the words change. Done sits in the middle, reachable one-handed, and nothing that matters is at an edge.
- **No typing** in the person's view, ever. Typing belongs to the family.
- **Calm.** A missed thing just stays next. No red, no streaks, no counts of what was missed.
- **High contrast and large.** A rich casing (oxblood, walnut or marmalade) around a cream card, walnut ink on cream, and teal only for Done and the time slice (`brand/brand.json`). The web pages in `workers/api/landing/tick/` are on these tokens.
- **Medicine is ticked by the person and nobody else.**
- **All times are Europe/London.**
- **Pictures and icons alongside text,** and few words.
- **Heavy things go in the morning,** and the day stays light.
- **Family or a carer does the setup.** The person does the doing.
- **Gentle check-ins** ("finished breakfast"), never a live tracker.
- **It joins the routines people already have** (pillboxes, whiteboards, alarms) and doesn't fight them.

## What's built

- **The list** (`workers/api/src/list.ts`): a list is the items that make up a day, and they repeat every day. Each item has a title, a time of day (`HH:MM`, UK), a kind (`medicine`, `meal`, `appointment`, `task`), an optional note and a card (`medicine`, `water`, `food`, `walk`, `wash`, `dress`, `out`, `other`). The card picks the icon and is what a tap ticks. Medicine always has both the medicine kind and the medicine card. A new list is seeded with a made-up day anchored on medicine and three meals.
- **Storage** (`workers/api/src/day_list.ts`): one `DayList` Durable Object per list, keyed by the list's id, which is 22 random characters. It holds the items and, for each UK date, what was ticked, when and by whom. **No accounts:** a list is whoever knows its id, so the links are only for family and carers. That's fine for a first build, not for real people's data.
- **API** under `/day23/api/v1`:
  - `POST /lists` starts a seeded list and answers its id with today.
  - `GET /lists/:id/today` answers `{date, now, items}`: the items in time order with `done`, `doneAt` and `doneBy`, and `now` is the first one not done.
  - `POST /lists/:id/tap` with `{card, by}` ticks the first thing not done with that card and answers `{ticked, next}`. `by` is a short lowercase word for who ticked: `tap` and `button` are the person, and anyone else (`family`, another app ticking by conversation) gets a 409 `medicine_needs_tap` on the medicine card. An optional `id` ticks that item instead: a 404 `no_item` if it isn't on the list, a 409 `wrong_card` if its card isn't `card`, and no error if it's already done. The app sends `id` with every tick; leaving it out works as before, so the Day 21 contract is unchanged.
  - `PUT /lists/:id` with `{items}` is the family replacing the list. Items sent with their `id` keep today's tick.
  - `PATCH /lists/:id/items/:itemId` with `{done, by}` ticks or unticks one named item, for the family view. `by` defaults to `family`, so medicine is refused here too, and undoing works for anything.
  - `GET /lists/:id/export` is the list and every day's history as JSON.
  - An unknown list is a 404 everywhere. `today` and `tap` are a contract with the Day 21 Worker, which reads and ticks this list (its `src/day23.ts`), so change their shapes on both sides.
- **Web pages** (`workers/api/landing/tick/`, plain HTML and JavaScript, built for 390px, sharing `tokens.css` and the stroke icons in `icons.js`): `/tick/` is the landing page (the kitchen hero photo, the problem, what gets hard and what Tick does, the three views, and a waitlist twice that posts to the site Worker's access form as app `tick`, saved to D1), `/tick/today?list=<id>` is the one-thing view on Lawrence's Day clock design, not the app's casing: a warm paper screen, a big light clock in the phone's own font with the day beside it, the card with Done, the next thing peeking out (beside the card in landscape, under it in portrait), then "done today" and Undo for six seconds. The landing page's hero photo, gallery picture and lock screen drawing show this face, and `/tick/family?list=<id>` is the family view. Both ask the Worker again every ten seconds. The Worker redirects the old `/day23/` and `/day23/family` links there, keeping `?list=`. `/day23/t/<card>` stays where it is, because stickers carry that link: a page saying the sticker works with the app, and it never ticks anything.
- **Family view** (`workers/api/landing/tick/family.*`, laid out like the family panel in Lawrence's day clock design): web only, never in the app, so the person's phone doesn't lead into it. Built for the carer's phone first. With no list it offers to start one or open one from its code or link. With a list it shows today's items with when and by whom each was ticked, ticks and undoes (never medicine), removes items, changes one when you tap its words, adds to every day with a time, a note and a picture guessed from the title until the family picks one, and shows the list code to paste into the phone. It's the only place with typing. The landing page at /tick is meant to link to it.
- **The app** (`apps/mobile/lib/`): `ui/home_screen.dart` is the one screen. On first launch it starts its own list; the family points it at theirs by pasting the list code from the family view into the setup panel. `ListController` (`services.dart`) fetches the list every 30 seconds and when the app comes back to the front. Done counts on the phone straight away and is queued (with the item's id and who ticked) until the Worker has heard it, so it works with no signal.
- **Alarms** (`apps/mobile/lib/escalation/`): `alerts.dart` turns the list into reminders (pure): one per item at its time, for what's left of today and then every item for the next six days, up to 60, because the list repeats and iOS holds 64. `escalation.dart` books them with `flutter_local_notifications` (alarm clock mode on Android with an inexact fallback, in the alarm category so Do Not Disturb lets them through, and time sensitive on iOS). They're rebooked whenever the list is fetched, something is ticked or the test clock moves, so a ticked item loses today's reminder. They fire offline and with the app closed, from the last list the phone fetched.
- **Over the lock screen** (Android): medicine, meal and appointment reminders take over the screen (`takesOverScreen` in `alerts.dart`), and the rest stay ordinary alarms so a full day doesn't nag. They're full screen intents: the phone lights up and shows the app's own screen over the lock without unlocking. `MainActivity.kt` only turns on showing over the lock when a reminder opens it while the phone is locked, turns it off when the phone is unlocked, and tells Flutter whether the phone is locked (`escalation/phone_lock.dart`). Anything reachable over the lock is reachable without the PIN, so while it's locked the app shows the next thing and Done and nothing else: no cog, and locking closes the panel.
- **Always on the lock screen** (Android, a switch in the setup panel, on by default): the same one-thing screen every time the locked phone is woken, not only when a reminder fires. `LockScreenService.kt` is a small foreground service that listens for the screen coming on and, if the phone is locked and the app isn't already showing, sends a silent full screen notification to bring it in front. It never does that as the screen goes off, which wakes the phone straight back up. Home or a swipe leaves for the ordinary lock screen, and the next wake brings it back. It restarts after a reboot or an update. It costs a second, minimal notification that stays up while it's on.
- **What's next** (Android): a quiet notification that stays up with the next thing, its time and a Done. Done ticks it in the background without unlocking the phone (`doneFromNotification` in `main.dart`), medicine included, since it's the person's own phone. It's in the alarm category so Do Not Disturb doesn't hide it, and public so it reads in full on the lock screen.
- **Stickers** (`apps/mobile/lib/nfc/`, Android only for now): family sticks NFC stickers where things happen (pill box, kettle, front door), each standing for one card. Tapping the phone on one ticks a thing with that card as `tap`, offline too. `tap_decision.dart` decides, on the phone: it ticks straight away only when exactly one thing with that card is due (an hour before its time to two hours after), otherwise asks about the nearest one with a Yes where Done sits and a quiet Not yet; nothing left with that card says so; the same sticker twice within two minutes of a tick does nothing. A sticker holds `https://build40for40.com/day23/t/<card>` then an Android Application Record for the app, never the list (`sticker.dart`). With the app open, reader mode reads it in place; with it closed, the AAR opens the app on an `NDEF_DISCOVERED` intent that `MainActivity` hands to Dart, with no domain verification needed. Android reads no tags while the phone is locked, so locking drops a question still on screen. `stickers.dart` hides NFC behind `Stickers`, faked in tests. The family makes and checks stickers on their own screen (`ui/stickers_screen.dart`, from the cog, hidden while locked): every card with how many stickers it has, a Make one per card that asks before changing a sticker that ticks something else, and while it's open a tap only says what a sticker is (a card, blank, or not one of ours) and ticks nothing. The counts come from `ListStore`, which keeps each sticker's tag id and card as this phone last wrote or checked it, so they're only what this phone has seen.
- **Setup and test panel** (`apps/mobile/lib/ui/debug_panel.dart`, the cog): shows the list code, copies the family link, follows another list, opens the stickers screen, moves the app's clock ahead of the phone's (booking the reminders that much sooner, so "10s before next reminder" makes the phone's own alarm fire), and lists the reminders with a button to fire one now. On by default for now; `--dart-define=TEST_PANEL=false` leaves it out.
- **Storage on the phone:** one JSON file (`ListStore`): the list id, the last day fetched, Done presses still to send and the test clock's offset.
- **Limits:** a `Limiter` Durable Object counts 120 requests a minute per IP, and 10 new lists per IP per UK day.

## How this repo works

- **One API base.** Every route lives under `/day23/api/v1`. The app reads its base from `lib/config.dart`, which defaults to production and takes `--dart-define=API_BASE=...` for local dev.
- **Tests never reach the network.** The app's tests swap in `http`'s `MockClient` and fake the phone (`test/support/fakes.dart` has both); the Worker's run in the Workers runtime through `@cloudflare/vitest-plugin`. App tests sit in `apps/mobile/test/`, mirroring `lib/`; Worker tests sit next to their source as `*.test.ts`.
- **CI tests everything, deploys the Worker and releases the Android app.** PRs and pushes to `main` run the Flutter analyze and tests (`app.yml`) and the Worker typecheck and tests (`api.yml`). Merging to `main` deploys the Worker from `api.yml` once its tests pass, and `app-build.yml` publishes a release signed APK as a GitHub Release when the app changed (signed by the `ANDROID_KEYSTORE_*` secrets; without them it skips the release).
- **App ID:** `com.build40for40.day23` on both platforms, a placeholder until the app has a name.
- **Real hardware is checked on a phone.** Notifications with the app closed can only be proven on a device, so say in the PR what was tried on which phone.

## Not built yet

- Accounts, or any other lock on a list beyond its id. Needed before real people's data goes in.
- Deleting a list and its history (the GDPR other half of export).
- NFC cards that tick by tap, from the first prototype.
- Different lists for different days of the week.
- Cooking, shopping, food expiry and the budget tracker from the brief.
- The rename to Tick: the repo, the API path (`/day23/api/v1`), `package.json` and the app ID still say `day23`. The web pages are already at build40for40.com/tick.

## Decided

- **The name is Tick,** served at build40for40.com/tick. The clock ticks and you tick things off. The brand is Kitchen Radio, in `brand/brand.json` and `brand/tokens.css`. The name shortlist is in `brand/names.md`. The landing page is `workers/api/landing/tick/`, served at build40for40.com/tick by the same Worker, with a copy of `brand/tokens.css` beside it.
- **No voice in this app for now.** If it comes: never the phone's own speech-to-text or text-to-speech, LiveKit for now without being tied to it, and the voice answers what the person reports ("I took my medicine", "well done") more than it gives orders, because stroke-affected speech may trip it up.

## Still open

- **Where the data lives.** The site brief says UK/EU data with export, the session notes say local data with export. Today the list lives in the Worker.

## Parked

Raised in the session and not being built: an energy battery ("spoons") that shapes the day's list, a fridge photo that spots food about to expire, a private family feed of cooked meals, one tablet per room acting as a "what's next" clock, smart home sensors, an emergency button, and a custom pillbox.

## Rules

Use obviously fake people and data in fixtures and tests. Nothing about the real problem owner or their family goes in this repo.

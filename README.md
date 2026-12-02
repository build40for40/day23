# Day23

Day 23 of 40 for 40: a to-do list for someone recovering from a stroke. One thing at a time, alarms that bring them back to it, and a page for family to set up the day and see what got done. A Flutter app for iOS and Android, plus the Cloudflare Worker that keeps the list and serves two web pages.

## Layout

```
apps/mobile/          Flutter app: the one-thing screen, alarms, setup and test panel
  lib/list/           the day's list, UK time, JSON store
  lib/escalation/     a reminder per item and scheduling them
  lib/api/            the Worker's list routes
  lib/ui/             screens: the one-thing view and the setup panel
workers/api/          Worker at build40for40.com/day23/api/v1: lists in a Durable Object each
workers/api/landing/  The web pages, served by the same Worker
  tick/index.html     /tick/                     the landing page
  tick/today.html     /tick/today?list=<id>      the one-thing view, the same face as the app
  tick/family.html    /tick/family?list=<id>     the family view: write the day, see what's ticked
pnpm-workspace.yaml   pnpm workspace: one lockfile for every JS and TS package
.github/workflows/    CI, filtered by path
```

## Setup

```sh
brew install pnpm                      # version pinned in package.json
brew install --cask flutter            # version pinned in apps/mobile/pubspec.yaml
(cd apps/mobile && flutter pub get)
pnpm install                           # every JS and TS package, from the repo root
```

iOS builds need full Xcode; Android builds need Android Studio or the Android SDK with Java 17. Without either, `flutter test` still runs, and the `App build` workflow can build both platforms when started by hand.

## Run it locally

Start the Worker, then open the pages or point the app at it:

```sh
cd workers/api && pnpm dev                                                # :8787
open http://localhost:8787/tick/family                                     # start a list, land on its family page
cd apps/mobile && flutter run --dart-define=API_BASE=http://localhost:8787/day23/api/v1
```

- **iOS simulator:** `localhost` reaches the Mac.
- **Android emulator:** use `10.0.2.2` instead of `localhost`.
- **A real phone on the same Wi-Fi:** run `pnpm dev --ip 0.0.0.0` and use the Mac's LAN address.

The app starts its own list on first launch. To make it follow the one from the web, copy the list code from the family page and paste it into the app's setup panel (the cog). Without `API_BASE` the app talks to production.

## The API

```sh
B=http://localhost:8787/day23/api/v1
ID=$(curl -s -X POST $B/lists | jq -r .id)                                 # a new made-up day
curl -s $B/lists/$ID/today                                                 # items, done state, what's next
curl -s -X POST $B/lists/$ID/tap -d '{"card":"food","by":"button"}'        # tick the next food item
curl -s -X PUT $B/lists/$ID -d '{"items":[{"title":"Lunch","time":"13:00","kind":"meal"}]}'
curl -s $B/lists/$ID/export                                                # the list and its history
```

## Commands

```sh
# apps/mobile
flutter run                       # run on a connected device or simulator
flutter test                      # unit and widget tests
flutter analyze                   # lint
dart format .                     # format (CI fails on unformatted code)

# workers/api
pnpm test                         # vitest in the Workers runtime
pnpm typecheck
pnpm dev                          # local Worker on :8787
pnpm types                        # regenerate worker-configuration.d.ts after changing wrangler.jsonc
pnpm wrangler <args>              # wrangler as the 40for40 profile
```

## CI

- `app.yml` runs on PRs and pushes to `main` that touch `apps/mobile/`: format check, analyze and tests. Its Android debug build and iOS build without codesigning only run when the workflow is started by hand.
- `app-build.yml` runs on pushes to `main` that touch `apps/mobile/`, and by hand: tests, then a release APK and AAB kept as workflow artifacts for 30 days. On `main`, the APK is signed with the release keystore and published as a GitHub Release tagged `v<version>-<run>`. Without the `ANDROID_KEYSTORE_*` secrets it signs with debug keys and skips the release.
- `api.yml` runs on PRs and pushes to `main` that touch `workers/api/` or the pnpm workspace files: typecheck and tests, then on `main` only, a deploy of `workers/api` once they pass.

## Deploy

Merging to `main` deploys the Worker through the shared `build40for40/actions` deploy step, after its tests pass. It needs the `CLOUDFLARE_API_TOKEN` org secret and no others. Without the token the workflow still tests and skips the deploy. PRs never deploy.

## Getting it on phones

- **Android:** download the APK from the latest GitHub Release on a phone and install it (allow installs from unknown sources).
- **Release keystore:** made once and kept outside the repo, as four repo secrets: `ANDROID_KEYSTORE_BASE64` (`base64 -i release.jks`), `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`. Locally, `flutter build apk --release` signs with debug keys unless `ANDROID_KEYSTORE_PATH` and the other three are set.
- **iOS:** the unsigned build only proves it compiles; it can't be installed. Signing and store upload aren't wired yet.

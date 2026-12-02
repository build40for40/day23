# Day 23 name and brand (draft)

A proposal for the team to pick from on stream. **Tick** is the working name in `index.html` and nothing else in the repo is renamed.

## Names

Short, warm and easy to say after a stroke: one or two common words you can sound out, nothing clinical, nothing childish.

| Name | Why | Check |
| --- | --- | --- |
| **Tick** (pick) | The clock ticks, you tick it off. One sound, and it's the thing you actually do on the dock. | No care app called Tick found. TickTick, a general to-do app, is close in sound. |
| **Mantel** (runner-up) | Where the clock already lives. Feels like home, not like tech. | No care or routine app found. A less everyday word to say. |
| Next Up | Says exactly what the screen shows. | No care app found. Two words, so a bit longer. |
| Perch | It sits by the clock, and a perch is a calm place to land. | Perx Health, an Australian dementia reminder app, sounds similar. |
| Kettle | Where every British morning starts. | No app by that name in this space. Might read as a tea app. |
| Dial | A clock face. One syllable. | No care app found. Also means phoning someone. |
| Steady | How the day should feel. | No care app found. Steady is a US gig income app. |

Ruled out: Hearth (Hearth: Family Care does daily check-ins for ageing parents), Homebase (the DIY chain), Day Hub (Relish), Daymate and DayAnchor (existing routine apps), Beacon (too close to Lantern), Kit (our repo). None clash with earlier 40 for 40 apps.

Not checked: UK trademarks, Google Play in depth, domains and social handles. The web search used is US-weighted.

## Mark and wordmark

- **Mark:** a round clock whose hands sit at ten past ten, which also makes a tick. Paper hands on green (`mark.svg`), or a green line version on paper. Reads at 24px, so it works as the favicon and on NFC card stickers.
- **Wordmark:** the name in lower case, Atkinson Hyperlegible Bold, letter-spacing minus 4%.
- Leave space around the mark of at least half its width.

## Palette

Taken from the dock design. Contrast is WCAG 2.1, worked out from the hex values.

| Token | Hex | Use |
| --- | --- | --- |
| Paper | `#F5EFE4` | Background |
| Card | `#FFFDF8` | Surfaces |
| Chip | `#F1E9DA` | Time pills |
| Line | `#E2D8C8` | Card edges only |
| Ink | `#1F1A14` | Text |
| Muted | `#5E554A` | Secondary text |
| Green | `#2E6B4C` | Done button, links |
| Deep green | `#1F4C35` | Icons, dark panels |
| Mint | `#E3EEE6` | Icon halo |
| Amber | `#8A4B0F` | Sun icon, one-offs |

| Pair | Ratio | Grade |
| --- | --- | --- |
| Ink on paper | 15.09 | AAA |
| Ink on card | 16.99 | AAA |
| Muted on paper | 6.38 | AA |
| Muted on chip | 6.06 | AA |
| White on green (Done) | 6.32 | AA |
| Green link on paper | 5.52 | AA |
| Deep green on mint | 8.23 | AAA |
| Paper on deep green | 8.56 | AAA |
| Amber on paper | 5.93 | AA |
| "Today only" chip (`#7A3F08` on `#F8E7CF`) | 6.81 | AA |

Line on paper is 1.23, so it's never used for text or as a control's only outline. Nothing on the dock is ever red.

## Type

Atkinson Hyperlegible 400 and 700. Dock hero 80, dock note 34, dock text never below 19. Web headline 44 (32 on phones), web body 20, never below 18.

## Voice

Informal and kind, like a friend leaving a note on the fridge. No dashes mid-sentence.

- **One idea a line.** Short sentences in common words.
- **Kind, never bossy.** No nagging, no "missed", no red.
- **Real things.** The blue box, the bus number, the radiator.
- **Grown up.** Warm but never babyish. No gold stars, no emoji.

| Say | Not |
| --- | --- |
| Get dressed | Task 5 of 11: Dressing |
| In 40 minutes | Due 10:50 (T minus 40) |
| Not done yet | Missed! Overdue |
| Brilliant work. Have a rest. | Amazing!!! You crushed it |
| Write the day | Configure the care schedule |
| Someone getting back on their feet | Stroke patient, service user |

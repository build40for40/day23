// Shared by the Worker and the page: the list's types and the rules for what's next and what a tap ticks.

export const CARDS = ['medicine', 'water', 'food', 'walk', 'wash', 'dress', 'out', 'other'] as const
export type Card = (typeof CARDS)[number]

export const CARD_INFO: Record<Card, { emoji: string; label: string }> = {
  medicine: { emoji: '💊', label: 'Medicine' },
  water: { emoji: '💧', label: 'Water' },
  food: { emoji: '🍽️', label: 'Food' },
  walk: { emoji: '🚶', label: 'Walk' },
  wash: { emoji: '🚿', label: 'Wash' },
  dress: { emoji: '👕', label: 'Get dressed' },
  out: { emoji: '🚪', label: 'Going out' },
  other: { emoji: '⭐', label: 'Other' },
}

export const DONE_BY = ['tap', 'mum', 'button'] as const
export type DoneBy = (typeof DONE_BY)[number]

export interface Item {
  id: string
  title: string
  card: Card
  /** "HH:MM" in UK time, or null for any time today. */
  time: string | null
  note: string | null
  done: boolean
  doneAt: string | null
  doneBy: DoneBy | null
}

export interface Today {
  date: string
  now: Item | null
  items: Item[]
}

export interface TapResult {
  ticked: Item | null
  next: Item | null
}

export const isCard = (value: unknown): value is Card => typeof value === 'string' && (CARDS as readonly string[]).includes(value)
export const isDoneBy = (value: unknown): value is DoneBy => typeof value === 'string' && (DONE_BY as readonly string[]).includes(value)
export const isTime = (value: unknown): value is string => typeof value === 'string' && /^([01]\d|2[0-3]):[0-5]\d$/.test(value)

/** Timed items in time order, then untimed ones in the order they were added. */
export function sortItems(items: Item[]): Item[] {
  return items
    .map((item, index) => ({ item, index }))
    .sort((a, b) => {
      if (a.item.time && b.item.time) return a.item.time.localeCompare(b.item.time) || a.index - b.index
      if (a.item.time) return -1
      if (b.item.time) return 1
      return a.index - b.index
    })
    .map(({ item }) => item)
}

/** The one thing to show now: the first undone item in the day's order. */
export function nextItem(items: Item[]): Item | null {
  return sortItems(items).find((item) => !item.done) ?? null
}

/** What a tap of this card ticks: the first undone item with that card. */
export function tapTarget(items: Item[], card: Card): Item | null {
  return sortItems(items).find((item) => !item.done && item.card === card) ?? null
}

const KEYWORDS: [Card, RegExp][] = [
  ['medicine', /\b(pill|pills|tablet|tablets|medicine|meds|medication|inhaler|dose)\b/i],
  ['water', /\b(water|drink|tea|coffee|glass|cuppa)\b/i],
  ['food', /\b(breakfast|lunch|dinner|tea time|supper|eat|snack|meal|cook|toast|sandwich)\b/i],
  ['walk', /\b(walk|stroll|exercise|physio|stretch)\b/i],
  ['wash', /\b(shower|bath|wash|teeth|brush)\b/i],
  ['dress', /\b(dress|clothes|get dressed|blazer|shoes|outfit)\b/i],
  ['out', /\b(doctor|gp|appointment|hospital|shop|shops|bus|leave|out)\b/i],
]

/** A first guess at the card from what the family typed. They can always change it. */
export function guessCard(title: string): Card {
  return KEYWORDS.find(([, pattern]) => pattern.test(title))?.[0] ?? 'other'
}

/** Today's date in London as "YYYY-MM-DD". */
export function ukDate(at: Date = new Date()): string {
  return new Intl.DateTimeFormat('en-CA', { timeZone: 'Europe/London', year: 'numeric', month: '2-digit', day: '2-digit' }).format(at)
}

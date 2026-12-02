import { HttpError, isPlainObject } from "./http";

/** What an item looks like and which tap ticks it. Each card has one icon. */
export const CARDS = ["medicine", "water", "food", "walk", "wash", "dress", "out", "other"] as const;
export type Card = (typeof CARDS)[number];

export const ICONS: Record<Card, string> = {
  medicine: "💊",
  water: "💧",
  food: "🍽️",
  walk: "🚶",
  wash: "🚿",
  dress: "👕",
  out: "🚪",
  other: "⭐",
};

export const KINDS = ["medicine", "meal", "appointment", "task"] as const;
export type Kind = (typeof KINDS)[number];

/**
 * Who ticked: a short lowercase word the caller picks. "tap" and "button" are the person
 * themselves; anyone else (family, a carer, another app) can't tick medicine.
 */
export type DoneBy = string;
const BY_THE_PERSON: readonly DoneBy[] = ["tap", "button"];

export const MAX_ITEMS = 40;
export const MAX_TITLE = 60;
export const MAX_NOTE = 160;

export interface StoredItem {
  id: string;
  title: string;
  card: Card;
  kind: Kind;
  /** "HH:MM" on a UK clock. */
  time: string;
  note: string | null;
}

export interface Tick {
  at: string;
  by: DoneBy;
  /** The item as it was when ticked, so the history outlives edits to the list. */
  title: string;
  card: Card;
  kind: Kind;
}

export type Ticks = Record<string, Tick>;

export interface Item extends StoredItem {
  icon: string;
  done: boolean;
  doneAt: string | null;
  doneBy: DoneBy | null;
}

export interface Today {
  date: string;
  now: Item | null;
  items: Item[];
}

export interface TapResult {
  ticked: Item | null;
  next: Item | null;
}

const isOneOf = <T extends string>(all: readonly T[], value: unknown): value is T => typeof value === "string" && (all as readonly string[]).includes(value);
export const isCard = (value: unknown): value is Card => isOneOf(CARDS, value);
export const isKind = (value: unknown): value is Kind => isOneOf(KINDS, value);
export const isDoneBy = (value: unknown): value is DoneBy => typeof value === "string" && /^[a-z]{1,20}$/.test(value);
export const isItemId = (value: unknown): value is string => typeof value === "string" && /^[A-Za-z0-9_-]{1,64}$/.test(value);
export const isTime = (value: unknown): value is string => typeof value === "string" && /^([01]\d|2[0-3]):[0-5]\d$/.test(value);

export const mayTick = (card: Card, by: DoneBy) => card !== "medicine" || BY_THE_PERSON.includes(by);

const CARD_FOR_KIND: Record<Kind, Card> = { medicine: "medicine", meal: "food", appointment: "out", task: "other" };
const KIND_FOR_CARD: Partial<Record<Card, Kind>> = { medicine: "medicine", food: "meal", out: "appointment" };

/** Today's items in time order with their done state, and the first one still to do. */
export function today(date: string, stored: StoredItem[], ticks: Ticks): Today {
  const items = stored
    .map((item, index) => ({ item, index }))
    .sort((a, b) => a.item.time.localeCompare(b.item.time) || a.index - b.index)
    .map(({ item }): Item => {
      const tick = ticks[item.id];
      return { ...item, icon: ICONS[item.card], done: Boolean(tick), doneAt: tick?.at ?? null, doneBy: tick?.by ?? null };
    });
  return { date, now: items.find((item) => !item.done) ?? null, items };
}

/** What the family sent, checked. Items that keep their id keep today's tick. */
export function parseItems(body: unknown, newId: () => string): StoredItem[] {
  if (!isPlainObject(body) || !Array.isArray(body.items)) throw new HttpError(400, "bad_items", { message: "Send {items: [...]}." });
  if (body.items.length > MAX_ITEMS) throw new HttpError(400, "too_many_items", { message: `A day holds up to ${MAX_ITEMS} things.` });
  const seen = new Set<string>();
  return body.items.map((raw: unknown, index) => {
    const bad = (code: string, message: string) => new HttpError(400, code, { message: `Item ${index + 1}: ${message}` });
    if (!isPlainObject(raw)) throw bad("bad_item", "must be an object.");
    const title = typeof raw.title === "string" ? raw.title.trim() : "";
    if (!title || title.length > MAX_TITLE) throw bad("bad_title", `needs a title of up to ${MAX_TITLE} characters.`);
    if (!isTime(raw.time)) throw bad("bad_time", 'needs a time like "08:30".');
    if (raw.card !== undefined && !isCard(raw.card)) throw bad("bad_card", `card is one of ${CARDS.join(", ")}.`);
    if (raw.kind !== undefined && !isKind(raw.kind)) throw bad("bad_kind", `kind is one of ${KINDS.join(", ")}.`);
    const note = typeof raw.note === "string" && raw.note.trim() ? raw.note.trim() : null;
    if (note && note.length > MAX_NOTE) throw bad("bad_note", `the note is up to ${MAX_NOTE} characters.`);

    const medicine = raw.card === "medicine" || raw.kind === "medicine";
    const card: Card = medicine ? "medicine" : (raw.card ?? CARD_FOR_KIND[raw.kind ?? "task"]);
    const kind: Kind = medicine ? "medicine" : (raw.kind ?? KIND_FOR_CARD[card] ?? "task");
    const given = isItemId(raw.id) && !seen.has(raw.id) ? raw.id : null;
    const id = given ?? newId();
    seen.add(id);
    return { id, title, card, kind, time: raw.time, note };
  });
}

/** A made-up day for a new list, anchored on medicine and three meals. */
export function seedItems(newId: () => string): StoredItem[] {
  const item = (time: string, title: string, kind: Kind, card: Card, note: string | null = null): StoredItem => ({ id: newId(), title, card, kind, time, note });
  return [
    item("08:00", "Morning tablets", "medicine", "medicine", "The blue box by the kettle"),
    item("08:30", "Breakfast", "meal", "food"),
    item("10:00", "Glass of water", "task", "water"),
    item("11:00", "Physio with Sam", "appointment", "out", "At the health centre. Bus 12 from the end of the road"),
    item("13:00", "Lunch", "meal", "food"),
    item("15:00", "Short walk to the park", "task", "walk"),
    item("18:00", "Dinner", "meal", "food"),
    item("20:00", "Evening tablets", "medicine", "medicine", "The blue box by the kettle"),
  ];
}

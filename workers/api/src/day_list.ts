import { DurableObject } from "cloudflare:workers";
import { mayTick, today, type Card, type DoneBy, type StoredItem, type TapResult, type Ticks, type Today } from "./list";
import { ukDate } from "./time";

const ITEMS = "items";
const TICKS = "ticks:";

export interface Export {
  timezone: "Europe/London";
  exportedAt: string;
  items: StoredItem[];
  /** Every UK day something was ticked, oldest first. */
  history: { date: string; ticks: ({ itemId: string } & Ticks[string])[] }[];
}

/** One family's list: the items that make up a day, and what was ticked on each UK date. */
export class DayList extends DurableObject<Env> {
  private items() {
    return this.ctx.storage.get<StoredItem[]>(ITEMS);
  }

  private async ticks(date: string): Promise<Ticks> {
    return (await this.ctx.storage.get<Ticks>(TICKS + date)) ?? {};
  }

  /** Starts the list with [items]. False when it already exists. */
  async create(items: StoredItem[]): Promise<boolean> {
    if (await this.items()) return false;
    await this.ctx.storage.put(ITEMS, items);
    return true;
  }

  /** Null when nobody has made this list. */
  async today(now: number): Promise<Today | null> {
    const items = await this.items();
    if (!items) return null;
    const date = ukDate(new Date(now));
    return today(date, items, await this.ticks(date));
  }

  /**
   * Ticks [itemId], or without it the first thing still to do with [card]. Null for no list,
   * "refused" for medicine ticked by someone else, "no_item" or "wrong_card" for an [itemId]
   * that isn't on the list or isn't that card.
   */
  async tap(card: Card, by: DoneBy, now: number, itemId?: string): Promise<TapResult | "refused" | "no_item" | "wrong_card" | null> {
    const items = await this.items();
    if (!items) return null;
    if (!mayTick(card, by)) return "refused";
    const date = ukDate(new Date(now));
    const ticks = await this.ticks(date);
    const listed = today(date, items, ticks).items;
    const target = itemId === undefined ? listed.find((item) => !item.done && item.card === card) : listed.find((item) => item.id === itemId);
    if (itemId !== undefined && !target) return "no_item";
    if (target && target.card !== card) return "wrong_card";
    if (target && !target.done) {
      ticks[target.id] = { at: new Date(now).toISOString(), by, title: target.title, card: target.card, kind: target.kind };
      await this.ctx.storage.put(TICKS + date, ticks);
    }
    const after = today(date, items, ticks);
    return { ticked: after.items.find((item) => item.id === target?.id) ?? null, next: after.now };
  }

  async replace(items: StoredItem[], now: number): Promise<Today | null> {
    if (!(await this.items())) return null;
    await this.ctx.storage.put(ITEMS, items);
    return this.today(now);
  }

  async export(now: number): Promise<Export | null> {
    const items = await this.items();
    if (!items) return null;
    const days = await this.ctx.storage.list<Ticks>({ prefix: TICKS });
    return {
      timezone: "Europe/London",
      exportedAt: new Date(now).toISOString(),
      items,
      history: [...days].map(([key, ticks]) => ({
        date: key.slice(TICKS.length),
        ticks: Object.entries(ticks)
          .map(([itemId, tick]) => ({ itemId, ...tick }))
          .sort((a, b) => a.at.localeCompare(b.at)),
      })),
    };
  }
}

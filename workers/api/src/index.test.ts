import { SELF } from "cloudflare:test";
import { env, exports } from "cloudflare:workers";
import { describe, expect, it } from "vitest";
import { NEW_LISTS_PER_IP, PER_IP_PER_MINUTE } from "./limits";
import type { TapResult, Today } from "./list";

let ips = 0;
const freshIp = () => `203.0.113.${++ips % 250}`;

function call(path: string, init: RequestInit & { ip?: string } = {}) {
  const headers = new Headers(init.headers);
  headers.set("CF-Connecting-IP", init.ip ?? freshIp());
  return exports.default.fetch(`https://build40for40.com/day23/api/v1${path}`, { ...init, headers });
}

const send = (method: string, path: string, body: unknown, ip?: string) => call(path, { method, body: JSON.stringify(body), headers: { "Content-Type": "application/json" }, ip });

async function newList(): Promise<{ id: string } & Today> {
  const response = await call("/lists", { method: "POST" });
  expect(response.status).toBe(201);
  return response.json();
}

const tap = async (id: string, card: string, by?: string, itemId?: string) => send("POST", `/lists/${id}/tap`, { card, by, id: itemId });

describe("web pages", () => {
  it("serves the one-thing view and the family view under /tick, and leaves the API alone", async () => {
    const person = await SELF.fetch("https://build40for40.com/tick/today?list=abc");
    expect(person.status).toBe(200);
    expect(await person.text()).toContain('id="done"');
    const family = await SELF.fetch("https://build40for40.com/tick/family");
    expect(family.status).toBe(200);
    expect(await family.text()).toContain('id="item-form"');
    expect((await call("/health")).status).toBe(200);
  });

  it("serves the landing page with its waitlist and hero photo", async () => {
    const landing = await SELF.fetch("https://build40for40.com/tick/");
    expect(landing.status).toBe(200);
    const html = await landing.text();
    expect(html).toContain('action="/api/forms/access"');
    expect(html).toContain('name="app" value="tick"');
    const photo = await SELF.fetch("https://build40for40.com/tick/img/hero-800.jpg");
    expect(photo.status).toBe(200);
    expect(photo.headers.get("Content-Type")).toBe("image/jpeg");
  });

  it("sends the old /day23 pages to their new homes, keeping the list", async () => {
    const moved = async (path: string) => (await SELF.fetch(`https://build40for40.com${path}`, { redirect: "manual" })).headers.get("Location");
    expect(await moved("/day23/?list=abc")).toBe("https://build40for40.com/tick/today?list=abc");
    expect(await moved("/day23/family?list=abc")).toBe("https://build40for40.com/tick/family?list=abc");
    expect(await moved("/day23")).toBe("https://build40for40.com/tick/family");
  });

  it("answers a sticker's link with a page that ticks nothing", async () => {
    for (const path of ["/day23/t/medicine", "/day23/t/water/"]) {
      const page = await SELF.fetch(`https://build40for40.com${path}`);
      expect(page.status).toBe(200);
      expect(await page.text()).toContain("This sticker works with the app");
    }
  });
});

describe("a list", () => {
  it("starts as a made-up day in time order, with nothing done and the first thing next", async () => {
    const list = await newList();
    expect(list.id).toMatch(/^[A-Za-z0-9_-]{22}$/);
    expect(list.items.map((item) => item.time)).toEqual([...list.items.map((item) => item.time)].sort());
    expect(list.items.filter((item) => item.kind === "meal")).toHaveLength(3);
    expect(list.items.every((item) => !item.done && item.icon)).toBe(true);
    expect(list.now).toMatchObject({ title: "Morning tablets", card: "medicine", kind: "medicine", time: "08:00", done: false, doneAt: null, doneBy: null });

    const again: Today = await (await call(`/lists/${list.id}/today`)).json();
    expect(again).toEqual({ date: list.date, now: list.now, items: list.items });
  });

  it("is a 404 until someone makes it, whatever is asked", async () => {
    const id = "nobody-made-this-list";
    expect((await call(`/lists/${id}/today`)).status).toBe(404);
    expect((await tap(id, "water")).status).toBe(404);
    expect((await send("PUT", `/lists/${id}`, { items: [] })).status).toBe(404);
    expect((await call(`/lists/${id}/export`)).status).toBe(404);
    expect((await call("/lists/short/today")).status).toBe(404);
  });

  it("ticks the first thing still to do with that card, and says what's next", async () => {
    const { id } = await newList();
    const first: TapResult = await (await tap(id, "food", "carer")).json();
    expect(first.ticked).toMatchObject({ title: "Breakfast", done: true, doneBy: "carer" });
    expect(first.ticked?.doneAt).toMatch(/^\d{4}-\d{2}-\d{2}T/);
    expect(first.next).toMatchObject({ title: "Morning tablets" });

    const second: TapResult = await (await tap(id, "food")).json();
    expect(second.ticked).toMatchObject({ title: "Lunch", doneBy: "tap" });

    const today: Today = await (await call(`/lists/${id}/today`)).json();
    expect(today.items.filter((item) => item.done).map((item) => item.title)).toEqual(["Breakfast", "Lunch"]);
  });

  it("answers with nothing ticked when that card has nothing waiting", async () => {
    const { id } = await newList();
    const result: TapResult = await (await tap(id, "wash")).json();
    expect(result.ticked).toBeNull();
    expect(result.next).toMatchObject({ title: "Morning tablets" });
  });

  it("only lets the person tick medicine", async () => {
    const { id } = await newList();
    for (const by of ["carer", "family"]) {
      const refused = await tap(id, "medicine", by);
      expect(refused.status).toBe(409);
      expect(await refused.json()).toMatchObject({ error: "medicine_needs_tap" });
    }
    const ticked: TapResult = await (await tap(id, "medicine", "button")).json();
    expect(ticked.ticked).toMatchObject({ title: "Morning tablets", doneBy: "button" });
    expect(ticked.next).toMatchObject({ title: "Breakfast" });
  });

  it("ticks the one item it's given, even when an earlier one with that card is waiting", async () => {
    const list = await newList();
    const lunch = list.items.find((item) => item.title === "Lunch")!;
    const result: TapResult = await (await tap(list.id, "food", "tap", lunch.id)).json();
    expect(result.ticked).toMatchObject({ title: "Lunch", done: true, doneBy: "tap" });

    const again: TapResult = await (await tap(list.id, "food", "button", lunch.id)).json();
    expect(again.ticked).toMatchObject({ title: "Lunch", doneBy: "tap" });

    const today: Today = await (await call(`/lists/${list.id}/today`)).json();
    expect(today.items.filter((item) => item.done).map((item) => item.title)).toEqual(["Lunch"]);
  });

  it("refuses an item that isn't there or isn't that card, and still guards medicine", async () => {
    const list = await newList();
    const tablets = list.items.find((item) => item.card === "medicine")!;
    const missing = await tap(list.id, "food", "tap", "not-on-this-list");
    expect(missing.status).toBe(404);
    expect(await missing.json()).toMatchObject({ error: "no_item" });
    const wrong = await tap(list.id, "food", "tap", tablets.id);
    expect(wrong.status).toBe(409);
    expect(await wrong.json()).toMatchObject({ error: "wrong_card" });
    expect((await tap(list.id, "medicine", "family", tablets.id)).status).toBe(409);
    expect(await (await tap(list.id, "food", "tap", "no spaces")).json()).toEqual({ error: "bad_id" });
  });

  it("refuses a card or a ticker it doesn't know", async () => {
    const { id } = await newList();
    expect(await (await tap(id, "juggling")).json()).toEqual({ error: "bad_card" });
    expect(await (await tap(id, "medicine", "a stranger")).json()).toEqual({ error: "bad_by" });
  });

  it("has nothing next once everything is ticked", async () => {
    const { id } = await newList();
    await send("PUT", `/lists/${id}`, { items: [{ title: "Glass of water", time: "10:00", card: "water" }] });
    const result: TapResult = await (await tap(id, "water", "button")).json();
    expect(result.next).toBeNull();
    expect(((await (await call(`/lists/${id}/today`)).json()) as Today).now).toBeNull();
  });
});

describe("the family ticking and undoing one item", () => {
  const setDone = (id: string, itemId: string, body: unknown) => send("PATCH", `/lists/${id}/items/${itemId}`, body);

  it("ticks a named item as family, and undoes any tick", async () => {
    const list = await newList();
    const lunch = list.items.find((item) => item.title === "Lunch")!;
    const ticked: Today = await (await setDone(list.id, lunch.id, { done: true })).json();
    expect(ticked.items.find((item) => item.id === lunch.id)).toMatchObject({ done: true, doneBy: "family" });
    expect(ticked.now?.title).toBe("Morning tablets");

    await tap(list.id, "medicine", "button");
    const tablets = list.items[0];
    const undone: Today = await (await setDone(list.id, tablets.id, { done: false })).json();
    expect(undone.now).toMatchObject({ id: tablets.id, done: false, doneAt: null });
  });

  it("won't tick medicine for them, or an item the list doesn't have", async () => {
    const list = await newList();
    const refused = await setDone(list.id, list.items[0].id, { done: true });
    expect(refused.status).toBe(409);
    expect(await refused.json()).toMatchObject({ error: "medicine_needs_tap" });
    expect((await setDone(list.id, "not-an-item", { done: true })).status).toBe(404);
    expect(await (await setDone(list.id, list.items[1].id, { done: "yes" })).json()).toEqual({ error: "bad_done" });
  });
});

describe("the family replacing the list", () => {
  it("keeps today's ticks on the items that stay, and fills in card, kind and icon", async () => {
    const list = await newList();
    await tap(list.id, "food");
    const breakfast = list.items.find((item) => item.title === "Breakfast")!;
    const response = await send("PUT", `/lists/${list.id}`, {
      items: [
        { title: "Dentist with Dr Okafor", time: "14:30", kind: "appointment", note: "  Take the letter  " },
        { id: breakfast.id, title: "Porridge", time: "08:45", kind: "meal" },
        { title: "Inhaler", time: "07:30", kind: "medicine", card: "other" },
        { title: "Shower", time: "09:15", card: "wash" },
      ],
    });
    expect(response.status).toBe(200);
    const today: Today = await response.json();
    expect(today.items.map(({ title, time, card, kind, icon, done, note }) => ({ title, time, card, kind, icon, done, note }))).toEqual([
      { title: "Inhaler", time: "07:30", card: "medicine", kind: "medicine", icon: "💊", done: false, note: null },
      { title: "Porridge", time: "08:45", card: "food", kind: "meal", icon: "🍽️", done: true, note: null },
      { title: "Shower", time: "09:15", card: "wash", kind: "task", icon: "🚿", done: false, note: null },
      { title: "Dentist with Dr Okafor", time: "14:30", card: "out", kind: "appointment", icon: "🚪", done: false, note: "Take the letter" },
    ]);
    expect(today.now?.title).toBe("Inhaler");
  });

  it("refuses items it can't use and leaves the list as it was", async () => {
    const list = await newList();
    const bad = [
      [{ items: "tea" }, "bad_items"],
      [{ items: [{ title: " ", time: "08:00" }] }, "bad_title"],
      [{ items: [{ title: "Tea", time: "8am" }] }, "bad_time"],
      [{ items: [{ title: "Tea", time: "08:00", card: "biscuit" }] }, "bad_card"],
      [{ items: [{ title: "Tea", time: "08:00", kind: "chore" }] }, "bad_kind"],
      [{ items: Array.from({ length: 41 }, () => ({ title: "Tea", time: "08:00" })) }, "too_many_items"],
    ] as const;
    for (const [body, code] of bad) {
      const response = await send("PUT", `/lists/${list.id}`, body);
      expect(response.status).toBe(400);
      expect(await response.json()).toMatchObject({ error: code });
    }
    expect(((await (await call(`/lists/${list.id}/today`)).json()) as Today).items).toEqual(list.items);
  });
});

describe("a new UK day", () => {
  it("starts with nothing ticked, and the export keeps every day's history", async () => {
    const { id } = await newList();
    const list = env.LISTS.getByName(id);
    const monday = Date.parse("2026-11-30T23:30:00Z");
    const tuesday = Date.parse("2026-12-01T00:05:00Z");

    await list.tap("food", "button", monday);
    expect((await list.today(monday))?.items.filter((item) => item.done)).toHaveLength(1);
    expect(await list.today(tuesday)).toMatchObject({ date: "2026-12-01", now: { title: "Morning tablets" } });
    expect((await list.today(tuesday))?.items.some((item) => item.done)).toBe(false);
    await list.tap("medicine", "tap", tuesday);

    const response = await call(`/lists/${id}/export`);
    expect(response.headers.get("Content-Disposition")).toContain("attachment");
    const data = (await response.json()) as { id: string; timezone: string; items: unknown[]; history: { date: string; ticks: Record<string, unknown>[] }[] };
    expect(data).toMatchObject({ id, timezone: "Europe/London" });
    expect(data.items).toHaveLength(8);
    expect(data.history).toEqual([
      { date: "2026-11-30", ticks: [expect.objectContaining({ title: "Breakfast", by: "button", at: "2026-11-30T23:30:00.000Z" })] },
      { date: "2026-12-01", ticks: [expect.objectContaining({ title: "Morning tablets", by: "tap", kind: "medicine" })] },
    ]);
  });
});

describe("limits", () => {
  it("slows one address down after a minute's worth of requests", async () => {
    const ip = "198.51.100.7";
    const { id } = await newList();
    const answers = [];
    for (let i = 0; i < PER_IP_PER_MINUTE + 1; i++) answers.push((await call(`/lists/${id}/today`, { ip })).status);
    expect(answers.filter((status) => status === 200).length).toBeLessThanOrEqual(PER_IP_PER_MINUTE);
    expect(answers.at(-1)).toBe(429);
  });

  it("caps the new lists one address can start in a day", async () => {
    const ip = "198.51.100.8";
    for (let i = 0; i < NEW_LISTS_PER_IP; i++) expect((await call("/lists", { method: "POST", ip })).status).toBe(201);
    const capped = await call("/lists", { method: "POST", ip });
    expect(capped.status).toBe(429);
    expect(await capped.json()).toMatchObject({ error: "daily_cap" });
  });
});

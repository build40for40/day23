// The family view: start or open a list, see what's been ticked today, tick, undo, change, remove and add.
const API = "/day23/api/v1";
const PAGE = "/day23/family";
const list = new URLSearchParams(location.search).get("list");
const $ = (id) => document.getElementById(id);
const REFRESH_MS = 10_000;
const LIST_ID = /^[A-Za-z0-9_-]{16,64}$/;

const ICONS = {
  medicine: '<path d="M10.5 20.5a5 5 0 0 1-7-7l6-6a5 5 0 0 1 7 7z"/><path d="M8.5 8.5l7 7"/>',
  water: '<path d="M12 3c3.6 4.3 6 7.5 6 10.6a6 6 0 0 1-12 0C6 10.5 8.4 7.3 12 3z"/>',
  food: '<path d="M6 3v6a2 2 0 0 0 4 0V3"/><path d="M8 11v10"/><path d="M18 21V3c-2.2 1.2-3.5 4-3.5 7.5H18"/>',
  walk: '<circle cx="13.5" cy="4.5" r="1.8"/><path d="M9.5 21l2.5-6 3 2.5V21"/><path d="M12 15l1.5-6-3.5 1.5L8.5 14"/><path d="M13.5 9l2 3 2.5 1"/>',
  wash: '<path d="M5 21V7a3 3 0 0 1 5.5-1.6"/><path d="M8 9h8l-1-3h-6z"/><path d="M10 13v1M13 13v2M16 13v1M11.5 17.5v1M14.5 17.5v1"/>',
  dress: '<path d="M9 3.5L4 6l1.5 4.5L7.5 9.5V20.5h9V9.5l2 1L20 6l-5-2.5a3 3 0 0 1-6 0z"/>',
  out: '<path d="M4 21h16"/><path d="M7 21V4h10v17"/><path d="M14 12.5h.01"/>',
  other: '<path d="M5 8h14l-1.2 13H6.2z"/><path d="M9 8V6.5a3 3 0 0 1 6 0V8"/>',
  check: '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
  undo: '<path d="M9 14L4 9l5-5"/><path d="M4 9h10a6 6 0 0 1 0 12h-3"/>',
  bin: '<path d="M4 7h16"/><path d="M9 7V4h6v3"/><path d="M6 7l1 14h10l1-14"/>',
};
const CARDS = [
  ["medicine", "Medicine"],
  ["water", "Water"],
  ["food", "Food"],
  ["walk", "Walk"],
  ["wash", "Wash"],
  ["dress", "Dress"],
  ["out", "Go out"],
  ["other", "Other"],
];

function icon(name, width = 1.8) {
  const svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
  for (const [key, value] of Object.entries({ viewBox: "0 0 24 24", fill: "none", stroke: "currentColor", "stroke-width": width, "stroke-linecap": "round", "stroke-linejoin": "round", "aria-hidden": "true" })) svg.setAttribute(key, value);
  svg.innerHTML = ICONS[name] ?? ICONS.other;
  return svg;
}

const words = (any) => new RegExp(`\\b(${any})\\b`, "i");
const GUESSES = [
  ["medicine", words("pill|pills|tablet|tablets|medicine|meds|medication|inhaler|dose")],
  ["water", words("water|drink|tea|coffee|glass|cuppa")],
  ["food", words("breakfast|lunch|dinner|supper|eat|snack|meal|cook|toast|sandwich")],
  ["walk", words("walk|stroll|exercise|physio|stretch")],
  ["wash", words("shower|bath|wash|teeth|brush")],
  ["dress", words("dress|dressed|clothes|blazer|shoes|outfit")],
  ["out", words("doctor|gp|dentist|appointment|hospital|shop|shops|bus|leave|out")],
];
const guessCard = (title) => GUESSES.find(([, pattern]) => pattern.test(title))?.[0] ?? "other";

const WHO = { tap: "by them, with a card", button: "by them", family: "by family" };
const ukClock = new Intl.DateTimeFormat("en-GB", { timeZone: "Europe/London", hour: "2-digit", minute: "2-digit", hourCycle: "h23" });
const localClock = new Intl.DateTimeFormat("en-GB", { hour: "2-digit", minute: "2-digit", hourCycle: "h23" });
const shortDay = new Intl.DateTimeFormat("en-GB", { timeZone: "UTC", weekday: "short", day: "numeric", month: "short" });

const url = (path = "") => `${API}/lists/${encodeURIComponent(list)}${path}`;

/** A list id from whatever was pasted: the code itself, or any link carrying ?list=. */
function listFrom(text) {
  const pasted = text.trim();
  return pasted.match(/[?&]list=([A-Za-z0-9_-]+)/)?.[1] ?? pasted;
}

// Starting or opening a list

function showStart() {
  $("start").hidden = false;
  const say = (text) => ($("start-message").textContent = text);

  $("new-list").addEventListener("click", async () => {
    $("new-list").disabled = true;
    try {
      const response = await fetch(`${API}/lists`, { method: "POST" });
      if (response.status === 429) throw new Error("busy");
      if (!response.ok) throw new Error(String(response.status));
      const { id } = await response.json();
      location.href = `${PAGE}?list=${encodeURIComponent(id)}`;
    } catch (e) {
      $("new-list").disabled = false;
      say(e.message === "busy" ? "That's a lot of new lists today. Try again tomorrow." : "That didn't work. Try again in a moment.");
    }
  });

  $("open-form").addEventListener("submit", async (event) => {
    event.preventDefault();
    const id = listFrom($("open-code").value);
    if (!id) return say("Paste the link or type the code first.");
    if (!LIST_ID.test(id)) return say("That doesn't look like a list code. It's 22 letters and numbers, from Tick's setup on their phone.");
    try {
      const response = await fetch(`${API}/lists/${encodeURIComponent(id)}/today`, { cache: "no-store" });
      if (response.status === 404) return say("Can't find that list. Check the code and try again.");
      if (!response.ok) throw new Error(String(response.status));
      location.href = `${PAGE}?list=${encodeURIComponent(id)}`;
    } catch {
      say("Can't reach the list just now. Try again in a moment.");
    }
  });
}

// The day

let today = null;
let busy = false;
let editing = null;
let card = "other";
let cardPicked = false;

const say = (text) => ($("message").textContent = text);

function failure(code) {
  if (code === "medicine_needs_tap") return "Only they can tick their medicine.";
  if (code === "network") return "Can't reach the list just now. Try again in a moment.";
  return "That didn't work. Try again in a moment.";
}

function tickedAt(iso) {
  const at = new Date(iso);
  const uk = ukClock.format(at);
  const here = localClock.format(at);
  return here === uk ? uk : `${uk} (${here} your time)`;
}

function square(name, label, onClick, tick = false) {
  const node = document.createElement("button");
  node.type = "button";
  node.className = tick ? "sq tick" : "sq";
  node.setAttribute("aria-label", label);
  node.title = label;
  node.append(icon(name, name === "check" || name === "undo" ? 2.2 : 1.8));
  node.addEventListener("click", onClick);
  return node;
}

function small(text, className = "") {
  const node = document.createElement("small");
  node.className = className;
  node.textContent = text;
  return node;
}

function row(item) {
  const node = document.createElement("li");
  node.classList.toggle("done", item.done);
  const what = document.createElement("button");
  what.type = "button";
  what.className = "what";
  what.setAttribute("aria-label", `Change ${item.title}`);
  what.addEventListener("click", () => startEditing(item));
  const title = document.createElement("b");
  title.textContent = `${item.time} ${item.title}`;
  what.append(title);
  if (item.done && item.doneAt) what.append(small(`Done ${tickedAt(item.doneAt)}, ${WHO[item.doneBy] ?? `by ${item.doneBy}`}`, "ok"));
  else {
    if (item.note) what.append(small(item.note));
    if (item.card === "medicine") what.append(small("Theirs to tick"));
  }

  const acts = document.createElement("div");
  acts.className = "acts";
  if (item.done) acts.append(square("undo", `Undo ${item.title}`, () => setDone(item, false), true));
  else if (item.card === "medicine") acts.append(Object.assign(document.createElement("span"), { className: "spacer" }));
  else acts.append(square("check", `Tick ${item.title}`, () => setDone(item, true), true));
  acts.append(square("bin", `Remove ${item.title}`, () => remove(item)));

  node.append(icon(item.card), what, acts);
  return node;
}

function render(next) {
  today = next;
  $("heading").textContent = shortDay.format(new Date(`${today.date}T12:00:00Z`)).replace(",", "");
  if (!today.items.length) {
    const empty = document.createElement("li");
    empty.className = "empty";
    empty.textContent = "Nothing on the list yet.";
    $("items").replaceChildren(empty);
  } else $("items").replaceChildren(...today.items.map(row));
}

async function send(path, method, body) {
  let response;
  try {
    response = await fetch(url(path), { method, headers: { "Content-Type": "application/json" }, body: JSON.stringify(body) });
  } catch {
    return "network";
  }
  const answer = await response.json().catch(() => ({}));
  if (!response.ok) return answer.error ?? "failed";
  render(answer);
  return null;
}

async function change(work, ok, tell = say) {
  if (busy) return false;
  busy = true;
  document.body.setAttribute("aria-busy", "true");
  const failed = await work();
  busy = false;
  document.body.removeAttribute("aria-busy");
  tell(failed ? failure(failed) : ok);
  return !failed;
}

const stored = ({ id, title, time, card, kind, note }) => ({ id, title, time, card, kind, note });

const setDone = (item, done) => change(() => send(`/items/${encodeURIComponent(item.id)}`, "PATCH", { done, by: "family" }), done ? `${item.title} ticked.` : `${item.title} is back on the list.`);

function remove(item) {
  if (!confirm(`Take "${item.title}" off every day?`)) return;
  if (editing?.id === item.id) stopEditing();
  change(() => send("", "PUT", { items: today.items.filter((other) => other.id !== item.id).map(stored) }), "Taken off every day.");
}

async function load() {
  if (busy) return;
  try {
    const response = await fetch(url("/today"), { cache: "no-store" });
    if (response.status === 404) {
      $("heading").textContent = "This list isn't here";
      $("sub").textContent = "Check the link, or open a different list.";
      $("items").replaceChildren();
      $("item-form").hidden = true;
      return;
    }
    if (!response.ok) throw new Error(String(response.status));
    const next = await response.json();
    if (!busy) render(next);
  } catch {
    say("Can't reach the list just now. Trying again.");
  }
}

// The add and change form

function renderCards() {
  $("cards").replaceChildren(
    ...CARDS.map(([id, label]) => {
      const option = document.createElement("button");
      option.type = "button";
      option.setAttribute("aria-pressed", String(card === id));
      option.append(icon(id), label);
      option.addEventListener("click", () => {
        card = id;
        cardPicked = true;
        renderCards();
      });
      return option;
    }),
  );
}

function pickCard(id, picked) {
  card = id;
  cardPicked = picked;
  renderCards();
}

function startEditing(item) {
  editing = item;
  $("what").value = item.title;
  $("when").value = item.time;
  $("note").value = item.note ?? "";
  pickCard(item.card, true);
  $("form-title").textContent = `Change ${item.title}`;
  $("form-submit").textContent = "Save the change";
  $("form-cancel").hidden = false;
  $("form-message").textContent = "";
  $("item-form").scrollIntoView({ behavior: matchMedia("(prefers-reduced-motion: reduce)").matches ? "auto" : "smooth", block: "start" });
  $("what").focus({ preventScroll: true });
}

function stopEditing() {
  editing = null;
  $("item-form").reset();
  $("when").value = "12:00";
  pickCard("other", false);
  $("form-title").textContent = "Add something";
  $("form-submit").textContent = "Add to every day";
  $("form-cancel").hidden = true;
}

async function submit(event) {
  event.preventDefault();
  const sayHere = (text) => ($("form-message").textContent = text);
  const title = $("what").value.trim();
  const time = $("when").value;
  const note = $("note").value.trim() || null;
  if (!title) return sayHere("Give it a few words first.");
  if (!/^\d\d:\d\d$/.test(time)) return sayHere("Pick a time for it.");

  let items;
  let ok;
  if (editing) {
    const was = today.items.find((item) => item.id === editing.id);
    if (!was) {
      stopEditing();
      return sayHere("That one's not on the list any more.");
    }
    const kind = card === was.card ? was.kind : undefined;
    items = today.items.map((item) => (item.id === was.id ? { id: was.id, title, time, card, kind, note } : stored(item)));
    ok = "Changed for every day.";
  } else {
    items = [...today.items.map(stored), { title, time, card, note }];
    ok = "Added to every day.";
  }

  $("form-submit").disabled = true;
  const saved = await change(() => send("", "PUT", { items }), ok, sayHere);
  $("form-submit").disabled = false;
  if (saved) stopEditing();
}

function showDay() {
  $("day").hidden = false;
  $("phone").hidden = false;

  stopEditing();
  $("what").addEventListener("input", () => cardPicked || pickCard(guessCard($("what").value), false));
  $("item-form").addEventListener("submit", submit);
  $("form-cancel").addEventListener("click", () => {
    stopEditing();
    $("form-message").textContent = "";
  });

  $("code").textContent = list;
  $("person-link").href = `/day23/?list=${encodeURIComponent(list)}`;
  $("export-link").href = url("/export");
  const copy = async (text, done) => {
    try {
      await navigator.clipboard.writeText(text);
      $("phone-message").textContent = done;
    } catch {
      $("phone-message").textContent = "Couldn't copy. Press and hold the code to copy it instead.";
    }
  };
  $("copy-code").addEventListener("click", () => copy(list, "List code copied."));
  $("copy-link").addEventListener("click", () => copy(`${location.origin}${PAGE}?list=${encodeURIComponent(list)}`, "Link copied. Keep it somewhere safe."));

  load();
  setInterval(load, REFRESH_MS);
  document.addEventListener("visibilitychange", () => document.visibilityState === "visible" && load());
}

if (list) showDay();
else showStart();

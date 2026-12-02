// The family view: start or open a list, see what's been ticked today, tick, undo, change, remove and add.
const API = "/day23/api/v1";
const PAGE = "/day23/family";
const params = new URLSearchParams(location.search);
const list = params.get("list");
const $ = (id) => document.getElementById(id);
const REFRESH_MS = 10_000;
const LIST_ID = /^[A-Za-z0-9_-]{16,64}$/;

const CARDS = [
  ["medicine", "💊", "Medicine"],
  ["water", "💧", "Water"],
  ["food", "🍽️", "Food"],
  ["walk", "🚶", "Walk"],
  ["wash", "🚿", "Wash"],
  ["dress", "👕", "Get dressed"],
  ["out", "🚪", "Going out"],
  ["other", "⭐", "Other"],
];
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
const ukDay = new Intl.DateTimeFormat("en-GB", { timeZone: "UTC", weekday: "long", day: "numeric", month: "long" });

const url = (path = "") => `${API}/lists/${encodeURIComponent(list)}${path}`;
const pageLink = (id) => `${location.origin}${PAGE}?list=${encodeURIComponent(id)}`;

/** A list id from whatever was pasted: the code itself, or any link carrying ?list=. */
function listFrom(text) {
  const pasted = text.trim();
  return pasted.match(/[?&]list=([A-Za-z0-9_-]+)/)?.[1] ?? pasted;
}

async function copy(text, done) {
  try {
    await navigator.clipboard.writeText(text);
    $("message").textContent = done;
  } catch {
    $("message").textContent = "Couldn't copy. Press and hold to copy it instead.";
  }
}

// Starting or opening a list

function showStart() {
  $("start").hidden = false;

  $("new-list").addEventListener("click", async () => {
    $("new-list").disabled = true;
    try {
      const response = await fetch(`${API}/lists`, { method: "POST" });
      if (response.status === 429) throw new Error("busy");
      if (!response.ok) throw new Error(String(response.status));
      const { id } = await response.json();
      location.href = `${PAGE}?list=${encodeURIComponent(id)}&new`;
    } catch (e) {
      $("new-list").disabled = false;
      $("start-message").textContent = e.message === "busy" ? "That's a lot of new lists today. Try again tomorrow." : "That didn't work. Try again in a moment.";
    }
  });

  $("open-form").addEventListener("submit", async (event) => {
    event.preventDefault();
    const id = listFrom($("open-code").value);
    const say = (text) => ($("start-message").textContent = text);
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
let cardPicked = false;

function say(text) {
  $("message").textContent = text;
}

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

function button(label, onClick, quiet = true) {
  const node = document.createElement("button");
  node.type = "button";
  node.className = quiet ? "btn small quiet" : "btn small";
  node.textContent = label;
  node.addEventListener("click", onClick);
  return node;
}

function row(item) {
  const node = $("row-template").content.firstElementChild.cloneNode(true);
  node.querySelector(".halo").textContent = item.icon;
  node.querySelector(".time").textContent = item.time;
  node.querySelector(".title").textContent = item.title;
  const note = node.querySelector(".note");
  note.textContent = item.note ?? "";
  note.hidden = !item.note;

  const tag = node.querySelector(".tag");
  const who = node.querySelector(".who");
  if (item.done && item.doneAt) {
    tag.classList.add("ticked");
    tag.textContent = `Ticked ${tickedAt(item.doneAt)}`;
    who.textContent = WHO[item.doneBy] ?? `by ${item.doneBy}`;
  } else {
    tag.textContent = "Not done yet";
    if (item.card === "medicine") who.textContent = "Theirs to tick";
  }

  const acts = node.querySelector(".acts");
  if (item.done) acts.append(button("Undo", () => setDone(item, false)));
  else if (item.card !== "medicine") acts.append(button("Tick", () => setDone(item, true), false));
  acts.append(button("Change", () => startEditing(item)), button("Remove", () => remove(item)));
  return node;
}

function render(next) {
  today = next;
  $("heading").textContent = ukDay.format(new Date(`${today.date}T12:00:00Z`));
  if (!today.items.length) {
    const empty = document.createElement("li");
    empty.className = "empty";
    empty.textContent = "Nothing on the list yet. Add the first thing below.";
    $("rows").replaceChildren(empty);
  } else $("rows").replaceChildren(...today.items.map(row));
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
      $("rows").replaceChildren();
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

function pictures() {
  for (const [id, emoji, label] of CARDS) {
    const option = document.createElement("label");
    const input = document.createElement("input");
    input.type = "radio";
    input.name = "card";
    input.value = id;
    const chip = document.createElement("span");
    chip.textContent = `${emoji} ${label}`;
    option.append(input, chip);
    input.addEventListener("change", () => (cardPicked = true));
    $("pictures").append(option);
  }
}

const pickedCard = () => document.querySelector('input[name="card"]:checked')?.value ?? "other";
const pickCard = (card) => (document.querySelector(`input[name="card"][value="${card}"]`).checked = true);

function resetForm() {
  $("item-form").reset();
  $("when").value = "12:00";
  pickCard("other");
  cardPicked = false;
}

function startEditing(item) {
  editing = item;
  $("what").value = item.title;
  $("when").value = item.time;
  $("note").value = item.note ?? "";
  pickCard(item.card);
  cardPicked = true;
  $("form-title").textContent = `Change ${item.title}`;
  $("form-submit").textContent = "Save the change";
  $("form-cancel").hidden = false;
  $("form-message").textContent = "";
  $("item-form").scrollIntoView({ behavior: matchMedia("(prefers-reduced-motion: reduce)").matches ? "auto" : "smooth", block: "start" });
  $("what").focus({ preventScroll: true });
}

function stopEditing() {
  editing = null;
  resetForm();
  $("form-title").textContent = "Add to every day";
  $("form-submit").textContent = "Add";
  $("form-cancel").hidden = true;
}

async function submit(event) {
  event.preventDefault();
  const sayHere = (text) => ($("form-message").textContent = text);
  const title = $("what").value.trim();
  const time = $("when").value;
  const note = $("note").value.trim() || null;
  const card = pickedCard();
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
  if (!saved) return;
  if (editing) stopEditing();
  else resetForm();
}

function showDay() {
  $("day").hidden = false;
  $("kicker").textContent = "Today's list";
  $("heading").textContent = "One moment";
  $("sub").textContent = "Ticks show up here as they happen. Change the day and it changes on their phone within a minute.";
  if (params.has("new")) {
    $("welcome").hidden = false;
    history.replaceState(null, "", `${PAGE}?list=${encodeURIComponent(list)}`);
  }

  pictures();
  resetForm();
  $("what").addEventListener("input", () => cardPicked || pickCard(guessCard($("what").value)));
  $("item-form").addEventListener("submit", submit);
  $("form-cancel").addEventListener("click", () => {
    stopEditing();
    $("form-message").textContent = "";
  });

  $("code").textContent = list;
  $("person-link").href = `/day23/?list=${encodeURIComponent(list)}`;
  $("export-link").href = url("/export");
  $("copy-code").addEventListener("click", () => copy(list, "List code copied."));
  $("copy-link").addEventListener("click", () => copy(pageLink(list), "Link copied. Keep it somewhere safe."));

  load();
  setInterval(load, REFRESH_MS);
  document.addEventListener("visibilitychange", () => document.visibilityState === "visible" && load());
}

if (list) showDay();
else showStart();

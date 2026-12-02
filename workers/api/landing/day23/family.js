// The family view: edit today's list and see what's been ticked and when.
const API = "/day23/api/v1";
const list = new URLSearchParams(location.search).get("list");
const $ = (id) => document.getElementById(id);
const REFRESH_MS = 10_000;

const KINDS = { medicine: "Medicine", meal: "Meal", appointment: "Appointment", task: "Task" };
const CARDS = {
  medicine: "💊 Medicine",
  water: "💧 Water",
  food: "🍽️ Food",
  walk: "🚶 Walk",
  wash: "🚿 Wash",
  dress: "👕 Get dressed",
  out: "🚪 Going out",
  other: "⭐ Other",
};
const CARD_FOR_KIND = { medicine: "medicine", meal: "food", appointment: "out", task: "other" };
const WHO = { tap: "by them, with a card", button: "by them", family: "by family" };
const ukClock = new Intl.DateTimeFormat("en-GB", { timeZone: "Europe/London", hour: "2-digit", minute: "2-digit", hourCycle: "h23" });
const localClock = new Intl.DateTimeFormat("en-GB", { hour: "2-digit", minute: "2-digit", hourCycle: "h23" });
const ukDay = new Intl.DateTimeFormat("en-GB", { timeZone: "Europe/London", weekday: "long", day: "numeric", month: "long" });

const url = (path = "") => `${API}/lists/${encodeURIComponent(list)}${path}`;
const say = (text) => ($("message").textContent = text);

function doneAt(iso) {
  const at = new Date(iso);
  const uk = ukClock.format(at);
  const here = localClock.format(at);
  return here === uk ? uk : `${uk} (${here} your time)`;
}

function setStatus(row, item) {
  const status = row.querySelector(".status");
  status.classList.toggle("waiting", !item?.done);
  if (!item) status.textContent = "New, not saved yet";
  else if (item.done) status.textContent = `✓ Done at ${doneAt(item.doneAt)}, ${WHO[item.doneBy] ?? `by ${item.doneBy}`}`;
  else status.textContent = "Not done yet";
}

function options(select, labels, value) {
  for (const [key, label] of Object.entries(labels)) select.add(new Option(label, key));
  select.value = value;
}

function addRow(item) {
  const row = $("row").content.firstElementChild.cloneNode(true);
  if (item) row.dataset.id = item.id;
  row.querySelector(".time").value = item?.time ?? "12:00";
  row.querySelector(".title").value = item?.title ?? "";
  row.querySelector(".note").value = item?.note ?? "";
  const kind = row.querySelector(".kind");
  const card = row.querySelector(".card");
  options(kind, KINDS, item?.kind ?? "task");
  options(card, CARDS, item?.card ?? "other");
  kind.addEventListener("change", () => (card.value = CARD_FOR_KIND[kind.value]));
  card.addEventListener("change", () => {
    if (card.value === "medicine") kind.value = "medicine";
    else if (kind.value === "medicine") kind.value = "task";
  });
  row.querySelector(".remove").addEventListener("click", () => {
    row.remove();
    say("Removed. Save the list to keep the change.");
  });
  setStatus(row, item);
  $("rows").append(row);
  return row;
}

function render(today) {
  $("date").textContent = ukDay.format(new Date(`${today.date}T12:00:00Z`));
  $("rows").replaceChildren();
  today.items.forEach(addRow);
}

/** Ticks arriving while the family is mid-edit only touch the status lines. */
function updateStatuses(today) {
  const byId = new Map(today.items.map((item) => [item.id, item]));
  for (const row of $("rows").children) if (row.dataset.id) setStatus(row, byId.get(row.dataset.id));
}

async function load(first) {
  try {
    const response = await fetch(url("/today"), { cache: "no-store" });
    if (response.status === 404) return say("This list isn't here. Check the link.");
    if (!response.ok) throw new Error(String(response.status));
    const today = await response.json();
    if (first) render(today);
    else updateStatuses(today);
  } catch {
    say("Can't reach the list just now. Trying again.");
  }
}

$("add").addEventListener("click", () => addRow(null).querySelector(".title").focus());

$("save").addEventListener("click", async () => {
  const items = [...$("rows").children].map((row) => ({
    id: row.dataset.id,
    time: row.querySelector(".time").value,
    title: row.querySelector(".title").value,
    kind: row.querySelector(".kind").value,
    card: row.querySelector(".card").value,
    note: row.querySelector(".note").value,
  }));
  $("save").disabled = true;
  try {
    const response = await fetch(url(), { method: "PUT", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ items }) });
    const body = await response.json();
    if (!response.ok) say(body.message ?? "That didn't save. Check each thing has a time and a title.");
    else {
      render(body);
      say("Saved. Their page and phone pick it up within a minute.");
    }
  } catch {
    say("That didn't save. Try again in a moment.");
  }
  $("save").disabled = false;
});

$("copy").addEventListener("click", async () => {
  try {
    await navigator.clipboard.writeText(list);
    say("List code copied.");
  } catch {
    say("Couldn't copy. Press and hold the code instead.");
  }
});

if (list) {
  $("person-link").href = `/day23/?list=${encodeURIComponent(list)}`;
  $("export-link").href = url("/export");
  $("code").textContent = list;
  load(true);
  setInterval(() => load(false), REFRESH_MS);
} else {
  location.replace("/day23/");
}

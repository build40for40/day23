// The one thing at a time page, on the Day clock design. The next thing, one Done, and the next one peeking out behind.
const API = "/day23/api/v1";
const list = new URLSearchParams(location.search).get("list");
const $ = (id) => document.getElementById(id);
const REFRESH_MS = 10_000;
const MOMENT_MS = 6_000;

const ukParts = new Intl.DateTimeFormat("en-GB", { timeZone: "Europe/London", weekday: "long", day: "numeric", month: "long", hour: "2-digit", minute: "2-digit", hourCycle: "h23" });

let today = null;
let busy = false;
let justDone = null;
let momentTimer = null;

function ukNow() {
  const parts = Object.fromEntries(ukParts.formatToParts(new Date()).map(({ type, value }) => [type, value]));
  return { ...parts, minutes: Number(parts.hour) * 60 + Number(parts.minute) };
}

const partOfDay = (hour) => (hour < 6 ? "night" : hour < 12 ? "morning" : hour < 17 ? "afternoon" : hour < 20 ? "evening" : "night");

function drawCasing() {
  const now = ukNow();
  const hour = Number(now.hour);
  const night = hour >= 20 || hour < 6;
  document.documentElement.dataset.face = night ? "night" : "day";
  document.documentElement.dataset.tod = partOfDay(hour);
  $("clock").textContent = `${now.hour}:${now.minute}`;
  $("clock").setAttribute("aria-label", `The time is ${now.hour}:${now.minute}`);
  $("sky").replaceChildren(icon(night ? "moon" : "sun", 2));
  $("weekday").textContent = now.weekday;
  $("part").textContent = partOfDay(hour);
  $("date").textContent = `${now.day} ${now.month}`;
  return now;
}

/** A teal slice of the hour that shrinks towards twelve o'clock, or a ring once its time has come. */
function slice(minutesLeft) {
  const track = '<circle cx="14" cy="14" r="13" fill="none" stroke="currentColor" stroke-opacity="0.25" stroke-width="2"/>';
  if (minutesLeft <= 0) return `${track}<circle cx="14" cy="14" r="12" fill="none" stroke="var(--done)" stroke-width="4"/>`;
  const sweep = 2 * Math.PI * Math.min(minutesLeft / 60, 1);
  const r = 11;
  const at = (angle) => `${(14 + r * Math.cos(angle)).toFixed(2)} ${(14 + r * Math.sin(angle)).toFixed(2)}`;
  if (sweep >= 2 * Math.PI - 0.001) return `${track}<circle cx="14" cy="14" r="${r}" fill="var(--done)"/>`;
  const end = -Math.PI / 2;
  return `${track}<path d="M14 14L${at(end - sweep)}A${r} ${r} 0 ${sweep > Math.PI ? 1 : 0} 1 ${at(end)}Z" fill="var(--done)"/>`;
}

function whenWords(time, minutesLeft) {
  if (minutesLeft <= 0) return `${time} · Now`;
  if (minutesLeft < 60) return `${time} · In ${minutesLeft} minute${minutesLeft === 1 ? "" : "s"}`;
  return time;
}

/** Long words shrink to fit the card rather than being cut off. */
function fit() {
  const inner = $("fit");
  inner.style.transform = "";
  inner.style.width = "";
  const room = inner.parentElement.clientHeight;
  const need = inner.scrollHeight;
  if (need <= room || !room) return;
  const scale = room / need;
  inner.style.width = `${100 / scale}%`;
  inner.style.transform = `scale(${scale})`;
}

function show({ card = null, iconName, title, note = "", time = null, done = false }) {
  $("halo").replaceChildren(icon(iconName ?? card, 1.7));
  $("title").textContent = title;
  $("note").textContent = note;
  $("done").hidden = !done;
  const when = $("when");
  when.hidden = !time;
  if (time) {
    const [h, m] = time.split(":").map(Number);
    const minutesLeft = h * 60 + m - ukNow().minutes;
    $("slice").innerHTML = slice(minutesLeft);
    $("slice").style.display = minutesLeft < 60 ? "" : "none";
    $("when-text").textContent = whenWords(time, minutesLeft);
  }
  fit();
}

function render() {
  drawCasing();
  if (!today) return;
  const left = today.items.filter((item) => !item.done);
  const [now, then] = left;
  if (now) show({ card: now.card, title: now.title, note: now.note ?? "", time: now.time, done: true });
  else if (today.items.length) show({ iconName: "moon", title: "All done for today", note: "Nice one. Have a rest." });
  else show({ iconName: "sun", title: "Nothing on the list yet" });

  $("then").hidden = !then;
  if (then) {
    $("then-icon").replaceChildren(icon(then.card));
    $("then-title").textContent = then.title;
    $("then").setAttribute("aria-label", `Then: ${then.title}`);
  }

  const doneToday = today.items.filter((item) => item.done).length;
  $("moment").hidden = !justDone;
  if (justDone) {
    const undo = document.createElement("button");
    undo.type = "button";
    undo.textContent = "Undo";
    undo.addEventListener("click", takeBack);
    $("moment").replaceChildren(icon("check", 2.6), `${doneToday} done today`, undo);
  }
}

const say = (text) => ($("notice").textContent = text);

async function refresh() {
  if (busy) return;
  try {
    const response = await fetch(`${API}/lists/${encodeURIComponent(list)}/today`, { cache: "no-store" });
    if (response.status === 404) {
      today = null;
      $("then").hidden = true;
      return show({ iconName: "search", title: "This list isn't here", note: "Ask your family to set it up again." });
    }
    if (!response.ok) throw new Error(String(response.status));
    today = await response.json();
    say("");
    render();
  } catch {
    if (!today) show({ iconName: "search", title: "Getting your list", note: "Can't reach it just now. Trying again." });
    else say("Can't reach the list just now. Trying again.");
  }
}

async function done() {
  const now = today?.items.find((item) => !item.done);
  if (!now || busy) return;
  busy = true;
  $("done").disabled = true;
  try {
    const response = await fetch(`${API}/lists/${encodeURIComponent(list)}/tap`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ card: now.card, by: "button" }),
    });
    if (!response.ok) throw new Error(String(response.status));
    const { ticked } = await response.json();
    justDone = ticked?.id ?? now.id;
    clearTimeout(momentTimer);
    momentTimer = setTimeout(() => {
      justDone = null;
      render();
    }, MOMENT_MS);
    say("");
  } catch {
    say("That didn't go through. Press Done again in a moment.");
  }
  busy = false;
  $("done").disabled = false;
  await refresh();
}

async function takeBack() {
  const id = justDone;
  clearTimeout(momentTimer);
  justDone = null;
  render();
  if (!id) return;
  try {
    const response = await fetch(`${API}/lists/${encodeURIComponent(list)}/items/${encodeURIComponent(id)}`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ done: false, by: "family" }),
    });
    if (!response.ok) throw new Error(String(response.status));
  } catch {
    say("That didn't go through. Try Undo again in a moment.");
  }
  await refresh();
}

if (!list) location.replace("/tick/family");
else {
  $("done").append(icon("check", 2.6), "Done");
  $("done").addEventListener("click", done);
  render();
  show({ iconName: "search", title: "Getting your list" });
  refresh();
  setInterval(refresh, REFRESH_MS);
  setInterval(render, 20_000);
  addEventListener("resize", fit);
  document.addEventListener("visibilitychange", () => document.visibilityState === "visible" && refresh());
}

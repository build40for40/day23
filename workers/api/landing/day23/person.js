// The one-thing view: the next thing on today's list and one Done button.
const API = "/day23/api/v1";
const list = new URLSearchParams(location.search).get("list");
const $ = (id) => document.getElementById(id);
const REFRESH_MS = 10_000;
let now = null;
let busy = false;

function show({ when = "", icon = "", title, note = "", done = false, start = false }) {
  $("when").textContent = when;
  $("icon").textContent = icon;
  $("title").textContent = title;
  $("note").textContent = note;
  $("done").hidden = !done;
  $("start").hidden = !start;
}

function render(today) {
  now = today.now;
  if (now) show({ when: now.time, icon: now.icon, title: now.title, note: now.note ?? "", done: true });
  else if (today.items.length) show({ icon: "🌙", title: "All done for today", note: "Nothing else to do. Well done." });
  else show({ icon: "☀️", title: "Nothing on the list yet" });
}

async function refresh() {
  if (busy) return;
  try {
    const response = await fetch(`${API}/lists/${encodeURIComponent(list)}/today`, { cache: "no-store" });
    if (response.status === 404) return show({ icon: "🔎", title: "This list isn't here", note: "Ask your family for the link again." });
    if (!response.ok) throw new Error(String(response.status));
    render(await response.json());
    $("foot").textContent = "";
  } catch {
    $("foot").textContent = "Can't reach the list just now. Trying again.";
  }
}

$("done").addEventListener("click", async () => {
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
    $("foot").textContent = "";
  } catch {
    $("foot").textContent = "That didn't go through. Press Done again in a moment.";
  }
  busy = false;
  $("done").disabled = false;
  await refresh();
});

$("start").addEventListener("click", async () => {
  $("start").disabled = true;
  try {
    const response = await fetch(`${API}/lists`, { method: "POST" });
    if (!response.ok) throw new Error(String(response.status));
    const { id } = await response.json();
    location.href = `/day23/family?list=${encodeURIComponent(id)}`;
  } catch {
    $("start").disabled = false;
    $("foot").textContent = "That didn't work. Try again in a moment.";
  }
});

if (list) {
  refresh();
  setInterval(refresh, REFRESH_MS);
  document.addEventListener("visibilitychange", () => document.visibilityState === "visible" && refresh());
} else {
  show({ icon: "🗓️", title: "One thing at a time", note: "A day's list for someone you look after, made up to start with.", start: true });
}

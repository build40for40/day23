// The landing page: icons, the two waitlist forms and the three views gallery.

// A few icons only this page needs, in the same stroke style as icons.js.
Object.assign(ICONS, {
  lock: '<rect x="5" y="10.5" width="14" height="10" rx="2.5"/><path d="M8 10.5V7.5a4 4 0 0 1 8 0v3"/>',
  voice: '<path d="M4 15.5V8.5"/><path d="M8 18V6"/><path d="M12 14V10"/><path d="M16 17V7"/><path d="M20 13.5v-3"/>',
  tag: '<circle cx="12" cy="12" r="8.5"/><path d="M8.5 12.2a3.5 3.5 0 0 1 7 0"/><path d="M6 10.5a6.4 6.4 0 0 1 12 0"/><circle cx="12" cy="13.8" r="1.2"/>',
});
for (const el of document.querySelectorAll("[data-icon]")) el.append(icon(el.dataset.icon, el.dataset.icon === "check" ? 2.6 : 1.8));

// The waitlist. Sign-ups go to the site Worker's access form (app "tick"), which saves them to D1.
// Without JavaScript a form posts normally and the Worker redirects back to /tick/#requested.
const forms = [...document.querySelectorAll("[data-waitlist]")];

function showDone() {
  for (const form of forms) {
    form.hidden = true;
    form.nextElementSibling.hidden = false;
  }
}

if (location.hash === "#requested") {
  showDone();
  document.getElementById("waitlist").scrollIntoView();
}

for (const form of forms) {
  const status = form.querySelector(".form-status");
  form.addEventListener("submit", async (event) => {
    event.preventDefault();
    const button = form.querySelector('button[type="submit"]');
    button.disabled = true;
    status.textContent = "Sending…";
    try {
      const res = await fetch(form.action, { method: "POST", body: new FormData(form), headers: { Accept: "application/json" } });
      if (!res.ok) throw new Error((await res.text()) || "That didn't send. Try again in a moment.");
      status.textContent = "";
      showDone();
      form.nextElementSibling.setAttribute("tabindex", "-1");
      form.nextElementSibling.focus({ preventScroll: true });
    } catch (err) {
      status.textContent = err instanceof TypeError ? "You look offline. Check your connection and try again." : err.message;
      button.disabled = false;
    }
  });
}

// Three views: the list on the left picks the picture, and swiping the pictures moves the list.
const slides = document.querySelector(".slides");
const tabs = [...document.querySelectorAll("[data-slide]")];
const count = document.querySelector("[data-count]");
const smooth = matchMedia("(prefers-reduced-motion: reduce)").matches ? "auto" : "smooth";
let current = 0;

function mark(index) {
  current = index;
  tabs.forEach((tab, i) => (i === index ? tab.setAttribute("aria-current", "true") : tab.removeAttribute("aria-current")));
  count.textContent = String(index + 1);
}

function show(index) {
  const next = (index + tabs.length) % tabs.length;
  slides.scrollTo({ left: next * slides.clientWidth, behavior: smooth });
  mark(next);
}

for (const tab of tabs) tab.addEventListener("click", () => show(Number(tab.dataset.slide)));
for (const arrow of document.querySelectorAll("[data-step]")) arrow.addEventListener("click", () => show(current + Number(arrow.dataset.step)));
slides.addEventListener("keydown", (event) => {
  if (event.key === "ArrowRight") { event.preventDefault(); show(current + 1); }
  if (event.key === "ArrowLeft") { event.preventDefault(); show(current - 1); }
});
let settle;
slides.addEventListener("scroll", () => {
  clearTimeout(settle);
  settle = setTimeout(() => mark(Math.round(slides.scrollLeft / slides.clientWidth)), 80);
}, { passive: true });

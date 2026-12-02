// Tick's stroke icons, from the day clock design: one per card, plus the few the pages need.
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
  sun: '<circle cx="12" cy="12" r="4"/><path d="M12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2M5.3 5.3l1.4 1.4M17.3 17.3l1.4 1.4M5.3 18.7l1.4-1.4M17.3 6.7l1.4-1.4"/>',
  moon: '<path d="M20 14.5A8 8 0 1 1 9.5 4a6.5 6.5 0 0 0 10.5 10.5z"/>',
  search: '<circle cx="11" cy="11" r="6.5"/><path d="M16 16l4.5 4.5"/>',
  undo: '<path d="M9 14L4 9l5-5"/><path d="M4 9h10a6 6 0 0 1 0 12h-3"/>',
  bin: '<path d="M4 7h16"/><path d="M9 7V4h6v3"/><path d="M6 7l1 14h10l1-14"/>',
};
function icon(name, width = 1.8) {
  const svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
  for (const [key, value] of Object.entries({ viewBox: "0 0 24 24", fill: "none", stroke: "currentColor", "stroke-width": width, "stroke-linecap": "round", "stroke-linejoin": "round", "aria-hidden": "true" })) svg.setAttribute(key, value);
  svg.innerHTML = ICONS[name] ?? ICONS.other;
  return svg;
}

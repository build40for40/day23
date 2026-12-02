/** Every day and time the list knows is UK time. */
export const ZONE = "Europe/London";

const parts = new Intl.DateTimeFormat("en-GB", {
  timeZone: ZONE,
  year: "numeric",
  month: "2-digit",
  day: "2-digit",
  hour: "2-digit",
  minute: "2-digit",
  hourCycle: "h23",
});

/** [date] as a UK wall clock time, "2026-12-02T16:00". */
export function londonWall(date: Date): string {
  const p: Record<string, string> = {};
  for (const part of parts.formatToParts(date)) p[part.type] = part.value;
  return `${p.year}-${p.month}-${p.day}T${p.hour}:${p.minute}`;
}

/** The UK date at [date], "2026-12-02". */
export function ukDate(date: Date): string {
  return londonWall(date).slice(0, 10);
}

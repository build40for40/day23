import { describe, expect, it } from "vitest";
import { londonWall, ukDate } from "./time";

describe("UK time", () => {
  it("writes wall clock times in winter and summer", () => {
    expect(londonWall(new Date("2026-12-02T16:00:00Z"))).toBe("2026-12-02T16:00");
    expect(londonWall(new Date("2026-07-01T15:00:00Z"))).toBe("2026-07-01T16:00");
  });

  it("turns the day over at UK midnight", () => {
    expect(ukDate(new Date("2026-07-01T22:59:00Z"))).toBe("2026-07-01");
    expect(ukDate(new Date("2026-07-01T23:00:00Z"))).toBe("2026-07-02");
  });
});

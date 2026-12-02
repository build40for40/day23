import { DurableObject } from "cloudflare:workers";
import { HttpError } from "./http";
import { ukDate } from "./time";

/** Requests one IP address may make each minute. The pages and the app ask for the list every few seconds. */
export const PER_IP_PER_MINUTE = 120;
/** New lists one IP address may start each UK day. */
export const NEW_LISTS_PER_IP = 10;

export interface Hit {
  ok: boolean;
  /** Seconds until the window resets, when not ok. */
  retryAfter: number;
}

/** A counter in fixed windows, one object per IP address. */
export class Limiter extends DurableObject<Env> {
  async hit(bucket: string, limit: number, retryAfter: number): Promise<Hit> {
    const count = (await this.ctx.storage.get<number>(bucket)) ?? 0;
    if (count >= limit) return { ok: false, retryAfter };
    await this.ctx.storage.put(bucket, count + 1);
    const stale = [...(await this.ctx.storage.list<number>()).keys()].filter((key) => key !== bucket);
    for (const key of stale) await this.ctx.storage.delete(key);
    return { ok: true, retryAfter: 0 };
  }
}

const ip = (request: Request) => request.headers.get("CF-Connecting-IP") ?? "unknown";

/** Counts this request against its IP's minute, or throws a 429. */
export async function checkLimits(env: Pick<Env, "LIMITER">, request: Request, now = new Date()): Promise<void> {
  const minute = Math.floor(now.getTime() / 60_000);
  const hit = await env.LIMITER.getByName(`ip:${ip(request)}`).hit(`m:${minute}`, PER_IP_PER_MINUTE, 60 - now.getUTCSeconds());
  if (!hit.ok) throw new HttpError(429, "rate_limited", { message: "Too many requests. Try again in a minute." }, { "Retry-After": String(hit.retryAfter) });
}

/** Counts a new list against its IP's UK day, or throws a 429. */
export async function checkNewList(env: Pick<Env, "LIMITER">, request: Request, now = new Date()): Promise<void> {
  const hit = await env.LIMITER.getByName(`new:${ip(request)}`).hit(`d:${ukDate(now)}`, NEW_LISTS_PER_IP, 3600);
  if (!hit.ok) throw new HttpError(429, "daily_cap", { message: "That's enough new lists for today. Try again tomorrow." }, { "Retry-After": "3600" });
}

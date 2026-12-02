import { BASE_PATH, HttpError, error, isPlainObject, json, readJson } from "./http";
import { checkLimits, checkNewList } from "./limits";
import { isCard, isDoneBy, isItemId, parseItems, seedItems } from "./list";

export { DayList } from "./day_list";
export { Limiter } from "./limits";

const API_ROOT = "/day23/api";
const MAX_BODY = 32 * 1024;
const LIST_ID = /^[A-Za-z0-9_-]{16,64}$/;
const STICKER = /^\/day23\/t\/[^/]+\/?$/;
const NO_STORE = { "Cache-Control": "no-store" };

/** The pages moved to /tick, so links already shared to the /day23 pages still land somewhere. */
function movedPage({ pathname, searchParams }: URL): string | null {
  const list = searchParams.get("list");
  const query = list ? `?list=${encodeURIComponent(list)}` : "";
  if (pathname === "/day23" || pathname === "/day23/") return list ? `/tick/today${query}` : "/tick/family";
  if (pathname === "/day23/family" || pathname === "/day23/family/") return `/tick/family${query}`;
  return null;
}

export default {
  async fetch(request, env): Promise<Response> {
    const url = new URL(request.url);
    const { pathname } = url;
    const moved = movedPage(url);
    if (moved) return Response.redirect(new URL(moved, url).toString(), 301);
    if (STICKER.test(pathname)) return env.ASSETS.fetch(new URL("/day23/sticker", request.url));
    if (!pathname.startsWith(`${API_ROOT}/`) && pathname !== API_ROOT) return env.ASSETS.fetch(request);
    try {
      if (pathname === `${BASE_PATH}/health`) {
        if (request.method !== "GET") return methodNotAllowed("GET");
        return json({ ok: true });
      }
      await checkLimits(env, request);
      if (pathname === `${BASE_PATH}/lists`) {
        if (request.method !== "POST") return methodNotAllowed("POST");
        await checkNewList(env, request);
        const id = newListId();
        const list = env.LISTS.getByName(id);
        await list.create(seedItems(() => crypto.randomUUID()));
        return json({ id, ...(await list.today(Date.now())) }, 201, NO_STORE);
      }

      const [id, resource, itemId, ...rest] = pathname.startsWith(`${BASE_PATH}/lists/`) ? pathname.slice(`${BASE_PATH}/lists/`.length).split("/") : [];
      if (!id || !LIST_ID.test(id) || rest.length) return error(404, "not_found");
      const list = env.LISTS.getByName(id);
      const found = <T>(value: T | null): T => {
        if (value === null) throw new HttpError(404, "not_found");
        return value;
      };

      if (resource === "items" && itemId) {
        if (request.method !== "PATCH") return methodNotAllowed("PATCH");
        const body = await readJson(request, MAX_BODY);
        const input = isPlainObject(body) ? body : {};
        if (typeof input.done !== "boolean") return error(400, "bad_done");
        const by = input.by ?? "family";
        if (!isDoneBy(by)) return error(400, "bad_by");
        const result = found(await list.setDone(itemId, input.done, by, Date.now()));
        if (result === "no_item") return error(404, "no_item");
        if (result === "refused") return error(409, "medicine_needs_tap", { message: "Only the person can tick their medicine." });
        return json(result, 200, NO_STORE);
      }
      if (itemId !== undefined) return error(404, "not_found");
      if (resource === undefined) {
        if (request.method !== "PUT") return methodNotAllowed("PUT");
        const items = parseItems(await readJson(request, MAX_BODY), () => crypto.randomUUID());
        return json(found(await list.replace(items, Date.now())), 200, NO_STORE);
      }
      if (resource === "today") {
        if (request.method !== "GET") return methodNotAllowed("GET");
        return json(found(await list.today(Date.now())), 200, NO_STORE);
      }
      if (resource === "tap") {
        if (request.method !== "POST") return methodNotAllowed("POST");
        const body = await readJson(request, MAX_BODY);
        const input = isPlainObject(body) ? body : {};
        if (!isCard(input.card)) return error(400, "bad_card");
        const by = input.by ?? "tap";
        if (!isDoneBy(by)) return error(400, "bad_by");
        if (input.id !== undefined && !isItemId(input.id)) return error(400, "bad_id");
        const result = found(await list.tap(input.card, by, Date.now(), input.id));
        if (result === "refused") return error(409, "medicine_needs_tap", { message: "Only the person can tick their medicine." });
        if (result === "no_item") return error(404, "no_item", { message: "That thing isn't on the list." });
        if (result === "wrong_card") return error(409, "wrong_card", { message: "That thing has a different card." });
        return json(result, 200, NO_STORE);
      }
      if (resource === "export") {
        if (request.method !== "GET") return methodNotAllowed("GET");
        const data = found(await list.export(Date.now()));
        return json({ id, ...data }, 200, { ...NO_STORE, "Content-Disposition": 'attachment; filename="day23-list.json"' });
      }
      return error(404, "not_found");
    } catch (e) {
      if (e instanceof HttpError) return e.toResponse();
      console.error("unhandled", e);
      return error(500, "internal_error");
    }
  },
} satisfies ExportedHandler<Env>;

function methodNotAllowed(allow: string): Response {
  return error(405, "method_not_allowed", undefined, { Allow: allow });
}

/** 22 random characters: nobody finds a list without being given its link. */
function newListId(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(16));
  return btoa(String.fromCharCode(...bytes))
    .replaceAll("+", "-")
    .replaceAll("/", "_")
    .replaceAll("=", "");
}

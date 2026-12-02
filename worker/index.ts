import {
  guessCard,
  isCard,
  isDoneBy,
  isTime,
  nextItem,
  sortItems,
  tapTarget,
  ukDate,
  type Card,
  type DoneBy,
  type Item,
  type TapResult,
  type Today,
} from '../src/shared/list'

interface Env {
  DB: D1Database
}

const API = '/day23/api/v1'
const LIST_ID = /^[a-z0-9-]{4,40}$/
const MAX_ITEMS = 60
const MAX_TITLE = 80
const MAX_NOTE = 200

export default {
  async fetch(request, env) {
    const { pathname } = new URL(request.url)
    if (!pathname.startsWith(`${API}/lists/`)) return text('Not found', 404)

    const [listId, resource, itemId, ...rest] = pathname.slice(`${API}/lists/`.length).split('/')
    if (!listId || !LIST_ID.test(listId) || rest.length) return text('Not found', 404)
    const method = request.method

    try {
      if (method === 'GET' && resource === 'today' && !itemId) return Response.json(await today(env.DB, listId))
      if (method === 'POST' && resource === 'tap' && !itemId) return tap(env.DB, listId, await body(request))
      if (method === 'POST' && resource === 'seed' && !itemId) return seed(env.DB, listId)
      if (method === 'POST' && resource === 'items' && !itemId) return addItem(env.DB, listId, await body(request))
      if (method === 'PATCH' && resource === 'items' && itemId) return setDone(env.DB, listId, itemId, await body(request))
      if (method === 'DELETE' && resource === 'items' && itemId) return removeItem(env.DB, listId, itemId)
    } catch (error) {
      console.error('Request failed:', error instanceof Error ? error.message : 'Unknown error')
      return text('Something went wrong', 500)
    }
    return text('Not found', 404)
  },
} satisfies ExportedHandler<Env>

const text = (message: string, status: number) => new Response(message, { status })
const error = (code: string, status: number) => Response.json({ error: code }, { status })

async function body(request: Request): Promise<Record<string, unknown>> {
  const value = await request.json().catch(() => null)
  return value && typeof value === 'object' ? (value as Record<string, unknown>) : {}
}

interface ItemRow {
  id: string
  title: string
  card: string
  time: string | null
  note: string | null
  done_at: string | null
  done_by: string | null
}

async function loadItems(db: D1Database, listId: string, date: string): Promise<Item[]> {
  const { results } = await db
    .prepare(
      `SELECT i.id, i.title, i.card, i.time, i.note, t.done_at, t.done_by
       FROM items i LEFT JOIN ticks t ON t.item_id = i.id AND t.date = ?2
       WHERE i.list_id = ?1 ORDER BY i.created_at, i.rowid`,
    )
    .bind(listId, date)
    .all<ItemRow>()
  return sortItems(
    results.map((row) => ({
      id: row.id,
      title: row.title,
      card: isCard(row.card) ? row.card : 'other',
      time: row.time,
      note: row.note,
      done: row.done_at !== null,
      doneAt: row.done_at,
      doneBy: isDoneBy(row.done_by) ? row.done_by : null,
    })),
  )
}

async function today(db: D1Database, listId: string): Promise<Today> {
  const date = ukDate()
  const items = await loadItems(db, listId, date)
  return { date, now: nextItem(items), items }
}

async function tick(db: D1Database, listId: string, itemId: string, date: string, by: DoneBy) {
  await db
    .prepare('INSERT OR IGNORE INTO ticks (item_id, list_id, date, done_at, done_by) VALUES (?1, ?2, ?3, ?4, ?5)')
    .bind(itemId, listId, date, new Date().toISOString(), by)
    .run()
}

async function tap(db: D1Database, listId: string, input: Record<string, unknown>) {
  if (!isCard(input.card)) return error('bad_card', 400)
  const by: DoneBy = isDoneBy(input.by) ? input.by : 'tap'
  // Medicine only counts when the card is really tapped, never because someone said so.
  if (input.card === 'medicine' && by === 'mum') return error('medicine_needs_tap', 409)

  const date = ukDate()
  const target = tapTarget(await loadItems(db, listId, date), input.card)
  if (target) await tick(db, listId, target.id, date, by)

  const items = await loadItems(db, listId, date)
  const result: TapResult = { ticked: items.find((item) => item.id === target?.id) ?? null, next: nextItem(items) }
  return Response.json(result)
}

async function addItem(db: D1Database, listId: string, input: Record<string, unknown>) {
  const title = typeof input.title === 'string' ? input.title.trim().slice(0, MAX_TITLE) : ''
  if (!title) return error('missing_title', 400)
  const card: Card = isCard(input.card) ? input.card : guessCard(title)
  const time = isTime(input.time) ? input.time : null
  const note = typeof input.note === 'string' && input.note.trim() ? input.note.trim().slice(0, MAX_NOTE) : null
  const addedBy = input.addedBy === 'me' ? 'me' : 'family'

  const count = await db.prepare('SELECT COUNT(*) AS n FROM items WHERE list_id = ?1').bind(listId).first<number>('n')
  if ((count ?? 0) >= MAX_ITEMS) return error('list_full', 409)

  const id = crypto.randomUUID()
  await db
    .prepare('INSERT INTO items (id, list_id, title, card, time, note, added_by, created_at) VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8)')
    .bind(id, listId, title, card, time, note, addedBy, new Date().toISOString())
    .run()
  return Response.json(await today(db, listId), { status: 201 })
}

async function setDone(db: D1Database, listId: string, itemId: string, input: Record<string, unknown>) {
  if (typeof input.done !== 'boolean') return error('missing_done', 400)
  const exists = await db.prepare('SELECT 1 FROM items WHERE id = ?1 AND list_id = ?2').bind(itemId, listId).first()
  if (!exists) return error('no_item', 404)

  const date = ukDate()
  if (input.done) await tick(db, listId, itemId, date, 'button')
  else await db.prepare('DELETE FROM ticks WHERE item_id = ?1 AND date = ?2').bind(itemId, date).run()
  return Response.json(await today(db, listId))
}

async function removeItem(db: D1Database, listId: string, itemId: string) {
  await db.batch([
    db.prepare('DELETE FROM ticks WHERE item_id = ?1 AND list_id = ?2').bind(itemId, listId),
    db.prepare('DELETE FROM items WHERE id = ?1 AND list_id = ?2').bind(itemId, listId),
  ])
  return Response.json(await today(db, listId))
}

/** A made-up day for trying it out. Only fills an empty list. */
const DEMO: { title: string; card: Card; time: string | null; note?: string }[] = [
  { title: 'Morning tablets', card: 'medicine', time: '08:00', note: 'The blue box by the kettle' },
  { title: 'Glass of water', card: 'water', time: '08:15' },
  { title: 'Breakfast', card: 'food', time: '08:30' },
  { title: 'Shower', card: 'wash', time: '09:30' },
  { title: 'Get dressed', card: 'dress', time: '10:00', note: 'Wear the blazer, you are seeing the doctor' },
  { title: 'Doctor at the surgery', card: 'out', time: '11:00', note: 'Bus 12 from the end of the road' },
  { title: 'Glass of water', card: 'water', time: '12:30' },
  { title: 'Lunch', card: 'food', time: '13:00' },
  { title: 'Walk to the park', card: 'walk', time: '15:00' },
  { title: 'Glass of water', card: 'water', time: '16:00' },
  { title: 'Evening tablets', card: 'medicine', time: '19:00' },
]

async function seed(db: D1Database, listId: string) {
  const count = await db.prepare('SELECT COUNT(*) AS n FROM items WHERE list_id = ?1').bind(listId).first<number>('n')
  if ((count ?? 0) > 0) return error('not_empty', 409)
  const created = Date.now()
  await db.batch(
    DEMO.map((entry, index) =>
      db
        .prepare('INSERT INTO items (id, list_id, title, card, time, note, added_by, created_at) VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8)')
        .bind(crypto.randomUUID(), listId, entry.title, entry.card, entry.time, entry.note ?? null, 'family', new Date(created + index).toISOString()),
    ),
  )
  return Response.json(await today(db, listId), { status: 201 })
}

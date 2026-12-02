import type { Card, TapResult, Today } from './shared/list'

const base = (listId: string) => `${import.meta.env.BASE_URL}api/v1/lists/${listId}`

async function call<T>(url: string, init?: RequestInit): Promise<T> {
  const response = await fetch(url, init?.body ? { ...init, headers: { 'content-type': 'application/json' } } : init)
  if (!response.ok) throw new Error(`The API answered ${response.status}`)
  return response.json() as Promise<T>
}

const json = (method: string, body: unknown): RequestInit => ({ method, body: JSON.stringify(body) })

export const api = {
  today: (listId: string) => call<Today>(`${base(listId)}/today`),
  tap: (listId: string, card: Card) => call<TapResult>(`${base(listId)}/tap`, json('POST', { card, by: 'tap' })),
  seed: (listId: string) => call<Today>(`${base(listId)}/seed`, { method: 'POST' }),
  add: (listId: string, item: { title: string; card: Card; time?: string | null; note?: string | null; addedBy?: 'me' | 'family' }) =>
    call<Today>(`${base(listId)}/items`, json('POST', item)),
  setDone: (listId: string, itemId: string, done: boolean) => call<Today>(`${base(listId)}/items/${itemId}`, json('PATCH', { done })),
  remove: (listId: string, itemId: string) => call<Today>(`${base(listId)}/items/${itemId}`, { method: 'DELETE' }),
}

/** The page link a card's Shortcuts automation opens. */
export const tapUrl = (listId: string, card: Card) => `${location.origin}${import.meta.env.BASE_URL}#/l/${listId}/tap/${card}`

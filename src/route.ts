import { ref } from 'vue'

import { isCard, type Card } from './shared/list'

export type Route =
  | { name: 'home' }
  | { name: 'person'; listId: string }
  | { name: 'family'; listId: string }
  | { name: 'tap'; listId: string; card: Card }

export function parse(hash: string): Route {
  const [, l, listId, page, card] = hash.replace(/^#/, '').split('/')
  if (l !== 'l' || !listId || !/^[a-z0-9-]{4,40}$/.test(listId)) return { name: 'home' }
  if (page === 'family') return { name: 'family', listId }
  if (page === 'tap' && isCard(card)) return { name: 'tap', listId, card }
  return { name: 'person', listId }
}

export const route = ref<Route>(parse(location.hash))
window.addEventListener('hashchange', () => (route.value = parse(location.hash)))

export const go = (hash: string) => (location.hash = hash)

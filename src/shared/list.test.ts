// @vitest-environment node
import { describe, expect, it } from 'vitest'

import { guessCard, nextItem, sortItems, tapTarget, ukDate, type Item } from './list'

const item = (id: string, card: Item['card'], time: string | null, done = false): Item => ({
  id,
  title: id,
  card,
  time,
  note: null,
  done,
  doneAt: null,
  doneBy: null,
})

describe('the day order', () => {
  it('puts timed items first in time order, then untimed ones as added', () => {
    const items = [item('any', 'other', null), item('late', 'water', '12:00'), item('early', 'medicine', '08:00')]
    expect(sortItems(items).map((i) => i.id)).toEqual(['early', 'late', 'any'])
  })

  it('shows the first undone item as now', () => {
    const items = [item('pills', 'medicine', '08:00', true), item('water', 'water', '10:00')]
    expect(nextItem(items)?.id).toBe('water')
    expect(nextItem([item('pills', 'medicine', '08:00', true)])).toBeNull()
  })
})

describe('a tap', () => {
  it('ticks the next undone item with that card, not just the first item', () => {
    const items = [
      item('pills', 'medicine', '08:00'),
      item('water1', 'water', '10:00', true),
      item('water2', 'water', '12:00'),
      item('water3', 'water', '15:00'),
    ]
    expect(tapTarget(items, 'water')?.id).toBe('water2')
    expect(tapTarget(items, 'walk')).toBeNull()
  })
})

describe('guessing the card from the title', () => {
  it.each([
    ['Drink water', 'water'],
    ['Morning tablets', 'medicine'],
    ['Have lunch', 'food'],
    ['Walk to the park', 'walk'],
    ['Take a shower', 'wash'],
    ['Put on your blazer', 'dress'],
    ['GP at the surgery', 'out'],
    ['Phone Pat', 'other'],
  ])('%s → %s', (title, card) => {
    expect(guessCard(title)).toBe(card)
  })
})

it('uses the London date, not UTC', () => {
  expect(ukDate(new Date('2026-07-01T23:30:00Z'))).toBe('2026-07-02')
  expect(ukDate(new Date('2026-12-02T23:30:00Z'))).toBe('2026-12-02')
})

<script setup lang="ts">
import { onMounted, onUnmounted, ref, watch } from 'vue'

import { api, tapUrl } from '../api'
import { CARD_INFO, CARDS, guessCard, type Card, type Today } from '../shared/list'

const props = defineProps<{ listId: string }>()

const today = ref<Today | null>(null)
const failed = ref(false)
const title = ref('')
const time = ref('')
const note = ref('')
const card = ref<Card>('other')
const cardPicked = ref(false)
const copied = ref<Card | null>(null)

// Pre-pick a card from the title until the family picks one themselves.
watch(title, (value) => {
  if (!cardPicked.value) card.value = guessCard(value)
})

async function load() {
  try {
    today.value = await api.today(props.listId)
    failed.value = false
  } catch {
    failed.value = true
  }
}

function pick(value: Card) {
  card.value = value
  cardPicked.value = true
}

async function add() {
  if (!title.value.trim()) return
  today.value = await api.add(props.listId, { title: title.value, card: card.value, time: time.value || null, note: note.value || null })
  title.value = ''
  time.value = ''
  note.value = ''
  card.value = 'other'
  cardPicked.value = false
}

async function toggle(itemId: string, done: boolean) {
  today.value = await api.setDone(props.listId, itemId, done)
}

async function remove(itemId: string) {
  today.value = await api.remove(props.listId, itemId)
}

async function copy(value: Card) {
  await navigator.clipboard.writeText(tapUrl(props.listId, value))
  copied.value = value
  setTimeout(() => (copied.value = null), 2000)
}

const doneLabel = (by: string | null, at: string | null) => {
  if (!at) return ''
  const when = new Intl.DateTimeFormat('en-GB', { timeZone: 'Europe/London', hour: '2-digit', minute: '2-digit' }).format(new Date(at))
  const how = by === 'tap' ? 'card tap' : by === 'mum' ? 'told Mum' : 'button'
  return `${when}, ${how}`
}

let timer: ReturnType<typeof setInterval> | undefined
onMounted(() => {
  load()
  timer = setInterval(load, 10_000)
})
onUnmounted(() => clearInterval(timer))
</script>

<template>
  <main class="page">
    <h1>Family view</h1>
    <p class="muted">
      Their screen: <a :href="`#/l/${listId}`">open the one-thing view</a>
    </p>
    <p v-if="failed" class="muted">Can't reach the list right now.</p>

    <section v-if="today">
      <h2>Today</h2>
      <ul class="items">
        <li v-for="item in today.items" :key="item.id" :class="{ done: item.done }">
          <span class="emoji" aria-hidden="true">{{ CARD_INFO[item.card].emoji }}</span>
          <span class="what">
            <strong>{{ item.time ? `${item.time} ` : '' }}{{ item.title }}</strong>
            <small v-if="item.note" class="muted">{{ item.note }}</small>
            <small v-if="item.done" class="muted">✓ {{ doneLabel(item.doneBy, item.doneAt) }}</small>
          </span>
          <span class="actions">
            <button class="small" :aria-label="item.done ? 'Undo' : 'Mark done'" @click="toggle(item.id, !item.done)">
              {{ item.done ? 'Undo' : '✓' }}
            </button>
            <button class="small" aria-label="Remove" @click="remove(item.id)">✕</button>
          </span>
        </li>
      </ul>
      <p v-if="!today.items.length" class="muted">Nothing on the list yet.</p>
    </section>

    <form class="add" @submit.prevent="add">
      <h2>Add to every day</h2>
      <label>
        What
        <input v-model="title" maxlength="80" placeholder="Drink a glass of water" required />
      </label>
      <label>
        When (optional)
        <input v-model="time" type="time" />
      </label>
      <label>
        A note for them (optional)
        <input v-model="note" maxlength="200" placeholder="The blue box by the kettle" />
      </label>
      <p class="muted">Which card ticks it?</p>
      <div class="cards">
        <button
          v-for="value in CARDS"
          :key="value"
          type="button"
          class="card"
          :class="{ picked: card === value }"
          :aria-pressed="card === value"
          @click="pick(value)"
        >
          {{ CARD_INFO[value].emoji }} {{ CARD_INFO[value].label }}
        </button>
      </div>
      <button class="big-button" type="submit">Add</button>
    </form>

    <section>
      <h2>Card links</h2>
      <p class="muted">
        In Shortcuts: Automation, New, NFC, scan the card, then Open URLs with its link. Turn off "Ask before running".
      </p>
      <ul class="links">
        <li v-for="value in CARDS" :key="value">
          <span>{{ CARD_INFO[value].emoji }} {{ CARD_INFO[value].label }}</span>
          <button class="small" @click="copy(value)">{{ copied === value ? 'Copied' : 'Copy link' }}</button>
        </li>
      </ul>
    </section>
  </main>
</template>

<style scoped>
h2 {
  font-size: 1.2rem;
  margin: 1.5rem 0 0.5rem;
}
.items,
.links {
  list-style: none;
  margin: 0;
  padding: 0;
}
.items li {
  display: grid;
  grid-template-columns: 2rem 1fr auto;
  gap: 0.5rem;
  align-items: center;
  padding: 0.6rem 0;
  border-bottom: 1px solid var(--line);
}
.items li.done .what strong {
  text-decoration: line-through;
  color: var(--muted);
}
.what {
  display: flex;
  flex-direction: column;
  min-width: 0;
}
.actions {
  display: flex;
  gap: 0.4rem;
}
.small {
  min-width: 2.75rem;
  min-height: 2.75rem;
  border: 2px solid var(--line);
  border-radius: 0.75rem;
  background: var(--card);
}
.add label {
  display: flex;
  flex-direction: column;
  gap: 0.25rem;
  margin-bottom: 0.75rem;
}
.add input {
  min-height: 3rem;
  padding: 0.5rem 0.75rem;
  border: 2px solid var(--line);
  border-radius: 0.75rem;
  background: var(--card);
}
.cards {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 0.5rem;
  margin-bottom: 1rem;
}
.card {
  min-height: 3rem;
  border: 2px solid var(--line);
  border-radius: 0.75rem;
  background: var(--card);
  text-align: left;
  padding: 0.5rem 0.75rem;
}
.card.picked {
  border-color: var(--go);
  background: var(--soft);
  font-weight: 700;
}
.links li {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 0.4rem 0;
  border-bottom: 1px solid var(--line);
}
</style>

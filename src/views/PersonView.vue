<script setup lang="ts">
import { computed, onMounted, onUnmounted, ref } from 'vue'

import { api } from '../api'
import { CARD_INFO, CARDS, type Card, type Today } from '../shared/list'

const props = defineProps<{ listId: string }>()

const today = ref<Today | null>(null)
const failed = ref(false)
const adding = ref(false)
const cheer = ref('')

const later = computed(() => today.value?.items.filter((item) => !item.done && item.id !== today.value?.now?.id) ?? [])
const doneCount = computed(() => today.value?.items.filter((item) => item.done).length ?? 0)

async function load() {
  try {
    today.value = await api.today(props.listId)
    failed.value = false
  } catch {
    failed.value = true
  }
}

async function done() {
  const now = today.value?.now
  if (!now) return
  today.value = await api.setDone(props.listId, now.id, true)
  cheer.value = `Done: ${now.title}. Nice one.`
  setTimeout(() => (cheer.value = ''), 4000)
}

async function addTile(card: Card) {
  today.value = await api.add(props.listId, { title: CARD_INFO[card].label, card, addedBy: 'me' })
  adding.value = false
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
    <p v-if="failed" class="muted">Can't reach the list right now. Trying again…</p>
    <template v-if="today">
      <p class="muted">{{ doneCount }} done today</p>
      <p v-if="cheer" class="cheer" role="status">{{ cheer }}</p>

      <section v-if="today.now" class="now">
        <p class="label">Now</p>
        <div class="emoji" aria-hidden="true">{{ CARD_INFO[today.now.card].emoji }}</div>
        <h1>{{ today.now.title }}</h1>
        <p v-if="today.now.note" class="note">{{ today.now.note }}</p>
        <p v-if="today.now.time" class="muted">{{ today.now.time }}</p>
        <button class="big-button" @click="done">Done ✓</button>
        <p class="muted hint">or tap your {{ CARD_INFO[today.now.card].label.toLowerCase() }} card</p>
      </section>
      <section v-else class="now">
        <div class="emoji" aria-hidden="true">🌙</div>
        <h1>All done for today</h1>
        <p class="note">Brilliant work. Have a rest.</p>
      </section>

      <section v-if="later.length" class="later">
        <h2>Later</h2>
        <ul>
          <li v-for="item in later" :key="item.id">
            <span aria-hidden="true">{{ CARD_INFO[item.card].emoji }}</span>
            <span>{{ item.title }}</span>
            <span class="muted">{{ item.time ?? '' }}</span>
          </li>
        </ul>
      </section>

      <button v-if="!adding" class="quiet-button add" @click="adding = true">+ Add something</button>
      <section v-else class="tiles">
        <button v-for="card in CARDS" :key="card" class="tile" @click="addTile(card)">
          <span class="tile-emoji" aria-hidden="true">{{ CARD_INFO[card].emoji }}</span>
          {{ CARD_INFO[card].label }}
        </button>
        <button class="quiet-button" @click="adding = false">Cancel</button>
      </section>
    </template>
  </main>
</template>

<style scoped>
.now {
  background: var(--card);
  border: 2px solid var(--line);
  border-radius: 1.5rem;
  padding: 1.5rem 1.25rem;
  text-align: center;
}
.label {
  margin: 0;
  font-weight: 700;
  letter-spacing: 0.08em;
  text-transform: uppercase;
  color: var(--muted);
}
.emoji {
  font-size: 5rem;
  line-height: 1.2;
}
h1 {
  font-size: 2.25rem;
  line-height: 1.15;
  margin: 0.25rem 0 0.5rem;
}
.note {
  font-size: 1.35rem;
  margin: 0 0 0.5rem;
}
.hint {
  margin: 0.75rem 0 0;
}
.cheer {
  background: var(--go);
  color: var(--go-ink);
  border-radius: 1rem;
  padding: 0.75rem 1rem;
  font-size: 1.25rem;
  font-weight: 700;
}
.later h2 {
  font-size: 1.1rem;
  margin: 1.5rem 0 0.5rem;
}
.later ul {
  list-style: none;
  margin: 0;
  padding: 0;
}
.later li {
  display: grid;
  grid-template-columns: 2rem 1fr auto;
  gap: 0.5rem;
  padding: 0.5rem 0;
  border-bottom: 1px solid var(--line);
}
.add {
  margin-top: 1.5rem;
  width: 100%;
}
.tiles {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 0.75rem;
  margin-top: 1.5rem;
}
.tile {
  min-height: 6rem;
  border: 2px solid var(--line);
  border-radius: 1.25rem;
  background: var(--card);
  font-size: 1.2rem;
  font-weight: 600;
}
.tile-emoji {
  display: block;
  font-size: 2.5rem;
}
</style>

<script setup lang="ts">
import { onMounted, ref } from 'vue'

import { api } from '../api'
import { go } from '../route'
import { CARD_INFO, type Card, type TapResult } from '../shared/list'

const props = defineProps<{ listId: string; card: Card }>()

const result = ref<TapResult | null>(null)
const failed = ref(false)

onMounted(async () => {
  try {
    result.value = await api.tap(props.listId, props.card)
  } catch {
    failed.value = true
  }
})
</script>

<template>
  <main class="page tap">
    <div class="emoji" aria-hidden="true">{{ CARD_INFO[card].emoji }}</div>
    <p v-if="failed" class="big">That didn't go through. Try tapping again.</p>
    <p v-else-if="!result" class="big">…</p>
    <template v-else>
      <h1 v-if="result.ticked">Done! {{ result.ticked.title }} ✓</h1>
      <h1 v-else>Nothing left for {{ CARD_INFO[card].label.toLowerCase() }} today</h1>
      <section v-if="result.next" class="next">
        <p class="muted">Next</p>
        <p class="big">{{ CARD_INFO[result.next.card].emoji }} {{ result.next.title }}</p>
        <p v-if="result.next.note">{{ result.next.note }}</p>
      </section>
      <p v-else class="big">That's everything for today 🌙</p>
    </template>
    <button class="big-button" @click="go(`#/l/${listId}`)">OK</button>
  </main>
</template>

<style scoped>
.tap {
  text-align: center;
}
.emoji {
  font-size: 6rem;
  line-height: 1.2;
  margin-top: 1rem;
}
h1 {
  font-size: 2.25rem;
  line-height: 1.15;
}
.big {
  font-size: 1.6rem;
  font-weight: 600;
  margin: 0.25rem 0;
}
.next {
  background: var(--card);
  border: 2px solid var(--line);
  border-radius: 1.25rem;
  padding: 1rem;
  margin: 1rem 0 1.5rem;
}
.next p {
  margin: 0.25rem 0;
}
</style>

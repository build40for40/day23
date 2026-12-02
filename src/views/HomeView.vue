<script setup lang="ts">
import { ref } from 'vue'

import { api } from '../api'
import { go } from '../route'

const busy = ref(false)
const failed = ref(false)

async function startDemo() {
  busy.value = true
  failed.value = false
  const listId = `demo-${crypto.randomUUID().slice(0, 8)}`
  try {
    await api.seed(listId)
    go(`#/l/${listId}/family`)
  } catch {
    failed.value = true
  } finally {
    busy.value = false
  }
}
</script>

<template>
  <main class="page">
    <h1>One thing at a time</h1>
    <p>The family writes the day. You see the next thing. Tap a card when it's done.</p>
    <button class="big-button" :disabled="busy" @click="startDemo">{{ busy ? 'Setting up…' : 'Start a demo day' }}</button>
    <p v-if="failed" class="muted">The Worker isn't answering. Is <code>npm run dev</code> running?</p>
  </main>
</template>

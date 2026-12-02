<script setup lang="ts">
import { route } from './route'
import FamilyView from './views/FamilyView.vue'
import HomeView from './views/HomeView.vue'
import PersonView from './views/PersonView.vue'
import TapView from './views/TapView.vue'
</script>

<template>
  <HomeView v-if="route.name === 'home'" />
  <PersonView v-else-if="route.name === 'person'" :key="route.listId" :list-id="route.listId" />
  <FamilyView v-else-if="route.name === 'family'" :key="route.listId" :list-id="route.listId" />
  <TapView v-else :key="`${route.listId}-${route.card}-${Date.now()}`" :list-id="route.listId" :card="route.card" />
</template>

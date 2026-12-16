<script setup>
import { CalendarDays } from 'lucide-vue-next'
import { formatFullDate, todayISO } from '../utils/format'

defineProps({ title: { type: String, default: 'دفتر من' }, subtitle: { type: String, default: '' }, showDate: { type: Boolean, default: false } })
</script>

<template>
  <header class="page-header">
    <div>
      <h1 class="page-title">{{ title }}</h1>
      <p v-if="subtitle" class="page-subtitle">{{ subtitle }}</p>
      <div v-if="showDate" class="date-line"><CalendarDays :size="15" /> {{ formatFullDate(todayISO()) }}</div>
    </div>
    <div class="brand-mark" aria-label="دفتر من"><span></span><span></span><span></span></div>
  </header>
</template>

<style scoped>
.brand-mark { width:46px; height:46px; border-radius:16px; background:var(--primary-light); display:flex; align-items:center; justify-content:center; gap:3px; flex-shrink:0; transform:rotate(0deg); }
.brand-mark span { width:5px; height:23px; border-radius:5px; background:var(--primary); opacity:.95; }
.brand-mark span:nth-child(2) { height:29px; opacity:.72; }
.brand-mark span:nth-child(3) { height:17px; opacity:.5; }
.date-line { display:flex; align-items:center; gap:6px; color:var(--text-secondary); font-size:.8rem; margin-top:7px; }
</style>

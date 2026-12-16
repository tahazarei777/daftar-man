<script setup>
import { ArrowDownLeft, ArrowUpLeft } from 'lucide-vue-next'
import { formatMoney } from '../utils/format'
defineProps({ title: String, amount: Number, type: { type: String, default: 'positive' }, hint: String })
</script>

<template>
  <article class="summary-card" :class="type">
    <div class="summary-top">
      <span>{{ title }}</span>
      <span class="summary-icon"><ArrowDownLeft v-if="type === 'positive'" :size="19" /><ArrowUpLeft v-else :size="19" /></span>
    </div>
    <div class="summary-amount amount">{{ formatMoney(amount) }} <small>تومان</small></div>
    <p v-if="hint" class="summary-hint">{{ hint }}</p>
  </article>
</template>

<style scoped>
.summary-card { min-width:0; border-radius:22px; padding:17px 17px 16px; background:var(--surface); border:1px solid var(--border); box-shadow:var(--shadow); }
.summary-card.positive { background:var(--primary); border-color:var(--primary); color:white; }
.summary-card.negative { background:var(--surface); color:var(--text-primary); }
.summary-top { display:flex; justify-content:space-between; align-items:center; font-size:.88rem; font-weight:600; }
.summary-icon { width:34px; height:34px; border-radius:12px; display:grid; place-items:center; background:rgba(255,255,255,.18); }
.negative .summary-icon { color:var(--danger); background:#fff0f0; }
.summary-amount { margin-top:14px; font-size:1.55rem; font-weight:800; letter-spacing:-.04em; line-height:1.3; white-space:nowrap; }
.summary-amount small { font-size:.7rem; font-weight:500; opacity:.78; }
.summary-hint { margin:7px 0 0; font-size:.74rem; opacity:.75; }
</style>

<script setup>
import { CalendarDays, ChevronLeft } from 'lucide-vue-next'
import { computed } from 'vue'
import { formatDate, formatMoney, recordKindLabel, recordStatus, statusTone } from '../utils/format'
const props = defineProps({ record:Object, person:Object })
const emit = defineEmits(['click'])
const balance = computed(() => Math.max(0, props.record.amount - props.record.paidAmount))
</script>

<template>
  <button class="record-card surface-card" @click="emit('click')">
    <span class="record-icon" :class="record.kind"><span v-if="record.kind==='receivable'">+</span><span v-else-if="record.kind==='payable'">−</span><span v-else>✓</span></span>
    <span class="record-main">
      <strong>{{ person?.name || record.personName || 'شخص بایگانی‌شده' }}</strong>
      <small>{{ recordKindLabel(record.kind) }} <span>•</span> {{ formatDate(record.date) }}</small>
      <small v-if="record.dueDate" class="due"><CalendarDays :size="12" /> سررسید {{ formatDate(record.dueDate) }}</small>
    </span>
    <span class="record-side">
      <b class="amount">{{ formatMoney(record.amount) }}</b>
      <small>تومان</small>
      <span class="pill" :class="statusTone(record)">{{ recordStatus(record) }}</span>
      <ChevronLeft class="chevron" :size="17" />
    </span>
  </button>
</template>

<style scoped>
.record-card { width:100%; display:flex; align-items:center; gap:12px; padding:14px; text-align:right; color:var(--text-primary); }
.record-icon { width:43px; height:43px; flex:0 0 43px; border-radius:15px; display:grid; place-items:center; font-size:1.35rem; font-weight:700; background:var(--primary-light); color:var(--primary); }
.record-icon.payable { background:#fff0f0; color:var(--danger); }
.record-icon.check { background:#fff4df; color:#b67a23; font-size:1rem; }
.record-main { flex:1; min-width:0; display:flex; flex-direction:column; }
.record-main strong { font-size:.9rem; }
.record-main small { color:var(--text-secondary); font-size:.72rem; display:flex; align-items:center; gap:5px; }
.record-main .due { color:#b67a23; }
.record-side { min-width:100px; display:flex; flex-direction:column; align-items:flex-end; gap:1px; }
.record-side b { font-size:.9rem; }
.record-side small { font-size:.64rem; color:var(--text-secondary); }
.record-side .pill { font-size:.64rem; margin-top:5px; padding:2px 7px; }
.chevron { color:var(--text-secondary); margin-top:2px; }
</style>

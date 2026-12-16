<script setup>
import { CalendarClock, AlertCircle, ChevronLeft } from 'lucide-vue-next'
import { computed } from 'vue'
import { formatDate, formatMoney, isNearDue, daysUntil, recordStatus, statusTone } from '../utils/format'
const props = defineProps({ record:Object, person:Object })
const emit = defineEmits(['click'])
const warning = computed(() => isNearDue(props.record))
const dueText = computed(() => {
  const days = daysUntil(props.record.dueDate)
  if (days === 0) return 'سررسید امروز'
  if (days === 1) return 'سررسید فردا'
  if (days > 1) return `${new Intl.NumberFormat('fa-IR').format(days)} روز مانده`
  return formatDate(props.record.dueDate)
})
</script>

<template>
  <button class="check-card surface-card" :class="{ warning }" @click="emit('click')">
    <span class="check-icon"><AlertCircle v-if="warning" :size="21" /><CalendarClock v-else :size="21" /></span>
    <span class="check-main">
      <strong>{{ person?.name || 'شخص حذف شده' }}</strong>
      <small>{{ formatDate(record.dueDate) }} <span>•</span> {{ record.checkNumber ? `شماره ${record.checkNumber}` : 'بدون شماره' }}</small>
      <em>{{ dueText }}</em>
    </span>
    <span class="check-side">
      <b class="amount">{{ formatMoney(record.amount) }}</b>
      <small>تومان</small>
      <span class="pill" :class="statusTone(record)">{{ recordStatus(record) }}</span>
      <ChevronLeft :size="17" />
    </span>
  </button>
</template>

<style scoped>
.check-card { width:100%; display:flex; gap:11px; align-items:center; text-align:right; padding:13px; color:var(--text-primary); }
.check-card.warning { border-color:#eed6a9; background:color-mix(in srgb, #fff8eb 65%, var(--surface)); }
.check-icon { width:42px; height:42px; flex:0 0 42px; display:grid; place-items:center; border-radius:14px; background:var(--primary-light); color:var(--primary); }
.warning .check-icon { background:#ffedc9; color:#a66a13; }
.check-main { flex:1; min-width:0; display:flex; flex-direction:column; }
.check-main strong { font-size:.88rem; }
.check-main small { color:var(--text-secondary); font-size:.7rem; }
.check-main em { font-style:normal; color:#a66a13; font-size:.72rem; font-weight:600; }
.check-side { min-width:92px; display:flex; align-items:flex-end; flex-direction:column; gap:1px; }
.check-side b { font-size:.88rem; }
.check-side small { color:var(--text-secondary); font-size:.63rem; }
.check-side .pill { font-size:.63rem; padding:2px 7px; margin-top:3px; }
.check-side svg:last-child { color:var(--text-secondary); }
</style>

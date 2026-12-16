<script setup>
import { ChevronLeft, Phone } from 'lucide-vue-next'
import { computed } from 'vue'
import { formatMoney } from '../utils/format'
const props = defineProps({ person: { type:Object, required:true }, records: { type:Array, default: () => [] } })
const emit = defineEmits(['click'])
const summary = computed(() => {
  const own = props.records.filter(r => r.personId === props.person.id)
  const receivable = own.filter(r => r.kind === 'receivable').reduce((s,r) => s + Math.max(0, r.amount-r.paidAmount), 0)
  const payable = own.filter(r => r.kind === 'payable').reduce((s,r) => s + Math.max(0, r.amount-r.paidAmount), 0)
  if (receivable > payable) return { amount: receivable-payable, label:'این شخص به من بدهکار است.', tone:'positive' }
  if (payable > receivable) return { amount: payable-receivable, label:'من به این شخص بدهکارم.', tone:'negative' }
  return { amount:0, label:'حساب تسویه شده است.', tone:'settled' }
})
const initial = computed(() => props.person.name?.trim()?.[0] || '؟')
</script>

<template>
  <button class="person-card surface-card" @click="emit('click')">
    <span class="avatar">{{ initial }}</span>
    <span class="person-main">
      <strong>{{ person.name }}</strong>
      <small v-if="person.phone"><Phone :size="12" /> {{ person.phone }}</small>
      <small v-else>شماره تماس ثبت نشده</small>
      <em :class="summary.tone">{{ summary.label }}</em>
    </span>
    <span class="person-side"><b class="amount">{{ formatMoney(summary.amount) }}</b><small>تومان</small><ChevronLeft :size="18" /></span>
  </button>
</template>

<style scoped>
.person-card { width:100%; display:flex; align-items:center; gap:12px; border:1px solid var(--border); padding:14px; text-align:right; color:var(--text-primary); }
.avatar { width:48px; height:48px; flex:0 0 48px; display:grid; place-items:center; border-radius:17px; background:var(--primary-light); color:var(--primary); font-size:1.15rem; font-weight:700; }
.person-main { min-width:0; flex:1; display:flex; flex-direction:column; align-items:flex-start; }
.person-main strong { font-size:.96rem; }
.person-main small { display:flex; align-items:center; gap:4px; color:var(--text-secondary); font-size:.72rem; margin-top:2px; }
.person-main em { font-style:normal; font-size:.72rem; margin-top:5px; }
.person-main em.positive { color:var(--success); }
.person-main em.negative { color:var(--danger); }
.person-main em.settled { color:var(--text-secondary); }
.person-side { display:flex; flex-direction:column; align-items:flex-end; gap:0; color:var(--text-secondary); }
.person-side b { color:var(--text-primary); font-size:.9rem; }
.person-side small { font-size:.65rem; }
.person-side svg { margin-top:3px; }
</style>

<script setup>
import { computed, inject, watchEffect } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ArrowRight, Pencil, Phone, Plus, Wallet, HandCoins } from 'lucide-vue-next'
import { usePeopleStore } from '../stores/people'
import { useRecordsStore } from '../stores/records'
import AppHeader from '../components/AppHeader.vue'
import RecordCard from '../components/RecordCard.vue'
import CheckCard from '../components/CheckCard.vue'
import EmptyState from '../components/EmptyState.vue'
import { formatMoney } from '../utils/format'

const route = useRoute()
const router = useRouter()
const peopleStore = usePeopleStore()
const recordsStore = useRecordsStore()
const openRecord = inject('openRecord')
const openRecordDetails = inject('openRecordDetails')
const openPerson = inject('openPerson')
const person = computed(() => peopleStore.getById(String(route.params.id)))
const personRecords = computed(() => recordsStore.records.filter(item => item.personId === person.value?.id).sort((a,b) => b.date.localeCompare(a.date)))
const receivable = computed(() => personRecords.value.filter(r=>r.kind==='receivable' && !r.isCancelled).reduce((s,r)=>s+Math.max(0,r.amount-r.paidAmount),0))
const payable = computed(() => personRecords.value.filter(r=>r.kind==='payable' && !r.isCancelled).reduce((s,r)=>s+Math.max(0,r.amount-r.paidAmount),0))
const checks = computed(() => personRecords.value.filter(r=>r.kind==='check'))
const balance = computed(() => receivable.value-payable.value)
watchEffect(() => { if (!person.value) router.replace('/people') })
function addForPerson() { openRecord(person.value?.id) }
</script>

<template>
  <main v-if="person" class="page-shell">
    <div class="detail-topbar"><button class="icon-button" @click="router.push('/people')"><ArrowRight :size="20" /></button><span>جزئیات شخص</span><button class="icon-button" @click="openPerson(person)"><Pencil :size="18" /></button></div>
    <section class="person-profile surface-card">
      <div class="profile-avatar">{{ person.name[0] }}</div>
      <h1>{{ person.name }}</h1>
      <p v-if="person.phone"><Phone :size="14" /> {{ person.phone }}</p>
      <p v-else class="muted">شماره تماس ثبت نشده</p>
      <p v-if="person.note" class="profile-note">{{ person.note }}</p>
    </section>
    <section class="person-summary-grid">
      <div class="mini-summary"><HandCoins :size="19" color="var(--success)" /><small>طلب من از این شخص</small><strong>{{ formatMoney(receivable) }} <small>تومان</small></strong></div>
      <div class="mini-summary"><Wallet :size="19" color="var(--danger)" /><small>بدهی من به این شخص</small><strong>{{ formatMoney(payable) }} <small>تومان</small></strong></div>
    </section>
    <section class="balance-card surface-card">
      <span>مانده حساب</span><strong :class="{positive:balance>0,negative:balance<0}" class="amount">{{ formatMoney(Math.abs(balance)) }} تومان</strong><small>{{ balance>0 ? 'این شخص به شما بدهکار است.' : balance<0 ? 'شما به این شخص بدهکار هستید.' : 'حساب تسویه شده است.' }}</small>
    </section>
    <button class="primary-button add-record-button" @click="addForPerson"><Plus :size="20" /> ثبت مورد جدید برای این شخص</button>
    <div class="section-heading"><h2>چک‌های مرتبط</h2><span class="muted small-count">{{ new Intl.NumberFormat('fa-IR').format(checks.length) }} مورد</span></div>
    <section v-if="checks.length" class="stack-list"><CheckCard v-for="check in checks" :key="check.id" :record="check" :person="person" @click="openRecordDetails(check)" /></section>
    <EmptyState v-else title="چکی ثبت نشده" description="چک‌های این شخص در این بخش نمایش داده می‌شوند." />
    <div class="section-heading"><h2>تاریخچه فعالیت‌ها</h2><span class="muted small-count">{{ new Intl.NumberFormat('fa-IR').format(personRecords.length) }} مورد</span></div>
    <section v-if="personRecords.length" class="stack-list"><RecordCard v-for="record in personRecords" :key="record.id" :record="record" :person="person" @click="openRecordDetails(record)" /></section>
    <EmptyState v-else title="هنوز فعالیتی ثبت نشده" description="اولین طلب، بدهی یا چک را ثبت کنید." />
  </main>
</template>

<style scoped>
.detail-topbar { display:flex; align-items:center; justify-content:space-between; margin:2px 0 18px; color:var(--text-secondary); font-size:.9rem; font-weight:600; }
.person-profile { text-align:center; padding:21px 18px 19px; }
.profile-avatar { width:64px; height:64px; border-radius:22px; background:var(--primary-light); color:var(--primary); display:grid; place-items:center; font-size:1.5rem; font-weight:700; margin:auto; }
.person-profile h1 { font-size:1.2rem; margin:8px 0 2px; }
.person-profile p { display:flex; justify-content:center; align-items:center; gap:5px; color:var(--text-secondary); font-size:.82rem; margin:0; }
.person-profile .profile-note { display:block; margin-top:7px; font-size:.76rem; }
.person-summary-grid { display:grid; grid-template-columns:1fr 1fr; gap:10px; margin-top:12px; }
.mini-summary { background:var(--surface); border:1px solid var(--border); border-radius:17px; padding:13px; display:flex; flex-direction:column; gap:4px; }
.mini-summary small { color:var(--text-secondary); font-size:.72rem; }
.mini-summary strong { font-size:.94rem; white-space:nowrap; }
.mini-summary strong small { font-size:.65rem; }
.balance-card { display:flex; align-items:center; justify-content:space-between; gap:8px; padding:15px; margin-top:10px; flex-wrap:wrap; }
.balance-card span { font-size:.85rem; }
.balance-card strong { font-size:1rem; }
.balance-card small { width:100%; font-size:.72rem; color:var(--text-secondary); }
.balance-card .positive { color:var(--success); }
.balance-card .negative { color:var(--danger); }
.add-record-button { width:100%; margin-top:14px; }
.stack-list { display:flex; flex-direction:column; gap:9px; }
.small-count { font-size:.76rem; }
</style>

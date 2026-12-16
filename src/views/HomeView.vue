<script setup>
import { computed, inject } from 'vue'
import { Plus, ArrowLeft, Sparkles } from 'lucide-vue-next'
import { useRecordsStore } from '../stores/records'
import { usePeopleStore } from '../stores/people'
import AppHeader from '../components/AppHeader.vue'
import SummaryCard from '../components/SummaryCard.vue'
import CheckCard from '../components/CheckCard.vue'
import RecordCard from '../components/RecordCard.vue'
import EmptyState from '../components/EmptyState.vue'
import { formatDate, isNearDue } from '../utils/format'
import { API_ENABLED } from '../services/api'
import { useRouter } from 'vue-router'

const recordsStore = useRecordsStore()
const peopleStore = usePeopleStore()
const openRecord = inject('openRecord')
const openDetails = inject('openRecordDetails')
const router = useRouter()
const nearChecks = computed(() => recordsStore.checks.filter(r => r.checkStatus === 'pending' && isNearDue(r)).sort((a,b) => a.dueDate.localeCompare(b.dueDate)).slice(0,3))
const recent = computed(() => API_ENABLED ? recordsStore.activities : [...recordsStore.records].sort((a,b) => b.date.localeCompare(a.date)).slice(0,4))
const totalReceivable = computed(() => recordsStore.totalReceivable)
const totalPayable = computed(() => recordsStore.totalPayable)
function person(id) { return peopleStore.getById(id) }
</script>

<template>
  <main class="page-shell">
    <AppHeader title="دفتر من" subtitle="سلام، روز خوبی داشته باشید" :show-date="true" />

    <section class="summary-grid">
      <SummaryCard title="مجموع طلب‌های من" :amount="totalReceivable" type="positive" hint="مبلغی که باید دریافت کنم" />
      <SummaryCard title="مجموع بدهی‌های من" :amount="totalPayable" type="negative" hint="مبلغی که باید پرداخت کنم" />
    </section>

    <div class="section-heading">
      <div><h2>چک‌های نزدیک به سررسید</h2><p class="muted" style="font-size:.75rem;margin:2px 0 0">چک‌هایی که باید به آن‌ها توجه کنید</p></div>
      <button class="section-link" @click="router.push({path:'/history',query:{type:'check'}})">مشاهده همه <ArrowLeft :size="14" style="vertical-align:middle" /></button>
    </div>
    <section v-if="nearChecks.length" class="stack-list">
      <CheckCard v-for="check in nearChecks" :key="check.id" :record="check" :person="person(check.personId)" @click="openDetails(check)" />
    </section>
    <EmptyState v-else title="چک نزدیکی ندارید" description="چک‌های ثبت‌شده در این بخش نمایش داده می‌شوند." />

    <button class="primary-button main-add-button" @click="openRecord()"><Plus :size="22" /> ثبت مورد جدید</button>

    <div class="section-heading recent-heading"><div><h2>آخرین تغییرات</h2><p class="muted" style="font-size:.75rem;margin:2px 0 0">آخرین موارد ثبت‌شده در دفتر شما</p></div><Sparkles :size="20" color="var(--primary)" /></div>
    <section v-if="recent.length" class="stack-list">
      <template v-if="API_ENABLED">
        <article v-for="activity in recent" :key="activity.id" class="activity-card surface-card">
          <span class="activity-mark"><Sparkles :size="17" /></span>
          <div class="activity-copy">
            <strong>{{ activity.personName || 'دفتر من' }}</strong>
            <p>{{ activity.description }}</p>
            <small>{{ formatDate(String(activity.date || '').slice(0,10)) }}</small>
          </div>
        </article>
      </template>
      <RecordCard v-else v-for="record in recent" :key="record.id" :record="record" :person="person(record.personId)" @click="openDetails(record)" />
    </section>
    <EmptyState v-else title="هنوز فعالیتی ندارید" description="با ثبت اولین مورد، تغییرات شما اینجا دیده می‌شود." />
  </main>
</template>

<style scoped>
.summary-grid { display:grid; grid-template-columns:1fr 1fr; gap:10px; }
.stack-list { display:flex; flex-direction:column; gap:9px; }
.activity-card { display:flex; align-items:flex-start; gap:11px; padding:13px; }
.activity-mark { width:34px; height:34px; flex:none; border-radius:11px; display:grid; place-items:center; background:var(--primary-light); color:var(--primary); }
.activity-copy { min-width:0; flex:1; }
.activity-copy strong { display:block; font-size:.84rem; }
.activity-copy p { margin:2px 0 3px; color:var(--text-secondary); font-size:.78rem; }
.activity-copy small { color:var(--text-secondary); font-size:.68rem; }
.main-add-button { width:100%; min-height:62px; border-radius:18px; margin-top:21px; font-size:1.04rem; }
.recent-heading { margin-top:28px; }
@media (max-width:360px) { .summary-grid { gap:7px; } }
</style>

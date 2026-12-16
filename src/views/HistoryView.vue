<script setup>
import { computed, inject, ref, watch } from 'vue'
import { Search } from 'lucide-vue-next'
import { useRoute, useRouter } from 'vue-router'
import { usePeopleStore } from '../stores/people'
import { useRecordsStore } from '../stores/records'
import AppHeader from '../components/AppHeader.vue'
import RecordCard from '../components/RecordCard.vue'
import EmptyState from '../components/EmptyState.vue'

const route = useRoute()
const router = useRouter()
const peopleStore = usePeopleStore()
const recordsStore = useRecordsStore()
const openDetails = inject('openRecordDetails')
const search = ref('')
const activeTab = ref('all')
const tabs = [
  { id:'all', label:'همه' },
  { id:'receivable', label:'طلب‌ها' },
  { id:'payable', label:'بدهی‌ها' },
  { id:'check', label:'چک‌ها' },
]
watch(() => route.query.type, (type) => { activeTab.value = ['receivable','payable','check'].includes(type) ? type : 'all' }, { immediate:true })
const filteredRecords = computed(() => [...recordsStore.records]
  .filter(record => activeTab.value === 'all' || record.kind === activeTab.value)
  .filter(record => (peopleStore.getById(record.personId)?.name || record.personName || '').includes(search.value.trim()))
  .sort((a,b) => b.date.localeCompare(a.date)))
function changeTab(tab) {
  activeTab.value = tab
  router.replace({ path:'/history', query:tab === 'all' ? {} : { type:tab } })
}
function person(id) { return peopleStore.getById(id) }
</script>

<template>
  <main class="page-shell">
    <AppHeader title="سوابق" subtitle="همه موارد ثبت‌شده در دفتر شما" />
    <div class="filter-tabs" role="tablist">
      <button v-for="tab in tabs" :key="tab.id" class="filter-tab" :class="{active:activeTab===tab.id}" @click="changeTab(tab.id)">{{ tab.label }}</button>
    </div>
    <div class="search-wrap"><Search :size="19" /><input v-model="search" class="field-input" placeholder="جست‌وجو بر اساس نام شخص..." /></div>
    <div class="result-line"><span>{{ tabs.find(t=>t.id===activeTab)?.label }}</span><span class="muted">{{ new Intl.NumberFormat('fa-IR').format(filteredRecords.length) }} مورد</span></div>
    <section v-if="filteredRecords.length" class="records-list">
      <RecordCard v-for="record in filteredRecords" :key="record.id" :record="record" :person="person(record.personId)" @click="openDetails(record)" />
    </section>
    <EmptyState v-else :title="search ? 'نتیجه‌ای پیدا نشد' : 'موردی برای نمایش نیست'" :description="search ? 'نام شخص را کوتاه‌تر یا به شکل دیگری جست‌وجو کنید.' : 'موارد ثبت‌شده در این بخش قرار می‌گیرند.'" />
  </main>
</template>

<style scoped>
.filter-tabs { display:grid; grid-template-columns:repeat(4,1fr); gap:5px; background:var(--surface); border:1px solid var(--border); padding:5px; border-radius:16px; margin-bottom:15px; }
.filter-tab { min-height:43px; background:transparent; color:var(--text-secondary); border:0; border-radius:12px; font-size:.8rem; font-weight:600; }
.filter-tab.active { background:var(--primary); color:white; box-shadow:0 4px 10px color-mix(in srgb,var(--primary) 22%,transparent); }
.result-line { display:flex; justify-content:space-between; margin:4px 3px 12px; font-size:.78rem; color:var(--text-primary); font-weight:600; }
.records-list { display:flex; flex-direction:column; gap:9px; }
</style>

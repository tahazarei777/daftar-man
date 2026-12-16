<script setup>
import { computed, inject, ref } from 'vue'
import { Plus, Search } from 'lucide-vue-next'
import { useRouter } from 'vue-router'
import { usePeopleStore } from '../stores/people'
import { useRecordsStore } from '../stores/records'
import AppHeader from '../components/AppHeader.vue'
import PersonCard from '../components/PersonCard.vue'
import EmptyState from '../components/EmptyState.vue'

const peopleStore = usePeopleStore()
const recordsStore = useRecordsStore()
const openPerson = inject('openPerson')
const router = useRouter()
const search = ref('')
const filteredPeople = computed(() => peopleStore.people.filter(person => person.name.includes(search.value.trim()) || person.phone.includes(search.value.trim())))
</script>

<template>
  <main class="page-shell">
    <AppHeader title="اشخاص" subtitle="افرادی که با آن‌ها حساب دارید" />
    <button class="primary-button add-person-button" @click="openPerson()"><Plus :size="20" /> افزودن شخص جدید</button>
    <div class="search-wrap"><Search :size="19" /><input v-model="search" class="field-input" placeholder="جست‌وجوی نام شخص..." /></div>
    <div class="list-meta"><span>{{ new Intl.NumberFormat('fa-IR').format(filteredPeople.length) }} شخص</span><span class="muted">برای دیدن جزئیات انتخاب کنید</span></div>
    <section v-if="filteredPeople.length" class="people-list">
      <PersonCard v-for="person in filteredPeople" :key="person.id" :person="person" :records="recordsStore.records" @click="router.push(`/people/${person.id}`)" />
    </section>
    <EmptyState v-else :title="search ? 'شخصی پیدا نشد' : 'هنوز شخصی ثبت نکرده‌اید'" :description="search ? 'نام دیگری را جست‌وجو کنید.' : 'برای شروع، اولین شخص را اضافه کنید.'" />
  </main>
</template>

<style scoped>
.add-person-button { width:100%; margin-bottom:17px; }
.list-meta { display:flex; justify-content:space-between; margin:5px 3px 12px; font-size:.78rem; color:var(--text-secondary); }
.people-list { display:flex; flex-direction:column; gap:9px; }
</style>

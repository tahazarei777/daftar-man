<script setup>
import { onMounted, provide, ref } from 'vue'
import BottomNavigation from './components/BottomNavigation.vue'
import RecordFormModal from './components/RecordFormModal.vue'
import PersonFormModal from './components/PersonFormModal.vue'
import RecordDetailsModal from './components/RecordDetailsModal.vue'
import ConfirmDialog from './components/ConfirmDialog.vue'
import { useThemeStore } from './stores/theme'
import { useRecordsStore } from './stores/records'
import { usePeopleStore } from './stores/people'
import { API_ENABLED } from './services/api'
import { migrateLegacyFinancialData } from './services/migration'

const theme = useThemeStore()
const records = useRecordsStore()
const people = usePeopleStore()
const recordFormVisible = ref(false)
const personFormVisible = ref(false)
const detailsVisible = ref(false)
const deleteConfirmVisible = ref(false)
const selectedPerson = ref(null)
const presetPersonId = ref('')
const selectedRecord = ref(null)
const recordPendingDelete = ref(null)
const toastMessage = ref('')
let toastTimer

onMounted(async () => {
  theme.apply()
  try {
    if (API_ENABLED) {
      try {
        const migrated = await migrateLegacyFinancialData()
        if (migrated) showToast('اطلاعات قبلی با حفظ نسخه پشتیبان منتقل شد.')
      } catch (migrationError) {
        showToast(migrationError?.message || 'انتقال داده‌های قبلی انجام نشد؛ نسخه قبلی حفظ شده است.')
      }
    }
    await Promise.all([people.initialize(), records.initialize()])
  } catch (error) { showToast(error?.message || 'ارتباط با دفتر حساب برقرار نشد.') }
})
function showToast(message) {
  toastMessage.value = message
  clearTimeout(toastTimer)
  toastTimer = setTimeout(() => { toastMessage.value = '' }, 2600)
}
function openRecord(personId = '') {
  presetPersonId.value = personId || ''
  selectedRecord.value = null
  recordFormVisible.value = true
}
function openPerson(person = null) {
  selectedPerson.value = person || null
  personFormVisible.value = true
}
function openRecordDetails(record) {
  selectedRecord.value = records.records.find(item => item.id === record.id) || record
  detailsVisible.value = true
}
function closeDetails() { detailsVisible.value = false; selectedRecord.value = null }
function editRecord(record) {
  closeDetails()
  selectedRecord.value = record
  presetPersonId.value = record.personId
  recordFormVisible.value = true
}
function requestDelete(record) {
  recordPendingDelete.value = record
  closeDetails()
  deleteConfirmVisible.value = true
}
function confirmDelete() {
  if (recordPendingDelete.value) {
    records.deleteRecord(recordPendingDelete.value.id).then(() => showToast('مورد لغو شد و سابقه آن حفظ شد.')).catch((error) => showToast(error?.message || 'حذف مورد انجام نشد.'))
  }
  recordPendingDelete.value = null
  deleteConfirmVisible.value = false
}
function onRecordSaved(record) {
  recordFormVisible.value = false
  showToast(record ? 'اطلاعات با موفقیت ثبت شد.' : 'اطلاعات ذخیره شد.')
}
function onPersonSaved(person) {
  records.refreshActivities()
  showToast(person ? 'اطلاعات شخص ذخیره شد.' : 'شخص ذخیره شد.')
}
provide('openRecord', openRecord)
provide('openPerson', openPerson)
provide('openRecordDetails', openRecordDetails)
</script>

<template>
  <div class="app-root">
    <RouterView />
    <BottomNavigation />
    <RecordFormModal :visible="recordFormVisible" :preset-person-id="presetPersonId" :record="selectedRecord" @close="recordFormVisible=false; selectedRecord=null" @saved="onRecordSaved" />
    <PersonFormModal :visible="personFormVisible" :person="selectedPerson" @close="personFormVisible=false; selectedPerson=null" @saved="onPersonSaved" />
    <RecordDetailsModal :visible="detailsVisible" :record="selectedRecord" :person="people.getById(selectedRecord?.personId)" @close="closeDetails" @edit="editRecord" @request-delete="requestDelete" @updated="showToast" />
    <ConfirmDialog :visible="deleteConfirmVisible" title="لغو این مورد؟" message="این مورد از فهرست فعال خارج می‌شود، اما سابقه مالی و پرداخت‌های آن برای حفظ حساب‌ها نگهداری می‌شوند. ادامه می‌دهید؟" @cancel="deleteConfirmVisible=false; recordPendingDelete=null" @confirm="confirmDelete" />
    <Transition name="toast"><div v-if="toastMessage" class="toast" role="status">{{ toastMessage }}</div></Transition>
  </div>
</template>

<style>
.app-root { min-height:100vh; }
.toast-enter-active,.toast-leave-active { transition:opacity .18s, transform .18s; }
.toast-enter-from,.toast-leave-to { opacity:0; transform:translate(-50%,8px); }
</style>

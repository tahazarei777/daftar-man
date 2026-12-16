<script setup>
import { computed, ref, watch } from 'vue'
import { X, HandCoins, Wallet, FileCheck2, UserPlus } from 'lucide-vue-next'
import { usePeopleStore } from '../stores/people'
import { useRecordsStore } from '../stores/records'
import { todayISO } from '../utils/format'

const props = defineProps({ visible:Boolean, presetPersonId:{type:String,default:''}, record:{type:Object,default:null} })
const emit = defineEmits(['close','saved','add-person'])
const peopleStore = usePeopleStore()
const recordsStore = useRecordsStore()
const kindOptions = [
  { id:'receivable', label:'طلب دارم', hint:'قرار است پولی به من پرداخت شود', icon:HandCoins },
  { id:'payable', label:'بدهکارم', hint:'من باید پولی پرداخت کنم', icon:Wallet },
  { id:'check', label:'چک دارم', hint:'یک چک با تاریخ سررسید ثبت می‌کنم', icon:FileCheck2 },
]
const kind = ref('receivable')
const personId = ref('')
const amount = ref('')
const date = ref(todayISO())
const dueDate = ref('')
const description = ref('')
const checkNumber = ref('')
const checkStatus = ref('pending')
const direction = ref('received')
const personSearch = ref('')
const quickAdd = ref(false)
const quickName = ref('')
const error = ref('')
const saving = ref(false)
const isEdit = computed(() => Boolean(props.record))
const filteredPeople = computed(() => peopleStore.people.filter(p => p.name.includes(personSearch.value.trim())))
const selectedPerson = computed(() => peopleStore.getById(personId.value))

watch(() => [props.visible, props.record, props.presetPersonId], () => {
  if (!props.visible) return
  const rec = props.record
  kind.value = rec?.kind || 'receivable'
  personId.value = rec?.personId || props.presetPersonId || ''
  amount.value = rec ? String(rec.amount) : ''
  date.value = rec?.date || todayISO()
  dueDate.value = rec?.dueDate || ''
  description.value = rec?.description || ''
  checkNumber.value = rec?.checkNumber || ''
  checkStatus.value = rec?.checkStatus || 'pending'
  direction.value = rec?.direction || 'received'
  personSearch.value = ''
  quickAdd.value = false
  quickName.value = ''
  error.value = ''
}, { immediate:true })

async function createQuickPerson() {
  if (!quickName.value.trim()) { error.value = 'نام شخص را وارد کنید.'; return }
  try {
    const person = await peopleStore.addPerson({ name:quickName.value })
    personId.value = person.id
    quickAdd.value = false
    quickName.value = ''
    error.value = ''
  } catch (err) { error.value = err?.message || 'ذخیره شخص انجام نشد.' }
}

async function submit() {
  const numericAmount = Number(String(amount.value).replace(/[٬,\s]/g, ''))
  if (!personId.value) { error.value = 'لطفاً یک شخص را انتخاب کنید.'; return }
  if (!Number.isFinite(numericAmount) || numericAmount <= 0) { error.value = 'مبلغ باید بیشتر از صفر باشد.'; return }
  if (!date.value) { error.value = 'تاریخ ثبت را انتخاب کنید.'; return }
  if (kind.value === 'check' && !dueDate.value) { error.value = 'برای چک، تاریخ سررسید را وارد کنید.'; return }
  saving.value = true
  const payload = { kind:kind.value, personId:personId.value, amount:numericAmount, date:date.value, dueDate:dueDate.value, description:description.value, checkNumber:checkNumber.value, checkStatus:checkStatus.value, direction:direction.value }
  try {
    const saved = isEdit.value ? await recordsStore.updateRecord(props.record.id, payload) : await recordsStore.addRecord(payload)
    emit('saved', saved)
    emit('close')
  } catch (err) { error.value = err?.message || 'ذخیره اطلاعات انجام نشد.' }
  finally { saving.value = false }
}
</script>

<template>
  <div v-if="visible" class="modal-backdrop" @click.self="emit('close')">
    <section class="modal-panel">
      <div class="modal-handle"></div>
      <div class="modal-title-row">
        <div><h2>{{ isEdit ? 'ویرایش مورد' : 'ثبت مورد جدید' }}</h2><p class="muted" style="font-size:.8rem;margin:3px 0 0">فقط اطلاعات ضروری را وارد کنید.</p></div>
        <button class="icon-button" @click="emit('close')" aria-label="بستن"><X :size="20" /></button>
      </div>
      <form @submit.prevent="submit">
        <div class="form-field">
          <label class="field-label">نوع مورد</label>
          <div class="kind-grid">
            <button v-for="option in kindOptions" :key="option.id" type="button" class="kind-option" :class="{selected:kind===option.id}" :disabled="isEdit" @click="kind=option.id">
              <component :is="option.icon" :size="23" />
              <strong>{{ option.label }}</strong>
              <small>{{ option.hint }}</small>
            </button>
          </div>
        </div>
        <div class="form-field">
          <div class="label-row"><label class="field-label">شخص</label><button type="button" class="text-action" @click="quickAdd=!quickAdd"><UserPlus :size="15" /> افزودن شخص جدید</button></div>
          <div v-if="quickAdd" class="quick-add-row">
            <input v-model="quickName" class="field-input" placeholder="نام و نام خانوادگی" @keydown.enter.prevent="createQuickPerson" />
            <button type="button" class="secondary-button" @click="createQuickPerson">افزودن</button>
          </div>
          <input v-model="personSearch" class="field-input person-search" placeholder="جست‌وجوی نام شخص..." />
          <div class="person-options">
            <button v-for="person in filteredPeople" :key="person.id" type="button" class="person-option" :class="{selected:personId===person.id}" @click="personId=person.id">
              <span class="mini-avatar">{{ person.name[0] }}</span><span>{{ person.name }}</span><span v-if="personId===person.id" class="radio-dot"></span>
            </button>
            <p v-if="!filteredPeople.length" class="no-options">شخصی با این نام پیدا نشد.</p>
          </div>
          <p v-if="selectedPerson" class="selected-note">انتخاب‌شده: {{ selectedPerson.name }}</p>
        </div>
        <div class="form-field">
          <label class="field-label">مبلغ (تومان)</label>
          <div class="amount-input-wrap"><input v-model="amount" class="amount-input" type="number" min="1" inputmode="numeric" placeholder="مثلاً ۵۰۰۰۰۰۰" /><span>تومان</span></div>
        </div>
        <div class="date-grid form-field">
          <div><label class="field-label">تاریخ ثبت</label><input v-model="date" class="field-input" type="date" lang="fa-IR" /></div>
          <div><label class="field-label">تاریخ سررسید <small class="muted">(اختیاری)</small></label><input v-model="dueDate" class="field-input" type="date" lang="fa-IR" /></div>
        </div>
        <template v-if="kind==='check'">
          <div class="form-field"><label class="field-label">نوع چک</label><select v-model="direction" class="field-select"><option value="received">چک دریافتی</option><option value="issued">چک پرداختی</option></select></div>
          <div class="form-field"><label class="field-label">شماره چک <small class="muted">(اختیاری)</small></label><input v-model="checkNumber" class="field-input" placeholder="شماره روی چک" /></div>
          <div class="form-field"><label class="field-label">وضعیت چک</label><select v-model="checkStatus" class="field-select"><option value="pending">در انتظار</option><option value="cashed">وصول شده</option><option value="bounced">برگشت خورده</option><option value="cancelled">لغو شده</option></select></div>
        </template>
        <div class="form-field"><label class="field-label">توضیحات <small class="muted">(اختیاری)</small></label><textarea v-model="description" class="field-textarea" placeholder="درباره این مورد چیزی بنویسید..."></textarea></div>
        <p v-if="error" class="error-text">{{ error }}</p>
        <button class="primary-button submit-button" type="submit" :disabled="saving">{{ saving ? 'در حال ذخیره...' : (isEdit ? 'ذخیره تغییرات' : 'ثبت اطلاعات') }}</button>
      </form>
    </section>
  </div>
</template>

<style scoped>
.kind-grid { display:grid; grid-template-columns:repeat(3,1fr); gap:8px; }
.kind-option { min-width:0; min-height:112px; border:1px solid var(--border); background:var(--background); color:var(--text-primary); border-radius:16px; padding:11px 6px; display:flex; flex-direction:column; align-items:center; justify-content:center; gap:4px; text-align:center; }
.kind-option svg { color:var(--text-secondary); }
.kind-option strong { font-size:.8rem; }
.kind-option small { color:var(--text-secondary); font-size:.63rem; line-height:1.45; }
.kind-option.selected { border:2px solid var(--primary); background:var(--primary-light); color:var(--primary-dark); }
.kind-option.selected svg { color:var(--primary); }
.label-row { display:flex; justify-content:space-between; align-items:center; }
.text-action { border:0; color:var(--primary); background:none; display:inline-flex; align-items:center; gap:4px; font-size:.78rem; font-weight:600; padding:4px 0; }
.quick-add-row { display:flex; gap:7px; margin-bottom:8px; }
.quick-add-row input { min-width:0; flex:1; }
.quick-add-row button { min-height:50px; padding:0 13px; }
.person-search { min-height:48px; margin-bottom:8px; }
.person-options { max-height:150px; overflow:auto; border:1px solid var(--border); border-radius:14px; padding:4px; }
.person-option { width:100%; min-height:45px; display:flex; align-items:center; gap:9px; border:0; background:transparent; color:var(--text-primary); text-align:right; padding:5px 8px; border-radius:11px; font-size:.85rem; }
.person-option.selected { background:var(--primary-light); color:var(--primary-dark); }
.mini-avatar { width:30px; height:30px; display:grid; place-items:center; border-radius:10px; background:var(--background); color:var(--primary); font-weight:700; }
.radio-dot { width:9px; height:9px; border-radius:50%; background:var(--primary); margin-right:auto; }
.no-options,.selected-note { color:var(--text-secondary); font-size:.76rem; margin:7px; }
.amount-input-wrap { min-height:64px; display:flex; align-items:center; background:var(--primary-light); border:1px solid color-mix(in srgb,var(--primary) 30%,var(--border)); border-radius:16px; padding:0 14px; }
.amount-input { min-width:0; width:100%; background:transparent; color:var(--text-primary); border:0; outline:0; font-size:1.35rem; font-weight:700; }
.amount-input-wrap span { color:var(--primary-dark); font-size:.82rem; white-space:nowrap; }
.date-grid { display:grid; grid-template-columns:1fr 1fr; gap:10px; }
.date-grid .field-input { padding-inline:8px; font-size:.82rem; }
.submit-button { width:100%; }
.error-text { color:var(--danger); font-size:.82rem; margin:0 0 10px; }
@media (max-width:380px) { .kind-option small { font-size:.58rem; } .kind-option { padding-inline:3px; } }
</style>

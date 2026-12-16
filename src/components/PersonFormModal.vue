<script setup>
import { computed, ref, watch } from 'vue'
import { X, UserRound } from 'lucide-vue-next'
import { usePeopleStore } from '../stores/people'

const props = defineProps({ visible:Boolean, person:{type:Object,default:null} })
const emit = defineEmits(['close','saved'])
const people = usePeopleStore()
const name = ref('')
const phone = ref('')
const note = ref('')
const error = ref('')
const saving = ref(false)
const isEdit = computed(() => Boolean(props.person))

watch(() => [props.visible, props.person], () => {
  if (!props.visible) return
  name.value = props.person?.name || ''
  phone.value = props.person?.phone || ''
  note.value = props.person?.note || ''
  error.value = ''
}, { immediate:true })

async function submit() {
  if (!name.value.trim()) { error.value = 'لطفاً نام شخص را وارد کنید.'; return }
  saving.value = true
  const payload = { name:name.value, phone:phone.value, note:note.value }
  try {
    const saved = isEdit.value ? await people.updatePerson(props.person.id, payload) : await people.addPerson(payload)
    emit('saved', saved)
    emit('close')
  } catch (err) { error.value = err?.message || 'ذخیره شخص انجام نشد.' }
  finally { saving.value = false }
}
</script>

<template>
  <div v-if="visible" class="modal-backdrop" @click.self="emit('close')">
    <section class="modal-panel">
      <div class="modal-handle"></div>
      <div class="modal-title-row">
        <div><h2>{{ isEdit ? 'ویرایش شخص' : 'افزودن شخص جدید' }}</h2><p class="muted" style="font-size:.8rem;margin:3px 0 0">اطلاعات را به‌آرامی وارد کنید.</p></div>
        <button class="icon-button" @click="emit('close')" aria-label="بستن"><X :size="20" /></button>
      </div>
      <form @submit.prevent="submit">
        <div class="form-field">
          <label class="field-label">نام و نام خانوادگی <span style="color:var(--danger)">*</span></label>
          <div class="input-with-icon"><UserRound :size="18" /><input v-model="name" class="field-input" placeholder="مثلاً مریم احمدی" autocomplete="name" /></div>
        </div>
        <div class="form-field">
          <label class="field-label">شماره تلفن <span class="muted">(اختیاری)</span></label>
          <input v-model="phone" class="field-input" type="tel" inputmode="tel" placeholder="مثلاً ۰۹۱۲۱۲۳۴۵۶۷" />
        </div>
        <div class="form-field">
          <label class="field-label">توضیحات <span class="muted">(اختیاری)</span></label>
          <textarea v-model="note" class="field-textarea" placeholder="یادداشتی درباره این شخص..."></textarea>
        </div>
        <p v-if="error" class="error-text">{{ error }}</p>
        <button class="primary-button submit-button" type="submit" :disabled="saving">{{ saving ? 'در حال ذخیره...' : (isEdit ? 'ذخیره تغییرات' : 'ذخیره شخص') }}</button>
      </form>
    </section>
  </div>
</template>

<style scoped>
.input-with-icon { position:relative; }
.input-with-icon svg { position:absolute; right:14px; top:18px; color:var(--text-secondary); }
.input-with-icon input { padding-right:43px; }
.submit-button { width:100%; margin-top:4px; }
.error-text { color:var(--danger); font-size:.82rem; margin:0 0 10px; }
</style>

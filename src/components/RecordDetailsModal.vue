<script setup>
import { computed, ref, watch } from 'vue'
import { X, Pencil, Trash2, WalletCards, CalendarDays, UserRound, CircleDollarSign } from 'lucide-vue-next'
import { useRecordsStore } from '../stores/records'
import { formatDate, formatFullDate, formatMoney, recordKindLabel, recordStatus, statusTone } from '../utils/format'

const props = defineProps({ visible:Boolean, record:{type:Object,default:null}, person:{type:Object,default:null} })
const emit = defineEmits(['close','edit','request-delete','updated'])
const store = useRecordsStore()
const paymentAmount = ref('')
const paymentError = ref('')
const currentRecord = computed(() => store.records.find(item => item.id === props.record?.id) || props.record)
const remaining = computed(() => Math.max(0, (currentRecord.value?.amount || 0) - (currentRecord.value?.paidAmount || 0)))

watch(() => props.visible, (visible) => { if (visible) { paymentAmount.value=''; paymentError.value='' } })
async function addPayment() {
  const amount = Number(paymentAmount.value)
  if (!Number.isFinite(amount) || amount <= 0) { paymentError.value='مبلغ پرداختی را درست وارد کنید.'; return }
  if (amount > remaining.value) { paymentError.value='مبلغ پرداختی از مانده حساب بیشتر است.'; return }
  try {
    await store.addPayment(currentRecord.value.id, amount)
    paymentAmount.value=''
    paymentError.value=''
    emit('updated', 'پرداخت با موفقیت ثبت شد.')
  } catch (err) { paymentError.value = err?.message || 'ثبت پرداخت انجام نشد.' }
}
async function changeCheckStatus(status) {
  try {
    await store.updateRecord(currentRecord.value.id, { checkStatus:status })
    emit('updated', 'وضعیت چک به‌روزرسانی شد.')
  } catch (err) { emit('updated', err?.message || 'تغییر وضعیت چک انجام نشد.') }
}
</script>

<template>
  <div v-if="visible && currentRecord" class="modal-backdrop" @click.self="emit('close')">
    <section class="modal-panel">
      <div class="modal-handle"></div>
      <div class="modal-title-row">
        <div><h2>جزئیات مورد</h2><p class="muted" style="font-size:.8rem;margin:3px 0 0">{{ person?.name || currentRecord.personName || 'شخص بایگانی‌شده' }}</p></div>
        <button class="icon-button" @click="emit('close')" aria-label="بستن"><X :size="20" /></button>
      </div>
      <div class="detail-amount-card">
        <span>{{ recordKindLabel(currentRecord.kind) }}</span>
        <strong class="amount">{{ formatMoney(currentRecord.amount) }} <small>تومان</small></strong>
        <span class="pill" :class="statusTone(currentRecord)">{{ recordStatus(currentRecord) }}</span>
      </div>
      <div class="detail-grid">
        <div class="detail-item"><UserRound :size="17" /><small>شخص مرتبط</small><strong>{{ person?.name || currentRecord.personName || '—' }}</strong></div>
        <div class="detail-item"><CircleDollarSign :size="17" /><small>مبلغ اولیه</small><strong>{{ formatMoney(currentRecord.amount) }} تومان</strong></div>
        <div class="detail-item"><WalletCards :size="17" /><small>پرداخت‌شده</small><strong>{{ formatMoney(currentRecord.paidAmount) }} تومان</strong></div>
        <div class="detail-item"><WalletCards :size="17" /><small>باقی‌مانده</small><strong>{{ formatMoney(remaining) }} تومان</strong></div>
        <div class="detail-item"><CalendarDays :size="17" /><small>تاریخ ثبت</small><strong>{{ formatFullDate(currentRecord.date) }}</strong></div>
        <div class="detail-item"><CalendarDays :size="17" /><small>تاریخ سررسید</small><strong>{{ formatFullDate(currentRecord.dueDate) }}</strong></div>
      </div>
      <div v-if="currentRecord.kind==='check' && !currentRecord.isCancelled && currentRecord.checkStatus!=='cancelled'" class="form-field check-status-field">
        <label class="field-label">وضعیت چک</label>
        <select class="field-select" :value="currentRecord.checkStatus" @change="changeCheckStatus($event.target.value)">
          <option value="pending">در انتظار</option><option value="cashed">وصول شده</option><option value="bounced">برگشت خورده</option><option value="cancelled">لغو شده</option>
        </select>
        <p v-if="currentRecord.checkNumber" class="muted" style="font-size:.78rem;margin:7px 2px 0">شماره چک: {{ currentRecord.checkNumber }}</p>
      </div>
      <div v-if="currentRecord.description" class="description-box"><small>توضیحات</small><p>{{ currentRecord.description }}</p></div>
      <div v-if="currentRecord.kind!=='check' && remaining>0 && !currentRecord.isCancelled" class="payment-box">
        <strong>ثبت پرداخت</strong>
        <p class="muted">مبلغی را که دریافت یا پرداخت کرده‌اید وارد کنید.</p>
        <div class="payment-input-row"><input v-model="paymentAmount" type="number" min="1" :max="remaining" inputmode="numeric" class="field-input" placeholder="مبلغ پرداختی" /><button class="primary-button" @click="addPayment">ثبت پرداخت</button></div>
        <p v-if="paymentError" class="error-text">{{ paymentError }}</p>
      </div>
      <div v-if="!currentRecord.isCancelled && currentRecord.checkStatus!=='cancelled'" class="detail-actions">
        <button class="secondary-button" @click="emit('edit', currentRecord)"><Pencil :size="17" /> ویرایش</button>
        <button class="danger-button" @click="emit('request-delete', currentRecord)"><Trash2 :size="17" /> حذف</button>
      </div>
    </section>
  </div>
</template>

<style scoped>
.detail-amount-card { background:var(--primary-light); color:var(--primary-dark); border-radius:20px; padding:17px; display:flex; flex-direction:column; gap:5px; margin-bottom:15px; }
.detail-amount-card>span:first-child { font-size:.84rem; font-weight:600; }
.detail-amount-card strong { font-size:1.75rem; line-height:1.3; }
.detail-amount-card strong small { font-size:.75rem; font-weight:500; }
.detail-amount-card .pill { align-self:flex-start; background:var(--surface); }
.detail-grid { display:grid; grid-template-columns:1fr 1fr; gap:8px; margin-bottom:15px; }
.detail-item { display:flex; flex-direction:column; align-items:flex-start; gap:2px; padding:11px 12px; background:var(--background); border-radius:14px; min-width:0; }
.detail-item svg { color:var(--primary); margin-bottom:2px; }
.detail-item small { color:var(--text-secondary); font-size:.7rem; }
.detail-item strong { font-size:.82rem; overflow-wrap:anywhere; }
.description-box { padding:12px 14px; border:1px solid var(--border); border-radius:14px; margin-bottom:14px; }
.description-box small { color:var(--text-secondary); font-size:.73rem; }
.description-box p { margin:4px 0 0; font-size:.86rem; white-space:pre-wrap; }
.payment-box { background:var(--background); padding:14px; border-radius:16px; margin-bottom:14px; }
.payment-box strong { font-size:.92rem; }
.payment-box p { font-size:.73rem; margin:2px 0 10px; }
.payment-input-row { display:flex; gap:8px; }
.payment-input-row input { min-width:0; flex:1; min-height:50px; }
.payment-input-row button { min-height:50px; padding:0 12px; white-space:nowrap; font-size:.82rem; }
.error-text { color:var(--danger); font-size:.77rem; margin:8px 0 0; }
.detail-actions { display:grid; grid-template-columns:1fr 1fr; gap:9px; margin-top:17px; }
.detail-actions button { min-height:50px; }
.check-status-field { margin:0 0 14px; }
</style>

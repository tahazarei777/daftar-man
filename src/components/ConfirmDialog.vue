<script setup>
import { AlertTriangle, X } from 'lucide-vue-next'
defineProps({ visible:Boolean, title:{type:String,default:'حذف اطلاعات'}, message:{type:String,default:'از انجام این کار مطمئن هستید؟'} })
const emit = defineEmits(['confirm','cancel'])
</script>
<template>
  <div v-if="visible" class="modal-backdrop" @click.self="emit('cancel')">
    <section class="confirm-panel">
      <button class="close-btn" @click="emit('cancel')"><X :size="19" /></button>
      <div class="warn-icon"><AlertTriangle :size="25" /></div>
      <h2>{{ title }}</h2>
      <p>{{ message }}</p>
      <div class="actions">
        <button class="secondary-button" @click="emit('cancel')">انصراف</button>
        <button class="danger-button" @click="emit('confirm')">بله، حذف شود</button>
      </div>
    </section>
  </div>
</template>
<style scoped>
.confirm-panel { position:relative; width:min(calc(100% - 32px),390px); margin:auto; padding:25px 22px 22px; background:var(--surface); border:1px solid var(--border); border-radius:25px; text-align:center; box-shadow:var(--shadow); }
.close-btn { position:absolute; top:14px; left:14px; border:0; background:transparent; color:var(--text-secondary); padding:5px; }
.warn-icon { width:58px; height:58px; display:grid; place-items:center; border-radius:19px; margin:4px auto 13px; color:var(--danger); background:#fff0f0; }
h2 { font-size:1.1rem; margin:0 0 6px; }
p { color:var(--text-secondary); font-size:.88rem; margin:0 0 22px; }
.actions { display:grid; grid-template-columns:1fr 1fr; gap:9px; }
</style>

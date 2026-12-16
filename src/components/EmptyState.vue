<script setup>
import { Inbox } from 'lucide-vue-next'
defineProps({ title: { type:String, default:'موردی پیدا نشد' }, description: { type:String, default:'هنوز اطلاعاتی برای نمایش وجود ندارد.' } })
</script>
<template>
  <div class="empty-state surface-card">
    <div class="empty-icon"><Inbox :size="26" /></div>
    <strong>{{ title }}</strong>
    <span>{{ description }}</span>
  </div>
</template>

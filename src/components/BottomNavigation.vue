<script setup>
import { House, Users, ClipboardList, Settings } from 'lucide-vue-next'
import { useRoute } from 'vue-router'
const route = useRoute()
const items = [
  { to: '/home', label: 'خانه', icon: House },
  { to: '/people', label: 'اشخاص', icon: Users },
  { to: '/history', label: 'سوابق', icon: ClipboardList },
  { to: '/settings', label: 'تنظیمات', icon: Settings },
]
function active(item) {
  if (item.to === '/people') return route.path.startsWith('/people')
  return route.path === item.to
}
</script>

<template>
  <nav class="bottom-nav" aria-label="ناوبری اصلی">
    <RouterLink v-for="item in items" :key="item.to" :to="item.to" class="nav-item" :class="{ active: active(item) }">
      <component :is="item.icon" :stroke-width="active(item) ? 2.5 : 1.9" />
      <span>{{ item.label }}</span>
    </RouterLink>
  </nav>
</template>

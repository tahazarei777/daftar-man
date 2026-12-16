<script setup>
import { Check, Moon, Sun, Type, Palette, Info, Download, Upload } from 'lucide-vue-next'
import AppHeader from '../components/AppHeader.vue'
import { themeOptions, useThemeStore } from '../stores/theme'
const theme = useThemeStore()
const nativeBridge = typeof window !== 'undefined' ? window.DaftarManBridge : null
const backupAvailable = Boolean(nativeBridge && typeof nativeBridge.createDatabaseBackup === 'function' && typeof nativeBridge.restoreDatabaseBackup === 'function')
function createBackup() {
  try { nativeBridge.createDatabaseBackup() } catch { window.alert('تهیه نسخه پشتیبان آغاز نشد.') }
}
function restoreBackup() {
  if (!window.confirm('اطلاعات فعلی با محتوای فایل پشتیبان جایگزین می‌شود. پیش از ادامه، از دفتر فعلی نسخه پشتیبان بگیرید. ادامه می‌دهید؟')) return
  try { nativeBridge.restoreDatabaseBackup() } catch { window.alert('بازیابی نسخه پشتیبان آغاز نشد.') }
}
const fontSizes = [
  { id:'normal', label:'معمولی', sample:'۱۵' },
  { id:'large', label:'بزرگ', sample:'۱۷' },
  { id:'xlarge', label:'خیلی بزرگ', sample:'۱۹' },
]
</script>

<template>
  <main class="page-shell">
    <AppHeader title="تنظیمات" subtitle="برنامه را مطابق سلیقه خود تنظیم کنید" />
    <section class="settings-section surface-card">
      <div class="setting-heading"><span class="setting-icon"><Palette :size="19" /></span><div><strong>رنگ برنامه</strong><small>رنگ دلخواه خود را انتخاب کنید.</small></div></div>
      <div class="color-options">
        <button v-for="option in themeOptions" :key="option.id" class="color-choice" :aria-label="option.name" :title="option.name" :style="{'--swatch':option.color}" :class="{chosen:theme.settings.color===option.id}" @click="theme.setColor(option.id)"><span><Check v-if="theme.settings.color===option.id" :size="19" /></span><small>{{ option.name }}</small></button>
      </div>
    </section>

    <section class="settings-section surface-card">
      <div class="setting-heading"><span class="setting-icon"><Sun :size="19" /></span><div><strong>حالت نمایش</strong><small>روشن یا تاریک بودن محیط برنامه</small></div></div>
      <div class="mode-options">
        <button class="mode-choice" :class="{chosen:theme.settings.mode==='light'}" @click="theme.setMode('light')"><Sun :size="19" /> روشن <Check v-if="theme.settings.mode==='light'" :size="17" class="selected-check" /></button>
        <button class="mode-choice" :class="{chosen:theme.settings.mode==='dark'}" @click="theme.setMode('dark')"><Moon :size="19" /> تاریک <Check v-if="theme.settings.mode==='dark'" :size="17" class="selected-check" /></button>
      </div>
    </section>

    <section class="settings-section surface-card">
      <div class="setting-heading"><span class="setting-icon"><Type :size="19" /></span><div><strong>اندازه نوشته‌ها</strong><small>برای خوانایی بهتر، اندازه دلخواه را انتخاب کنید.</small></div></div>
      <div class="font-options">
        <button v-for="size in fontSizes" :key="size.id" class="font-choice" :class="{chosen:theme.settings.fontSize===size.id}" @click="theme.setFontSize(size.id)"><span :class="`sample-${size.id}`">{{ size.sample }}</span><small>{{ size.label }}</small><Check v-if="theme.settings.fontSize===size.id" :size="16" /></button>
      </div>
    </section>


    <section v-if="backupAvailable" class="settings-section surface-card">
      <div class="setting-heading"><span class="setting-icon"><Download :size="19" /></span><div><strong>پشتیبان‌گیری و بازیابی</strong><small>یک نسخه از اطلاعات این دستگاه ذخیره یا بازیابی کنید.</small></div></div>
      <div class="backup-actions">
        <button class="mode-choice" @click="createBackup"><Download :size="18" /> ذخیره نسخه پشتیبان</button>
        <button class="mode-choice" @click="restoreBackup"><Upload :size="18" /> بازیابی نسخه پشتیبان</button>
      </div>
      <p class="about-note">فایل پشتیبان شامل اطلاعات SQLite است. هنگام بازیابی، فایل بررسی می‌شود و نسخه قبلی دیتابیس نیز به‌عنوان پشتیبان نگهداری می‌شود.</p>
    </section>

    <section class="settings-section about-card surface-card">
      <div class="setting-heading"><span class="setting-icon"><Info :size="19" /></span><div><strong>اطلاعات برنامه</strong><small>دفتر شخصی و خانوادگی</small></div></div>
      <div class="about-row"><span>نام برنامه</span><strong>دفتر من</strong></div>
      <div class="about-row"><span>نسخه</span><strong>۱.۰.۰</strong></div>
      <p class="about-note">حساب‌ها در پایگاه داده محلی همین دستگاه نگهداری می‌شوند.</p>
    </section>
  </main>
</template>

<style scoped>
.settings-section { padding:17px; margin-bottom:13px; }
.setting-heading { display:flex; align-items:center; gap:11px; margin-bottom:16px; }
.setting-icon { width:40px; height:40px; border-radius:14px; display:grid; place-items:center; color:var(--primary); background:var(--primary-light); }
.setting-heading div { display:flex; flex-direction:column; }
.setting-heading strong { font-size:.95rem; }
.setting-heading small { color:var(--text-secondary); font-size:.74rem; margin-top:1px; }
.color-options { display:grid; grid-template-columns:repeat(6,1fr); gap:7px; }
.color-choice { background:transparent; border:0; padding:2px; display:flex; flex-direction:column; align-items:center; gap:6px; color:var(--text-secondary); font-size:.68rem; }
.color-choice>span { width:35px; height:35px; border-radius:50%; display:grid; place-items:center; color:white; background:var(--swatch); border:3px solid var(--surface); outline:2px solid transparent; }
.color-choice.chosen>span { outline-color:var(--swatch); }
.mode-options { display:grid; grid-template-columns:1fr 1fr; gap:9px; }
.mode-choice { position:relative; min-height:54px; display:flex; align-items:center; justify-content:center; gap:8px; border:1px solid var(--border); border-radius:15px; background:var(--background); color:var(--text-secondary); font-weight:600; }
.mode-choice.chosen { border:2px solid var(--primary); color:var(--primary); background:var(--primary-light); }
.selected-check { position:absolute; left:10px; }
.font-options { display:grid; grid-template-columns:repeat(3,1fr); gap:8px; }
.font-choice { position:relative; min-height:79px; display:flex; flex-direction:column; justify-content:center; align-items:center; gap:3px; border:1px solid var(--border); border-radius:14px; background:var(--background); color:var(--text-secondary); }
.font-choice.chosen { border:2px solid var(--primary); color:var(--primary); background:var(--primary-light); }
.font-choice>span { font-weight:700; font-size:1.05rem; }
.font-choice .sample-large { font-size:1.25rem; }
.font-choice .sample-xlarge { font-size:1.45rem; }
.font-choice small { font-size:.72rem; }
.font-choice svg { position:absolute; top:7px; left:7px; }
.backup-actions { display:grid; grid-template-columns:1fr 1fr; gap:9px; }
.backup-actions button { min-height:56px; padding:8px; font-size:.8rem; }
.about-card { padding-bottom:13px; }
.about-row { display:flex; justify-content:space-between; padding:9px 2px; border-top:1px solid var(--border); font-size:.83rem; }
.about-row span { color:var(--text-secondary); }
.about-note { color:var(--text-secondary); background:var(--background); padding:10px 12px; border-radius:12px; font-size:.72rem; margin:8px 0 0; }
</style>

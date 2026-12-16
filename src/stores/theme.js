import { defineStore } from 'pinia'

const defaultSettings = { color: 'green', mode: 'light', fontSize: 'normal' }
function readSettings() {
  try { return { ...defaultSettings, ...(JSON.parse(localStorage.getItem('mother-ledger-theme') || '{}')) } }
  catch { return { ...defaultSettings } }
}

export const themeOptions = [
  { id: 'green', name: 'سبز', color: '#2f806b' },
  { id: 'blue', name: 'آبی', color: '#3975bd' },
  { id: 'purple', name: 'بنفش', color: '#8060b2' },
  { id: 'teal', name: 'فیروزه‌ای', color: '#2b8c91' },
  { id: 'pink', name: 'صورتی', color: '#c45f86' },
  { id: 'orange', name: 'نارنجی', color: '#c57b36' },
]

export const useThemeStore = defineStore('theme', {
  state: () => ({ settings: readSettings() }),
  actions: {
    apply() {
      const root = document.documentElement
      root.dataset.theme = this.settings.color
      root.dataset.mode = this.settings.mode
      root.style.setProperty('--font-scale', this.settings.fontSize === 'large' ? '1.08' : this.settings.fontSize === 'xlarge' ? '1.16' : '1')
      localStorage.setItem('mother-ledger-theme', JSON.stringify(this.settings))
    },
    setColor(color) { this.settings.color = color; this.apply() },
    setMode(mode) { this.settings.mode = mode; this.apply() },
    setFontSize(size) { this.settings.fontSize = size; this.apply() },
  },
})

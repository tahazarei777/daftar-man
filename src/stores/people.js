import { defineStore } from 'pinia'
import { mockPeople } from '../data/mockData'
import { API_ENABLED, apiRequest, toPersonModel } from '../services/api'

function readPeople() {
  if (API_ENABLED) return []
  try {
    const saved = localStorage.getItem('mother-ledger-people')
    return saved ? JSON.parse(saved) : structuredClone(mockPeople)
  } catch {
    return structuredClone(mockPeople)
  }
}

export const usePeopleStore = defineStore('people', {
  state: () => ({ people: readPeople(), initialized: false }),
  getters: {
    getById: (state) => (id) => state.people.find((person) => String(person.id) === String(id)),
  },
  actions: {
    persist() {
      if (!API_ENABLED) localStorage.setItem('mother-ledger-people', JSON.stringify(this.people))
    },
    async initialize() {
      if (this.initialized) return
      if (API_ENABLED) {
        const rows = await apiRequest('/people')
        this.people = rows.map(toPersonModel)
      }
      this.initialized = true
    },
    async addPerson(payload) {
      let person
      if (API_ENABLED) {
        person = toPersonModel(await apiRequest('/people', {
          method: 'POST', body: JSON.stringify({ name: payload.name, phone: payload.phone || null, note: payload.note || null }),
        }))
      } else {
        person = { id: `p${Date.now()}`, name: payload.name.trim(), phone: payload.phone?.trim() || '', note: payload.note?.trim() || '' }
      }
      this.people.unshift(person)
      this.persist()
      return person
    },
    async updatePerson(id, payload) {
      const index = this.people.findIndex((person) => String(person.id) === String(id))
      if (index < 0) return null
      let person
      if (API_ENABLED) {
        person = toPersonModel(await apiRequest(`/people/${encodeURIComponent(id)}`, {
          method: 'PUT', body: JSON.stringify({ name: payload.name, phone: payload.phone || null, note: payload.note || null }),
        }))
      } else {
        person = { ...this.people[index], name: payload.name.trim(), phone: payload.phone?.trim() || '', note: payload.note?.trim() || '' }
      }
      this.people[index] = person
      this.persist()
      return person
    },
    async deletePerson(id) {
      if (API_ENABLED) await apiRequest(`/people/${encodeURIComponent(id)}`, { method: 'DELETE' })
      this.people = this.people.filter((person) => String(person.id) !== String(id))
      this.persist()
    },
  },
})

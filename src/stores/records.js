import { defineStore } from 'pinia'
import { mockRecords } from '../data/mockData'
import { API_ENABLED, apiRequest, toRecordModel } from '../services/api'
import { todayISO } from '../utils/format'

function readRecords() {
  if (API_ENABLED) return []
  try {
    const saved = localStorage.getItem('mother-ledger-records')
    return saved ? JSON.parse(saved) : structuredClone(mockRecords)
  } catch {
    return structuredClone(mockRecords)
  }
}

function chequePayload(payload) {
  return {
    personId: Number(payload.personId), direction: payload.direction || 'received',
    relatedEntryId: payload.relatedEntryId ? Number(payload.relatedEntryId) : null,
    amount: Number(payload.amount), dueDate: payload.dueDate,
    chequeNumber: payload.checkNumber || null,
    status: ({ paid: 'cashed', returned: 'bounced' })[payload.checkStatus] || payload.checkStatus || 'pending',
    description: payload.description || null,
  }
}

export const useRecordsStore = defineStore('records', {
  state: () => ({ records: readRecords(), activities: [], initialized: false }),
  getters: {
    totalReceivable: (state) => state.records.filter((item) => item.kind === 'receivable' && !item.isCancelled).reduce((sum, item) => sum + Math.max(0, item.amount - item.paidAmount), 0),
    totalPayable: (state) => state.records.filter((item) => item.kind === 'payable' && !item.isCancelled).reduce((sum, item) => sum + Math.max(0, item.amount - item.paidAmount), 0),
    checks: (state) => state.records.filter((item) => item.kind === 'check'),
  },
  actions: {
    persist() {
      if (!API_ENABLED) localStorage.setItem('mother-ledger-records', JSON.stringify(this.records))
    },
    async initialize() {
      if (this.initialized) return
      if (API_ENABLED) {
        const [recordResult, chequeRows, activityResult] = await Promise.all([
          apiRequest('/records?include_cancelled=true&limit=1000'),
          apiRequest('/cheques?limit=1000'),
          apiRequest('/activities?limit=6'),
        ])
        const records = (recordResult?.items || []).map(toRecordModel)
        const cheques = chequeRows.map(toRecordModel)
        this.records = [...records, ...cheques]
        this.activities = activityResult?.items || []
      }
      this.initialized = true
    },
    async refreshActivities() {
      if (!API_ENABLED) return
      try {
        const result = await apiRequest('/activities?limit=6')
        this.activities = result?.items || []
      } catch {
        // Keep the latest successfully loaded activity list if the refresh fails.
      }
    },
    async addRecord(payload) {
      let record
      if (API_ENABLED) {
        if (payload.kind === 'check') {
          record = toRecordModel(await apiRequest('/cheques', {
            method: 'POST', body: JSON.stringify(chequePayload(payload)),
          }))
        } else {
          record = toRecordModel(await apiRequest('/records', {
            method: 'POST', body: JSON.stringify({
              personId: Number(payload.personId), kind: payload.kind, amount: Number(payload.amount),
              date: payload.date, dueDate: payload.dueDate || null, description: payload.description || null,
            }),
          }))
        }
      } else {
        record = {
          id: `${payload.kind === 'check' ? 'c' : 'r'}${Date.now()}`, personId: payload.personId,
          kind: payload.kind, amount: Number(payload.amount), paidAmount: Number(payload.paidAmount || 0),
          date: payload.date, dueDate: payload.dueDate || '', description: payload.description?.trim() || '',
          checkNumber: payload.checkNumber?.trim() || '', checkStatus: payload.kind === 'check' ? (payload.checkStatus || 'pending') : '',
          direction: payload.direction || 'received',
        }
      }
      this.records.unshift(record)
      this.persist()
      await this.refreshActivities()
      return record
    },
    async updateRecord(id, payload) {
      const index = this.records.findIndex((item) => String(item.id) === String(id))
      if (index < 0) return null
      let next
      if (API_ENABLED) {
        const old = this.records[index]
        if (old.kind === 'check') {
          const updated = await apiRequest(`/cheques/${encodeURIComponent(old.chequeId)}`, {
            method: 'PUT', body: JSON.stringify(chequePayload({ ...old, ...payload })),
          })
          next = toRecordModel(updated)
        } else {
          const body = { ...payload }
          if (body.personId !== undefined) body.personId = Number(body.personId)
          const updated = await apiRequest(`/records/${encodeURIComponent(id)}`, { method: 'PUT', body: JSON.stringify(body) })
          next = toRecordModel(updated)
        }
      } else {
        const old = this.records[index]
        next = { ...old, ...payload, amount: Number(payload.amount ?? old.amount), paidAmount: Number(payload.paidAmount ?? old.paidAmount) }
      }
      this.records[index] = next
      this.persist()
      await this.refreshActivities()
      return next
    },
    async addPayment(id, amount) {
      const item = this.records.find((record) => String(record.id) === String(id))
      if (!item || item.kind === 'check' || amount <= 0) return false
      if (API_ENABLED) {
        const result = await apiRequest(`/records/${encodeURIComponent(id)}/payments`, {
          method: 'POST', body: JSON.stringify({ amount: Number(amount), paymentDate: todayISO() }),
        })
        const index = this.records.findIndex((record) => String(record.id) === String(id))
        if (index >= 0) this.records[index] = toRecordModel(result.record)
      } else {
        item.paidAmount = Math.min(item.amount, item.paidAmount + Number(amount))
      }
      this.persist()
      await this.refreshActivities()
      return true
    },
    async deleteRecord(id) {
      const item = this.records.find((record) => String(record.id) === String(id))
      if (API_ENABLED && item?.kind === 'check') {
        const cancelled = toRecordModel(await apiRequest(`/cheques/${encodeURIComponent(item.chequeId)}/status`, { method: 'PATCH', body: JSON.stringify({ status: 'cancelled' }) }))
        const index = this.records.findIndex((record) => String(record.id) === String(id))
        if (index >= 0) this.records[index] = cancelled
      } else if (API_ENABLED) {
        await apiRequest(`/records/${encodeURIComponent(id)}`, { method: 'DELETE' })
        const cancelled = toRecordModel(await apiRequest(`/records/${encodeURIComponent(id)}`))
        const index = this.records.findIndex((record) => String(record.id) === String(id))
        if (index >= 0) this.records[index] = cancelled
      } else {
        this.records = this.records.filter((record) => String(record.id) !== String(id))
      }
      this.persist()
      await this.refreshActivities()
    },
  },
})

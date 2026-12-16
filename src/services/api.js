const API_ENABLED = import.meta.env.VITE_USE_API === 'true'

function nativeValue(method) {
  try {
    const bridge = typeof window !== 'undefined' ? window.DaftarManBridge : null
    return bridge && typeof bridge[method] === 'function' ? bridge[method]() : ''
  } catch {
    return ''
  }
}

const NATIVE_BASE = nativeValue('getApiBaseUrl')
const API_BASE = (NATIVE_BASE || import.meta.env.VITE_API_BASE_URL || 'http://127.0.0.1:8765/api/v1').replace(/\/$/, '')

export { API_ENABLED, API_BASE }

export async function apiRequest(path, options = {}) {
  const token = nativeValue('getApiToken')
  const headers = {
    ...(options.body ? { 'Content-Type': 'application/json' } : {}),
    ...(token ? { Authorization: `Bearer ${token}` } : {}),
    ...(options.headers || {}),
  }
  let response
  try {
    response = await fetch(`${API_BASE}${path}`, { ...options, headers })
  } catch {
    throw new Error('ارتباط با دفتر من برقرار نشد. از روشن بودن سرویس محلی مطمئن شوید.')
  }
  if (response.status === 204) return null
  const contentType = response.headers.get('content-type') || ''
  const payload = contentType.includes('application/json') ? await response.json() : await response.text()
  if (!response.ok || (payload && typeof payload === 'object' && payload.success === false)) {
    const message = typeof payload === 'object'
      ? (payload.message || payload.detail || `خطای ارتباط (${response.status})`)
      : `خطای ارتباط با دفتر حساب (${response.status})`
    const error = new Error(Array.isArray(message) ? message.map(item => item.msg).join('، ') : String(message))
    error.status = response.status
    throw error
  }
  return payload && typeof payload === 'object' && payload.success === true ? payload.data : payload
}

export function toPersonModel(person) {
  return {
    id: String(person.id), name: person.name, phone: person.phone || '',
    note: person.note || '', archived: Boolean(person.archived),
  }
}

export function toRecordModel(record) {
  const isCheque = record.kind === 'check' || record.direction === 'received' || record.direction === 'issued'
  if (isCheque) {
    const status = ({ cashed: 'cashed', paid: 'cashed', bounced: 'bounced', returned: 'bounced' })[record.checkStatus || record.status] || (record.checkStatus || record.status || 'pending')
    return {
      id: `c:${record.id}`, chequeId: String(record.id), relatedEntryId: record.recordId || '',
      personId: String(record.personId), personName: record.personName || '', kind: 'check',
      direction: record.direction || 'received', amount: Number(record.amount), paidAmount: 0,
      date: record.date || record.dueDate, dueDate: record.dueDate || '',
      description: record.description || '', checkNumber: record.checkNumber || '', checkStatus: status,
    }
  }
  return {
    id: String(record.id), personId: String(record.personId), personName: record.personName || '',
    kind: record.kind, amount: Number(record.amount), paidAmount: Number(record.paidAmount || 0),
    date: record.date, dueDate: record.dueDate || '', description: record.description || '',
    checkNumber: '', checkStatus: '', isCancelled: Boolean(record.isCancelled),
  }
}

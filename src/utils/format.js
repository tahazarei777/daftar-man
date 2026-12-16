export function formatMoney(value) {
  return new Intl.NumberFormat('fa-IR').format(Math.round(Number(value) || 0))
}

export function moneyLabel(value) {
  return `${formatMoney(value)} تومان`
}

export function formatDate(value, options = {}) {
  if (!value) return '—'
  const date = new Date(`${value}T12:00:00`)
  if (Number.isNaN(date.getTime())) return value
  return new Intl.DateTimeFormat('fa-IR-u-ca-persian', { day: 'numeric', month: 'short', ...options }).format(date)
}

export function formatFullDate(value) {
  if (!value) return '—'
  const date = new Date(`${value}T12:00:00`)
  if (Number.isNaN(date.getTime())) return value
  return new Intl.DateTimeFormat('fa-IR-u-ca-persian', { year: 'numeric', month: 'long', day: 'numeric' }).format(date)
}

export function todayISO() {
  const now = new Date()
  const offset = now.getTimezoneOffset()
  return new Date(now.getTime() - offset * 60000).toISOString().slice(0, 10)
}

export function recordKindLabel(kind) {
  return ({ receivable: 'طلب', payable: 'بدهی', check: 'چک' })[kind] || 'مورد'
}

export function recordStatus(record) {
  if (record.isCancelled || record.status === 'cancelled') return 'لغو شده'
  if (record.kind === 'check') {
    return ({ pending: 'در انتظار', paid: 'وصول شده', cashed: 'وصول شده', returned: 'برگشت خورده', bounced: 'برگشت خورده', cancelled: 'لغو شده' })[record.checkStatus] || 'در انتظار'
  }
  if (record.paidAmount >= record.amount) return 'تسویه شده'
  if (record.paidAmount > 0) return 'پرداخت بخشی از مبلغ'
  return 'در انتظار پرداخت'
}

export function statusTone(record) {
  if (record.isCancelled || record.status === 'cancelled') return 'neutral'
  if (record.kind === 'check') {
    if (record.checkStatus === 'paid' || record.checkStatus === 'cashed') return 'success'
    if (record.checkStatus === 'returned' || record.checkStatus === 'bounced') return 'danger'
    if (record.checkStatus === 'cancelled') return 'neutral'
    return 'warning'
  }
  if (record.paidAmount >= record.amount) return 'success'
  if (record.paidAmount > 0) return 'warning'
  return 'neutral'
}

export function isNearDue(record) {
  if (!record.dueDate || (record.kind === 'check' && record.checkStatus !== 'pending')) return false
  const due = new Date(`${record.dueDate}T00:00:00`)
  const today = new Date(`${todayISO()}T00:00:00`)
  const diff = Math.ceil((due - today) / 86400000)
  return diff >= 0 && diff <= 7
}

export function daysUntil(value) {
  if (!value) return null
  const due = new Date(`${value}T00:00:00`)
  const today = new Date(`${todayISO()}T00:00:00`)
  return Math.ceil((due - today) / 86400000)
}

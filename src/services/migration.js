import { API_ENABLED, apiRequest } from './api'

const MARKER = 'daftar-man-local-storage-migration-v1'
const BACKUP = 'daftar-man-legacy-local-storage-backup-v1'

function parseStored(key) {
  const raw = localStorage.getItem(key)
  if (!raw) return { raw: null, value: [] }
  const value = JSON.parse(raw)
  if (!Array.isArray(value)) throw new Error(`ساختار داده قدیمی (${key}) قابل شناسایی نیست.`)
  return { raw, value }
}

/**
 * Migrate only explicit, previously-saved browser data. The server endpoint is
 * atomic and only imports into an empty database. Original localStorage keys
 * are never removed; a raw backup is written before the migration call.
 */
export async function migrateLegacyFinancialData() {
  if (!API_ENABLED || localStorage.getItem(MARKER)) return null
  const people = parseStored('mother-ledger-people')
  const records = parseStored('mother-ledger-records')
  if (!people.raw && !records.raw) return null
  if (!people.value.length && !records.value.length) return null

  try {
    if (!localStorage.getItem(BACKUP)) {
      localStorage.setItem(BACKUP, JSON.stringify({
        createdAt: new Date().toISOString(),
        peopleRaw: people.raw,
        recordsRaw: records.raw,
      }))
    }
  } catch {
    throw new Error('پیش از انتقال، فضای کافی برای نسخه پشتیبان داده‌های قدیمی وجود ندارد؛ اطلاعات قبلی دست‌نخورده باقی ماند.')
  }

  try {
    const payload = {
      people: people.value.map((person) => ({
        id: String(person.id), name: String(person.name || '').trim(),
        phone: person.phone || null, note: person.note || null,
      })),
      records: records.value.map((record) => ({
        id: String(record.id), personId: String(record.personId), kind: record.kind,
        amount: Number(record.amount), paidAmount: Number(record.paidAmount || 0),
        date: record.date || null, dueDate: record.dueDate || null,
        description: record.description || null, checkNumber: record.checkNumber || null,
        checkStatus: record.checkStatus || null, direction: record.direction || null,
      })),
    }
    const result = await apiRequest('/migration/local-storage', {
      method: 'POST',
      body: JSON.stringify(payload),
    })
    localStorage.setItem(MARKER, JSON.stringify({ status: 'imported', ...result, importedAt: new Date().toISOString() }))
    return result
  } catch (error) {
    // A non-empty SQLite database is an intentional safe stop, not a migration
    // failure. Keep the raw backup and stop prompting on every subsequent launch.
    if (error?.status === 409) {
      localStorage.setItem(MARKER, JSON.stringify({ status: 'skipped_database_not_empty', skippedAt: new Date().toISOString() }))
      return null
    }
    throw error
  }
}

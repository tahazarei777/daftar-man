function isoDaysFromToday(offset) {
  const date = new Date()
  date.setDate(date.getDate() + offset)
  return date.toISOString().slice(0, 10)
}

export const mockPeople = [
  { id: 'p1', name: 'مریم احمدی', phone: '۰۹۱۲۱۲۳۴۵۶۷', note: 'همسایه قدیمی' },
  { id: 'p2', name: 'علی رضایی', phone: '۰۹۳۵۱۲۳۴۵۶۷', note: '' },
  { id: 'p3', name: 'زهرا محمدی', phone: '۰۹۱۹۸۷۶۵۴۳۲', note: 'خرید لوازم خانه' },
  { id: 'p4', name: 'حسین کریمی', phone: '۰۹۱۰۲۲۲۳۳۴۴', note: '' },
  { id: 'p5', name: 'فاطمه نوری', phone: '۰۹۳۶۵۵۵۴۴۳۳', note: 'دوست خانوادگی' },
  { id: 'p6', name: 'رضا کاظمی', phone: '', note: '' },
]

export const mockRecords = [
  { id: 'r1', personId: 'p1', kind: 'receivable', amount: 12000000, paidAmount: 2000000, date: isoDaysFromToday(-20), dueDate: isoDaysFromToday(12), description: 'قرض کوتاه‌مدت', checkNumber: '', checkStatus: '' },
  { id: 'r2', personId: 'p2', kind: 'receivable', amount: 5000000, paidAmount: 0, date: isoDaysFromToday(-14), dueDate: isoDaysFromToday(4), description: 'هزینه خرید', checkNumber: '', checkStatus: '' },
  { id: 'r3', personId: 'p3', kind: 'receivable', amount: 8000000, paidAmount: 3000000, date: isoDaysFromToday(-9), dueDate: isoDaysFromToday(22), description: 'قسط اول خرید', checkNumber: '', checkStatus: '' },
  { id: 'r4', personId: 'p4', kind: 'receivable', amount: 3000000, paidAmount: 0, date: isoDaysFromToday(-6), dueDate: isoDaysFromToday(8), description: 'بابت تعمیرات', checkNumber: '', checkStatus: '' },
  { id: 'r5', personId: 'p5', kind: 'receivable', amount: 2000000, paidAmount: 0, date: isoDaysFromToday(-3), dueDate: '', description: 'خرید مشترک', checkNumber: '', checkStatus: '' },
  { id: 'r6', personId: 'p2', kind: 'payable', amount: 4000000, paidAmount: 1000000, date: isoDaysFromToday(-11), dueDate: isoDaysFromToday(16), description: 'قرض از علی', checkNumber: '', checkStatus: '' },
  { id: 'r7', personId: 'p6', kind: 'payable', amount: 3000000, paidAmount: 0, date: isoDaysFromToday(-5), dueDate: isoDaysFromToday(30), description: 'هزینه مشترک', checkNumber: '', checkStatus: '' },
  { id: 'r8', personId: 'p3', kind: 'payable', amount: 2000000, paidAmount: 0, date: isoDaysFromToday(-2), dueDate: '', description: 'خرید نسیه', checkNumber: '', checkStatus: '' },
  { id: 'r9', personId: 'p1', kind: 'check', amount: 6500000, paidAmount: 0, date: isoDaysFromToday(-4), dueDate: isoDaysFromToday(2), description: 'چک بابت تسویه حساب', checkNumber: '۷۸۲۴۵۱', checkStatus: 'pending' },
  { id: 'r10', personId: 'p4', kind: 'check', amount: 4200000, paidAmount: 0, date: isoDaysFromToday(-16), dueDate: isoDaysFromToday(9), description: 'چک خرید وسایل', checkNumber: '۳۴۱۹۰۲', checkStatus: 'pending' },
  { id: 'r11', personId: 'p5', kind: 'check', amount: 2500000, paidAmount: 0, date: isoDaysFromToday(-32), dueDate: isoDaysFromToday(-4), description: 'چک قدیمی', checkNumber: '۶۵۰۸۲۱', checkStatus: 'returned' },
]

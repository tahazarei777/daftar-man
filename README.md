# دفتر من — Vue 3 + FastAPI + Piccolo + SQLite

این بسته سورس فرانت‌اند Vue 3 و بک‌اند FastAPI/Piccolo و فایل‌های یکپارچه‌سازی Chaquopy و اسکریپت Build ویندوز را کنار هم قرار می‌دهد. داده‌های مالی در SQLite ذخیره می‌شوند؛ localStorage فقط برای تنظیمات ظاهری و نسخه پشتیبان مهاجرت باقی می‌ماند.

## پیش‌نیازها

- Node.js و npm برای Vue 3
- Python مطابق نسخه major.minor تنظیم‌شده در Chaquopy؛ نسخه دقیق را از `android/app/build.gradle` پروژه واقعی بخوانید
- Java/JDK و Gradle/Android SDK محلی از زیرساخت موجود خودتان
- وابستگی‌های پایتون مطابق `backend/requirements.txt` و Wheelهای Android موردنیاز در `backend/wheels/android/`

## اجرای توسعه روی ویندوز

```powershell
py -3.11 -m venv backend\.venv
.\backend\.venv\Scripts\python.exe -m pip install -r backend\requirements.txt
$env:PYTHONPATH = (Join-Path $PWD 'backend')
$env:DAFTAR_DATABASE_PATH = (Join-Path $PWD 'backend\data\daftar-man.sqlite3')
.\backend\.venv\Scripts\python.exe -m uvicorn app.main:app --host 127.0.0.1 --port 8765
```

در ترمینال دوم:

```powershell
npm install
npm run dev
```

API: `http://127.0.0.1:8765/api/v1` — مستندات: `http://127.0.0.1:8765/api/v1/docs`

**نکته:** در فرمان بالا `py -3.11` فقط یک مثال برای نسخه توسعه است. برای Build اندروید، نسخه Python محیط Build باید دقیقاً با major.minor نسخه Python انتخاب‌شده در Chaquopy یکسان باشد.

## داده‌های آزمایشی

Seed به‌صورت پیش‌فرض خاموش است. برای درج نمونه‌ها:

```powershell
$env:PYTHONPATH = (Join-Path $PWD 'backend')
$env:SEED_DEMO_DATA = '1'
.\backend\.venv\Scripts\python.exe backend\scripts\seed_demo.py
```

Seed با نشانگر `[DEMO]` از درج تکراری جلوگیری می‌کند. در APK Release اجرا نمی‌شود.

## تست و پشتیبان‌گیری

```powershell
$env:PYTHONPATH = (Join-Path $PWD 'backend')
.\backend\.venv\Scripts\python.exe -m pytest backend\tests -q
.\backend\.venv\Scripts\python.exe backend\scripts\backup_db.py backup --database backend\data\daftar-man.sqlite3 --file release\daftar-man-backup.sqlite3
```

بکاپ با SQLite online backup تهیه می‌شود؛ صحت ساختاری و نسخه schema بررسی می‌شود. برای Restore، سرور را متوقف کنید و از دستور `restore` استفاده کنید؛ اگر دیتابیس مقصد وجود داشته باشد، پیش از جایگزینی با پسوند `.before-restore-...` نگهداری می‌شود.

## Android / APK

پروژه Android/Chaquopy در `android/` نگهداری می‌شود. Android SDK، Gradle و ابزارهای محلی Build داخل Git قرار نمی‌گیرند؛ مسیر زیرساخت موجود را با `-InfrastructureRoot` یا متغیر محیطی `DAFTAR_INFRASTRUCTURE_ROOT` به اسکریپت معرفی کنید. فایل‌های `android-integration/` صرفاً نمونه‌های ادغام هستند. پیش از انتشار، راهنمای `BUILD_GUIDE.md` و آزمون دستگاه را اجرا کنید.

Build Release فقط پس از اثبات نسخه Chaquopy/Python، نصب وابستگی‌ها، قرار دادن Wheelهای بومی درست و اعتبارسنجی فایل‌های Android امکان‌پذیر است. اسکریپت در صورت نبود پیش‌نیازها با Exit Code غیرصفر متوقف می‌شود.

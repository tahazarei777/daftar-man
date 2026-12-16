# راهنمای توسعه و ساخت APK «دفتر من»

## وضعیت این بسته و پیش‌نیازهای تأیید

این مخزن شامل فرانت‌اند Vue 3، سورس بک‌اند FastAPI/Piccolo و پروژه Android/Chaquopy در مسیر `android/` است. SDK، Gradle و کش‌های Rust/Cargo بخشی از سورس مخزن نیستند و باید از زیرساخت محلی معرفی شوند. گزارش Build موفقی از سوی کاربر دریافت شده، اما اجرای مستقل APK و تست دستگاه در این محیط انجام نشده است.

**پیش از Build واقعی باید به این موارد رسیدگی شود:**

1. پروژه Android واقعی خود را در پوشه `android/` همین پروژه قرار دهید؛ فایل‌های فعلی آن را جایگزین نکنید.
2. شناسه فعلی Android در `app.config.json` برابر `ir.daftar.man` است. پیش از انتشار، یکتا بودن آن را در فروشگاه مقصد بررسی کنید؛ اسکریپت Build تطابق آن با `android/app/build.gradle` را کنترل می‌کند.
3. نسخه Python بخش Chaquopy را از `android/app/build.gradle` بخوانید؛ محیط `backend/.venv` باید دقیقاً همان major.minor را داشته باشد.
4. تنظیمات نمونه `android-integration/chaquopy.gradle.snippet` را فقط با ادغام در Gradle واقعی اعمال کنید. نسخه Chaquopy، AGP، Gradle، SDK و ABIها را بدون بررسی تغییر ندهید.
5. Wheel اندرویدی `pydantic-core==2.50.5` برای هر ABI تعریف‌شده در `app.config.json` باید در `backend/wheels/android/` موجود و با Python/ABI انتخاب‌شده سازگار باشد. Wheel ویندوز، لینوکس یا macOS قابل جایگزینی نیست.
6. مطمئن شوید کد `backend/app` و requirements در Chaquopy sourceSet / pip options واقعاً استفاده می‌شوند.

## ساختار مهم

- `src/`: رابط کاربری Vue 3.
- `backend/app/`: API، Piccolo ORM، منطق مالی و پشتیبان‌گیری.
- `backend/tests/`: تست‌های مالی و پشتیبان‌گیری و تست‌های API.
- `backend/wheels/android/`: محل Wheelهای native مخصوص Android.
- `android/`: پروژه Android/Chaquopy که Build Release از آن استفاده می‌کند.
- `android-integration/`: نمونه‌ها و یادداشت‌های ادغام؛ جایگزین پروژه واقعی Android نیستند.
- `.trade-build/build-daftar-android.ps1`: اسکریپت مستقل ساخت ویندوز.
- `app.config.json`: تنظیمات مشترک Build.

## اجرای بک‌اند در Windows

PowerShell را از ریشه پروژه باز کنید:

```powershell
py -3.11 -m venv backend\.venv
.\backend\.venv\Scripts\python.exe -m pip install -r backend\requirements.txt
$env:PYTHONPATH = (Join-Path $PWD 'backend')
$env:DAFTAR_DATABASE_PATH = (Join-Path $PWD 'backend\data\daftar-man.sqlite3')
.\backend\.venv\Scripts\python.exe -m uvicorn app.main:app --host 127.0.0.1 --port 8765
```

`py -3.11` فقط نمونه است. نسخه توسعه می‌تواند مستقل باشد؛ برای بسته Android باید نسخه دقیق Chaquopy رعایت شود. API در `http://127.0.0.1:8765/api/v1` و Swagger در `http://127.0.0.1:8765/api/v1/docs` است.

## اجرای Vue و API

در ترمینال دوم:

```powershell
npm install
npm run dev
```

در `.env.development` برای اجرای توسعه و در `.env.android` برای `npm run build:android` مقدار `VITE_USE_API=true` تنظیم شده است. اسکریپت Build نیز این گزینه را صریحاً فعال می‌کند تا رابط Android به SQLite متصل بماند. در حالت API، داده‌های مالی در SQLite نگهداری می‌شوند و localStorage فقط برای ظاهر و نسخه پشتیبان مهاجرت باقی می‌ماند. قبل از انتقال خودکار داده‌های نسخه قبلی، برنامه یک کپی خام از کلیدهای localStorage نگه می‌دارد و کلیدهای اصلی را حذف نمی‌کند.

## داده‌های آزمایشی

Seed به‌صورت پیش‌فرض خاموش است:

```powershell
$env:PYTHONPATH = (Join-Path $PWD 'backend')
$env:SEED_DEMO_DATA = '1'
.\backend\.venv\Scripts\python.exe backend\scripts\seed_demo.py
```

اطلاعات نمونه با `[DEMO]` مشخص می‌شوند و اجرای دوباره نباید آن‌ها را تکرار کند. این اسکریپت را در APK Release اجرا نکنید.

## تست و اعتبارسنجی بک‌اند

```powershell
$env:PYTHONPATH = (Join-Path $PWD 'backend')
.\backend\.venv\Scripts\python.exe -m pytest backend\tests -q
.\backend\.venv\Scripts\python.exe backend\scripts\validate_backend.py
```

`validate_backend.py` وجود FastAPI، Piccolo، Pydantic، Uvicorn، aiosqlite و ساخت SQLiteEngine را بررسی می‌کند. تست API فقط زمانی قابل اجراست که تمام requirements نصب شده باشند.

## Piccolo و SQLite

یک SQLiteEngine مرکزی در `backend/app/database.py` تعریف شده و پنج جدول `Person`, `LedgerEntry`, `Payment`, `Cheque`, `ActivityLog` از آن استفاده می‌کنند. ساخت اولیه با migration دستی Piccolo در `backend/app/piccolo_migrations/daftar_man_2026_12_16_initial_schema.py` ثبت شده و در شروع برنامه نیز جدول‌های گمشده با `create_db_tables(if_not_exists=True)` به‌صورت ایمن ایجاد می‌شوند. از پوشه `backend` می‌توان `piccolo migrations forwards daftar_man` را اجرا کرد. این migration فقط جدول‌های گمشده را می‌سازد و reverse مخرب ندارد. `PRAGMA user_version=1` فقط نشانگر سازگاری برای فایل پشتیبان است؛ هر تغییر بعدی schema باید migration بازبینی‌شده داشته باشد و نباید دیتابیس کاربر حذف شود.

- توسعه: `backend/data/daftar-man.sqlite3`
- Android: `filesDir/daftar-man.sqlite3` در حافظه خصوصی برنامه.
- مبالغ: عدد صحیح تومان؛ بدون float.
- چک‌ها: جدول مستقل؛ در مجموع طلب/بدهی دوباره‌شماری نمی‌شوند.
- حذف سوابق مالی: لغو نرم؛ پرداخت‌ها و ActivityLog حفظ می‌شوند.
- حذف شخص: آرشیو.

## پشتیبان‌گیری

پشتیبان‌گیری سرور از SQLite online backup استفاده می‌کند و پیش از Restore، `integrity_check`، پنج جدول موردنیاز و schema version را می‌سنجد. فایل دیتابیس جاری پیش از جایگزینی با پسوند `.before-restore-...` حفظ می‌شود.

نمونه CLI:

```powershell
.\backend\.venv\Scripts\python.exe backend\scripts\backup_db.py backup --database backend\data\daftar-man.sqlite3 --file release\daftar-man-backup.sqlite3
.\backend\.venv\Scripts\python.exe backend\scripts\backup_db.py restore --database backend\data\daftar-man.sqlite3 --file release\daftar-man-backup.sqlite3
```

در Android، `android/app/src/main/java/ir/daftar/man/MainActivity.java` از Storage Access Framework برای انتخاب محل ذخیره یا فایل بازیابی استفاده می‌کند و درخواست‌ها را از طریق `DaftarManBridge` به بک‌اند محلی وصل می‌کند.

## امضای نسخه انتشار

کلید امضای انتشار نباید داخل Git یا فایل‌های پروژه ذخیره شود. برای Build انتشار، این متغیرهای محیطی را در محیط امن Build تنظیم کنید:

- `DAFTAR_RELEASE_STORE_FILE`: مسیر فایل keystore (ترجیحاً مطلق).
- `DAFTAR_RELEASE_STORE_PASSWORD`: رمز keystore.
- `DAFTAR_RELEASE_KEY_ALIAS`: نام alias کلید.
- `DAFTAR_RELEASE_KEY_PASSWORD`: رمز کلید.

اسکریپت Build در صورت نبود keystore یا هر یک از مقادیر بالا متوقف می‌شود و اجازه نمی‌دهد APK انتشار به‌صورت خاموش با کلید Debug امضا شود. برای نصب و آزمایش محلی، فقط در صورت نیاز از گزینه صریح `-LocalDebugSigning` استفاده کنید؛ این APK برای انتشار عمومی مناسب نیست.

## استفاده از زیرساخت Build قدیمی

اسکریپت مسیر ProjectRoot را از محل خود می‌گیرد و InfrastructureRoot را جداگانه حل می‌کند. اولویت مسیر زیرساخت:

1. پارامتر `-InfrastructureRoot`.
2. متغیر محیطی `DAFTAR_INFRASTRUCTURE_ROOT` یا `DAFTAR_TRADE_BUILD_ROOT`.
3. مقادیر `infrastructureRoot` و `referenceBuildRoot` در `app.config.json`.
4. مسیر مرجع قبلی `I:\siedar\back-end\trade-milad\.trade-build`.
5. `.trade-build` محلی.

مسیر مورد انتظار زیرساخت: `android-tools/gradle-8.11.1`, `android-tools/sdk`, `android-tools/cargo`, `android-tools/rustup`, `android-tools/rust-direct` یا `rust-fallback` و پوشه `android-offline`.

برای اجرا:

```powershell
.\.trade-build\build-daftar-android.ps1 -CheckHost
.\.trade-build\build-daftar-android.ps1 -WaitForRust -RustTimeoutSeconds 600
.\.trade-build\build-daftar-android.ps1 -JavaOnly
.\.trade-build\build-daftar-android.ps1 -Vendor
.\.trade-build\build-daftar-android.ps1
.\.trade-build\build-daftar-android.ps1 -Verify
.\.trade-build\build-daftar-android.ps1 -Emulator
```

همچنین Wrapper ریشه پروژه قابل استفاده است:

```powershell
.\Build-Daftar-Man-Android.ps1 -CheckHost
```

### تفسیر گزینه‌ها

- `-CheckHost`: CPU، RAM، Hypervisor، ADB، Emulator و Rust را گزارش می‌کند.
- `-WaitForRust`: برای Rust/Cargo تا Timeout صبر می‌کند.
- `-JavaOnly`: فقط taskهای Compile Java/Kotlin را اجرا می‌کند.
- `-Vendor`: **در نسخه حاضر فقط wheelhouse را اعتبارسنجی می‌کند؛ Wheel تولید یا دانلود نمی‌کند.** آماده‌سازی Wheel باید با ابزارهای واقعی و سازگار موجود روی سیستم Windows انجام و خروجی در wheelhouse قرار داده شود.
- بدون گزینه: سورس Python را Stage می‌کند، Vite را build می‌کند، Release APK را با Gradle آفلاین می‌سازد و اعتبارسنجی می‌کند.
- `-Verify`: APK موجود را بررسی می‌کند؛ APK جدید نمی‌سازد.
- `-Emulator`: پس از Build، ABI دستگاه را می‌سنجد، نصب و اجرا و Screenshot/UIAutomator/Logcat می‌گیرد. Emulator موجود را نمی‌بندد؛ فقط Emulator آغازشده توسط همین اسکریپت بسته می‌شود.

اسکریپت `Build-Trade-Android.ps1` قدیمی را اجرا یا تغییر نمی‌دهد. هیچ SDK، Gradle، Rust یا کشی حذف و دانلود نمی‌شود. در صورت نبود پیش‌نیاز، با خطای غیرصفر و پیام واضح متوقف می‌شود.

## Chaquopy و Python native wheels

- Source پیش‌فرض در `android/app/src/main/python` است؛ `backend/scripts/stage_android.py` کد فعلی `backend/app` و فایل ریشه‌ای `backend/piccolo_conf.py` را به آنجا کپی می‌کند. این اسکریپت مقصد را از نو می‌سازد تا فایل‌های قدیمی باقی نمانند.
- Python build interpreter و Python runtime در Chaquopy باید major.minor یکسان داشته باشند.
- `requirements-android.txt` برای pip در Build است.
- `backend/scripts/check_android_wheels.py` Wheel بومی `pydantic-core==2.50.5` را از نظر Tag پایتون، Android platform و ABI می‌سنجد.
- هیچ Wheel بومی در این بسته ادعا یا گنجانده نشده است. Wheel صحیح باید قبل از Build آماده شود؛ Wheel دسکتاپ قابل استفاده نیست.
- تا اجرای Proof of Concept واقعی روی دستگاه/Emulator، سازگاری Android تأییدشده محسوب نمی‌شود.

## محل APK

در صورت تکمیل تمام پیش‌نیازها و موفقیت واقعی Gradle:

`release/DaftarMan.apk`

اسکریپت علاوه بر وجود APK، Package ID، Label، SDKها، Activity قابل اجرا، ABIها، Signature، ZIP Alignment و SHA256 را بررسی و گزارش JSON می‌سازد.

## محدودیت‌های نسخه تحویلی

در محیط ایجاد این بسته، پروژه Android واقعی و زیرساخت Windows کاربر قابل مشاهده نبود؛ `piccolo`/`aiosqlite` نصب نشدند و npm install نیز به‌دلیل عدم دسترسی شبکه تکمیل نشد. بنابراین تست‌های مالی/پشتیبان‌گیری و بررسی نحوی انجام شده‌اند، اما تست یکپارچه API با SQLite Piccolo، Vite build، PowerShell parse و APK/Emulator اجرا نشده‌اند. این محدودیت‌ها در تحویل نهایی هم ذکر می‌شوند.

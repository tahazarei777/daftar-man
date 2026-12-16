# وضعیت فنی پروژه «دفتر من»

آخرین بازبینی: 2026-12-16

## وضعیت مخزن

- پروژه شامل Vue 3، بک‌اند FastAPI/Piccolo، پروژه Android/Chaquopy و اسکریپت PowerShell ساخت ویندوز است.
- گزارش کاربر از یک Build موفق Gradle و تولید APK با package برابر `ir.daftar.man` دریافت شده است. این گزارش به‌عنوان نتیجه‌ی اعلام‌شده‌ی کاربر ثبت می‌شود، نه اجرای مستقل در این محیط.
- خروجی‌های Gradle، فایل‌های موقت، فایل‌های IDE و Web assets تولیدشده باید در زمان Build ایجاد شوند و در Git نگهداری نشوند.
- سورس اصلی Python فقط در `backend/app` و تنظیمات Piccolo در `backend/piccolo_conf.py` نگهداری می‌شوند؛ اسکریپت Stage آن‌ها را برای Chaquopy کپی می‌کند.

## اصلاحات نگهداری

- پیام‌های فارسی Android باید UTF-8 باشند.
- خروجی `aapt dump badging` در PowerShell با UTF-8 صریح خوانده می‌شود تا کدصفحه‌ی کنسول متن فارسی را خراب نکند.
- اسکریپت Stage مقصد Python را از نو و از سورس canonical می‌سازد و `piccolo_conf.py` را هم کپی می‌کند.
- مسیرهای Gradle، Web assets، IDE، cache، bytecode، backup و APK در `.gitignore` قرار دارند.

## مواردی که هنوز نیازمند تأیید روی دستگاه هستند

- اجرای واقعی FastAPI/Chaquopy در APK نهایی و بررسی نبود خطای Import.
- ایجاد، بستن و بازگشایی SQLite و حفظ داده‌ها پس از Restart.
- تست مهاجرت داده‌های localStorage نسخه قبلی.
- تست کامل Backup/Restore با فایل واقعی.
- تست رابط WebView و متن فارسی روی Android.
- اجرای دوباره‌ی Release Build و بررسی label با خروجی UTF-8 و نصب روی دستگاه.

## محدودیت اعتبارسنجی

در این تغییر، فایل‌های سورس و تنظیمات GitHub ویرایش می‌شوند؛ ابزار Windows PowerShell، Android SDK، Gradle محلی و دستگاه کاربر از این محیط قابل اجرا نیستند. بنابراین این تغییرات به معنی ساخت APK جدید یا تأیید اجرای دستگاه نیستند.

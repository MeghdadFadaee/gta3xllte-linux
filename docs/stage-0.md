# مرحلهٔ صفر — شناسایی میزبان و SM‑T515

این گزارش مشاهدهٔ اولیه در ۲۰۲۶-۱۲-۱۲ است. برای میزبان و سیستم فعلی [چک‌لیست انتقال](../resume.md) را بخوانید.

## میزبان

| مورد | مشاهده |
|---|---|
| سیستم | Omarchy 4.6.1 روی x86_64، کرنل `7.3.6-17-omarchy` |
| ابزار ساخت | Clang/LLVM/LLD 23.1.5، GCC 16.2.1، make، bison، flex و Python؛ Podman و Docker نصب‌اند و اجرای کانتینر بررسی نشده است |
| آزمون ساخت | Clang با هدف `aarch64-linux-gnu` فایل شیء تولید کرد و `llvm-readelf` آن را ELF64/AArch64 تشخیص داد |
| ابزار دستگاه | ADB و fastboot از Android SDK در PATH هستند؛ ADB نسخهٔ `37.0.1-15733141` |
| ابزارهای پیدا نشده در PATH | `lsusb`، `heimdall`، `pmbootstrap`، `dtc`، `aarch64-linux-gnu-gcc` و `qemu-system-aarch64` |

SHA‑256 فایل اجرایی ADB موجود برابر `a902be8f45c6c62e76c9efaf6947a0fa747c9cabd89a2ac8e0d16ecb30b3ed01` است. این مقدار شناسهٔ فایل محلی است؛ منشأ فایل با بستهٔ منتشرشده تطبیق داده نشده است.

## دستگاه و امنیت

| مورد | مشاهده |
|---|---|
| USB در اندروید | `04e8:6860` با نام `SAMSUNG_Android`؛ ADB ابتدا `unauthorized` و پس از پذیرش مالک `device` |
| مدل و برد | `samsung SM-T515`، نام اندروید `gta3xl`، برد `exynos7904`، پلتفرم `universal7904` |
| پردازنده و حافظه | ۸ CPU حاضر، `1818908 kB` حافظهٔ قابل مشاهده، eMMC داخلی کلاس ۳۲ GB |
| ABI | فضای کاربری فعلی ۳۲ بیتی، با `getconf LONG_BIT=32` و `armeabi-v7a,armeabi`؛ هدف ساخت لینوکس AArch64 است |
| Firmware | Android 11، کرنل `4.4.177-22626479`، AP/BL/CP گزارش‌شده `T515XXU8CVL1`، نسخهٔ CSC برابر `T515OJM8CVC1`، CSC فعال `MID` |
| ساخت و وصله | `samsung/gta3xlxx/gta3xl:11/RP1A.200720.012/T515XXU8CVL1:user/release-keys`؛ وصلهٔ امنیتی اندروید `2022-12-01`؛ تاریخ وصلهٔ vendor گزارش نشد |
| Verified Boot | `ro.boot.verifiedbootstate=orange`، `ro.boot.vbmeta.device_state=unlocked`، `ro.boot.flash.locked=0`، `ro.boot.veritymode=enforcing`، AVB `1.1` |
| دسترسی جاری | ADB با `uid=2000(shell)`؛ SELinux `Enforcing`؛ `ro.boot.warranty_bit=0` در اندروید؛ KG و Secure Boot از خواص خوانده‌شده مقدار ندادند |
| Download Mode | ورود با `adb -d reboot download`، تشخیص مستقل USB با `04e8:685d` و نام `Gadget Serial`، مشاهدهٔ صفحهٔ `Downloading…` توسط مالک؛ صفحه هیچ‌یک از خطوط OEM LOCK و RP SWREV را نمایش نداد |
| بازگشت به Android | خروج با Power و Volume Down؛ USB دوباره `04e8:6860`، ADB در حالت `device` و `sys.boot_completed=1`؛ مدل، BL و سه پرچم AVB/قفل همان مقادیر پیش از ری‌استارت را گزارش کردند |

سه پرچم اندروید با وضعیت باز سازگارند و گزارش مشترک زنجیرهٔ بوت به اندروید محسوب می‌شوند. Download Mode مستقلاً در دسترس بود، اما وضعیت OEM Lock، FRP، KG/RMM، Knox و شاخص ضدبازگشت از صفحه تأیید نشد. `veritymode=enforcing` و `release-keys` اصالت کامل پارتیشن‌ها یا سلامت Firmware سطح پایین را ثابت نمی‌کنند. گزارش ADB فقط هویت حساب shell را مشخص می‌کند؛ بررسی باینری‌های Magisk یا اصالت پارتیشن‌ها انجام نشده است. [معنای وضعیت بوت در مستندات AOSP](https://source.android.com/docs/security/features/verifiedboot/boot-flow)

## نقشهٔ خوانده‌شدهٔ eMMC

نام‌ها با `ls -l /dev/block/by-name` و اندازه‌ها با `/proc/partitions` خوانده شدند. اعداد زیر شمارهٔ پارتیشن روی `mmcblk0` هستند.

| شماره | نام |
|---|---|
| 1–7 | bota0، bota1، efs، sec_efs، cpefs، bota2، cm |
| 8–14 | m9kefs1، m9kefs2، m9kefs3، nad_refer، param، up_param، misc |
| 15–19 | boot، recovery، dtb، dtbo، radio |
| 20–24 | persistent، steady، vbmeta، bota3، reserved2 |
| 25–29 | system، vendor، product، cache، hidden |
| 30–33 | omr، cp_debug، nad_fw، userdata |

`boot` برابر ۳۲ MiB، `recovery` برابر ۴۵ MiB، `dtb` و `dtbo` هر کدام ۸ MiB و `vbmeta` برابر ۵۱۲ KiB است. ورودی‌های جداگانهٔ eMMC برای `boot0`، `boot1` و `rpmb` دیده شدند. نام `super` و جفت `boot_a/boot_b` در فهرست نبودند و خواص A/B و dynamic partitions خالی بودند. دسترسی shell به sysfs مربوط به offsetها و `/proc/cmdline` رد شد. این فهرست شامل محتوای پارتیشن‌ها یا PIT نیست.

## فرمان‌های اجراشده و اثرشان

- میزبان با `uname`، `/etc/os-release`، `pacman -Q`، `command -v`، `free`، `df` و sysfs USB بررسی شد. فایل شیء آزمایشی در `/tmp` ساخته شد. بسته یا تنظیمات سیستمی تغییر نکرد.
- `adb devices -l` سرویس محلی ADB را روی پورت 5037 راه انداخت. مالک درخواست USB debugging را پذیرفت. برای جمع‌آوری اطلاعات از `adb -d get-state` و `adb -d shell` با `getprop`، `id`، `getenforce`، `uname`، `getconf`، `/proc/partitions` و پیوندهای by-name استفاده شد. شمارهٔ سریال در مستندات ذخیره نشده است.
- `adb -d reboot download` دستگاه را به Download Mode برد. هیچ فرمان فلش، پاک‌سازی، تغییر قفل یا نوشتن پارتیشن صادر نشد. برای خروج، Samsung نگه‌داشتن هم‌زمان Power و Volume Down حدود ۷ ثانیه را مستند کرده است. [راهنمای Samsung](https://www.samsung.com/us/support/troubleshooting/TSG01212623/)

## نقطهٔ ادامه

گردآوری مرحلهٔ صفر و آزمون رفت‌وبرگشت Download Mode انجام شد. یافته‌های جدید مربوط به Firmware، PIT و بازیابی در [مرحلهٔ یک](stage-1.md) ثبت شده‌اند.

# مرحلهٔ یک — آمادگی بازیابی SM‑T515

تاریخ بررسی ۲۰۲۶-۱۲-۱۲ است. پیشینهٔ دستگاه و پرچم‌های اولیه در [مرحلهٔ صفر](stage-0.md) ثبت شده‌اند.

## Firmware هدف

مرجع کارخانه همان نسخهٔ گزارش‌شده پیش از نصب Linux است. مدل `SM-T515`، CSC فعال `MID`، نسخهٔ AP/BL/CP برابر `T515XXU8CVL1` و CSC بسته `T515OJM8CVC1` است. Samsung FUS در پاسخ بررسی تاریخچه برای همین مدل و CSC، رشتهٔ `T515XXU8CVL1/T515OJM8CVC1/T515XXU8CVL1/T515XXU8CVL1` را تازه‌ترین نسخهٔ پایدار اعلام کرد و برای دریافت، نام `SM-T515_2_20221220115851_1ktwo0584a_fac.zip.enc4` را برگرداند. [فهرست عمومی مستقل همین انتشار](https://samfirm.shop/build/T515XXU8CVL1)

`U8` در نسخهٔ جاری و نسخهٔ هدف یکسان است. شاخص واقعی فیوزها و مقادیر `RP SWREV` از دستگاه خوانده نشده‌اند. برای بازیابی فقط اجزای همان انتشار بررسی می‌شوند. Samsung حداقل مجاز بوت‌لودر را در فیوزهای Rollback Prevention نگه می‌دارد. شاخص‌های داخل AVB بخش دیگری از بررسی هستند و از روی نام BL محاسبه نمی‌شوند. [مستندات Knox دربارهٔ فیوزها](https://docs.samsungknox.com/admin/fundamentals/whitepaper/samsung-knox-mobile-security/system-security/hw-backed-security/) · [مستندات AVB](https://android.googlesource.com/platform/external/avb/+/refs/heads/main/README.md)

## بستهٔ بازیابی و اعتبارسنجی

نسخهٔ رمزگشایی‌شدهٔ `SM-T515_2_20221220115851_1ktwo0584a_fac.zip` با حجم ۳٬۴۴۱٬۶۳۶٬۷۹۳ بایت از Samsung FUS روی HTTPS تهیه و در `.recovery/firmware/` ذخیره شد. `unzip -t` هر پنج عضو ZIP را سالم گزارش کرد. `samloader verify-md5` روی هر پنج TAR پاس شد و محتویات با `bsdtar -tf` فهرست شدند. SHA‑256ها برای تشخیص نسخه و تمامیت محلی ثبت شده‌اند.

| فایل | SHA‑256 |
|---|---|
| ZIP رمزگشایی‌شده | `30d0c7409ca0d3b0912af4592c7aa0e2f898b6187385a1d99b27b843846f0f1b` |
| AP | `4007965a2d765d209b7629d93b624c46902cb5a4993fde9b4c815ca09546af32` |
| BL | `64a7dc2b0e0f473e17a3544ab221cd48539f07eac34b6d99a89e15713d0eef1d` |
| CP | `3413d19732302bf238bd921ccb002c78572d3c4212f434983391cad682fe9e15` |
| CSC | `5d072bb477105e0d78e29ca3ecbb067d4aa1fb1035c504219db6754b26187e62` |
| HOME_CSC | `5573639894df9ea15006e9f6d8e90ab8904e651f8ac52edca645a4d9bed552a4` |
| `boot.img` | `0de3cec5565adf654f24d66376e78370c9e109ac770896132fb1624a76e17440` |
| `recovery.img` | `085d09cde5d566ceb43b47ea9520fb400aa9cd65f7d73bf3a8a904fb165b30a2` |
| `dt.img` | `062ee00b89f2ea645b6e7dd9b2eb704222eae76872dc141be745eb1c3e41c234` |
| `dtbo.img` | `4a5291defb9452f5d5062b88b5ca4204ff5b0d1f76b481e08ef8812e466348dd` |
| `vbmeta.img` | `5abba3a10d1e0a6b522dbbe637bcc58fed714ca77f951275ac01bce9ed8a2035` |
| PIT داخل CSC | `e1e5272059624501e14db09c92eb988a6b71c0841a069a173547391d3de97153` |

- `avbtool calculate_vbmeta_digest` روی بسته مقدار `15e2b5f3d086320aefa8ae1f1c385a6447f33af993e98f93bcc080101fcb5402` داد که با `ro.boot.vbmeta.digest` تبلت یکی است. `vbmeta.img` در AP و BL بایت‌به‌بایت یکی است. AOSP امضای RSA-4096 ریشه، زنجیرهٔ کلیدهای recovery، dtb، dtbo و product و هش boot، sboot و cm را بررسی کرد. امضا و هش دادهٔ recovery، dtb و dtbo هم معتبر بودند. برای AVB یک پیوند محلی از `dtb.img` به `dt.img` ساخته شد تا نام descriptor پیدا شود. این پیوند بخشی از Firmware نیست.
- `GTA3XL_EUR_OPEN.pit` در CSC با ۵۵۷۲ بایت نخست PIT خوانده‌شده یکسان است. نسخهٔ USB مجموعاً ۸۱۹۲ بایت دارد و دادهٔ انتهایی دارد که کاملاً صفر نیست. خروجی هر ۳۸ ورودی در `heimdall print-pit --file` یکسان است.
- `avbtool verify_image` روی دادهٔ خام SYSTEM، VENDOR و PRODUCT به تطابق کامل نرسید. بازبینی درخت نشان داد ریشه، همهٔ سطوح ذخیره‌شده و همهٔ بلوک‌های دادهٔ هر تصویر جز بلوک صفر با دادهٔ امضاشده سازگارند. بلوک‌های sparse خارج از بسته، وقتی به صورت صفر تفسیر شدند، هیچ اختلافی نداشتند. با صفر کردن ۲۵۶ بایت نخست این سه تصویر فقط در بافر خواندن، اجرای کامل همان بررسی AVB با موفقیت پایان یافت. این بازه پیش از superblock فایل‌سیستم ext4 است. منشأ دقیق این بایت‌ها و رفتار فلشر هنگام پردازششان مستقل تأیید نشده است. فایل‌های رسمی تغییری نکردند و خروجی تغییریافته‌ای برای فلش ساخته نشد. خروجی بررسی‌ها در `.recovery/firmware/avb-*.txt` ثبت است. [چیدمان ext4](https://docs.kernel.org/6.6/filesystems/ext4/overview.html)
- AOSP کلید موجود در خود دادهٔ AVB را برای بررسی امضا مصرف کرد. تطابق Digest با دستگاه شاهد جداگانه است. کلید ریشهٔ Samsung از منبع عمومی مستقل بررسی نشد و این آزمون، امضای اختصاصی هر جزء BL/CP یا وضعیت فیوز سخت‌افزاری را تعیین نمی‌کند.

`boot.img` از قالب Android boot image نسخهٔ ۱ با صفحهٔ ۲۰۴۸ بایتی استفاده می‌کند و ۳۳٬۵۵۴٬۴۳۲ بایت ظرفیت BOOT را کامل پر می‌کند. اندازه، قالب و یادداشت AVB برای مرحلهٔ ساخت ثبت شدند.

## ابزارها و منشأ

| ابزار | منشأ و بررسی |
|---|---|
| Heimdall CLI | سورس commit `3997d5cc607e6c603c6e7c0d07e42e9868c62af2` و خروجی نسخهٔ 1.4.2؛ SHA‑256 آرشیو `8e3439b2acf466c672abf84857cc0156ae958bd5e4d02d3ea899216425012e74`، باینری محلی `7e4c8bb60d8393b03c61ab5400ec7bb00ef90e45b653f554580a6a898f171499`. CLI با GCC 16.2.1، CMake 4.5.1 و libusb 1.0.30 میزبان ساخته شد. مسیرهای `detect` و `download-pit` در سورس مرور شدند. [سورس Heimdall](https://github.com/Benjamin-Dobell/Heimdall/tree/3997d5cc607e6c603c6e7c0d07e42e9868c62af2) |
| samloader-rs | سورس نسخهٔ 2.2.0 در commit `4dfea027767f3268e70dc130f169d459bd153cbf`؛ SHA‑256 آرشیو `62592fa903c17795389c68c87d97791e2d9d290f3e85a7752deecfa87d29fbc1`، قفل Cargo برابر `967af0c51f64e01e6fbbe00014b88f0b45313f974c9ce8b942e990ce73911743` و باینری محلی برابر `327c3ea47ee23baaae373ab47c1aec89e8ace4c415dac013ed4c2a13eb351d6c`. ۲۴۱ مدخل رجیستری در قفل دارای checksum هستند. پس از دریافت وابستگی‌ها، ساخت با Rust 1.100.1 و `--offline --locked --release` انجام شد. [سورس samloader-rs](https://github.com/topjohnwu/samloader-rs/tree/4dfea027767f3268e70dc130f169d459bd153cbf) |
| TLS برای FUS | مسیر دریافت دادهٔ upstream با HTTP آغاز می‌شود. در نسخهٔ محلی، URL دانلود به HTTPS تغییر کرد و کلاینت به HTTPS محدود شد. [پچ محلی](../patches/samloader-fus-https.patch) با SHA‑256 برابر `79c40f0757b9e54674474504e74ea5b2fcf9d0b5a8f82a1515ae79f97aea075b` روی سورس تمیز با `--fuzz=0` آزمایش شد. مسیر دانلود مدل و منطقه دریافت می‌کند. IMEI یا شمارهٔ سریال دستگاه به آن داده نشد. |
| avbtool | اسکریپت AOSP در commit `761178607206f4cb2af79ed9eec52d8cbd814adb` با SHA‑256 برابر `e5a664a38db623da00f080219bc0ee60a640a9dc4a872803616fae4938ac749b`. مسیر بررسی با Python و برای عملیات کلید در صورت نیاز با OpenSSL اجرا می‌شود. [سورس AOSP](https://android.googlesource.com/platform/external/avb/+/761178607206f4cb2af79ed9eec52d8cbd814adb/avbtool.py) |
| Smart Switch | راه رسمی Samsung برای خطا هنگام به‌روزرسانی، روی میزبان سازگار با Smart Switch. امکان بازیابی پس از بوت ناموفق آزمایشی روی این مدل اثبات نشده است. [راهنمای Samsung](https://update.kies.samsung.com/SmartSwitchPC_recovery_guide/firmware/emergencyrecovery/) |

GitHub امضای commitهای انتخابی Heimdall و samloader را تأییدشده نشان نداد. دانلود سورس به commit مشخص مقید بود و باینری آمادهٔ این ابزارها مصرف نشد. بازبینی روی مسیرهای استفاده‌شده، درخواست‌های شبکه، تنظیمات ساخت و قفل وابستگی‌ها متمرکز بود. ممیزی کامل وابستگی‌ها انجام نشده است. هیچ ابزاری در مسیر سیستم نصب نشد و قواعد udev تغییر نکرد.

۲۷ آزمون upstream در بسته‌های Odin و PIT با `--release --features samloader-odin/mock` موفق بودند. تلاش اول با release و بدون feature به‌خاطر در دسترس نبودن `MockBackend` برای کد آزمون کامپایل نشد. آزمون‌های mock روی تبلت اجرا نمی‌شوند.

سورس‌ها، ابزارهای ساخته‌شده، PIT و داده‌های دریافت‌شده در `.recovery/` قرار دارند و از Git کنار گذاشته شده‌اند. دستورهای اصلی روی Omarchy، پس از دریافت سورس ثبت‌شده، به این صورت‌اند.

```bash
heimdall_src=.recovery/tools/Heimdall-3997d5cc607e6c603c6e7c0d07e42e9868c62af2
samloader_src=.recovery/tools/samloader-rs-4dfea027767f3268e70dc130f169d459bd153cbf
cmake -S "$heimdall_src" -B .recovery/tools/heimdall-build -G Ninja \
  -DCMAKE_POLICY_VERSION_MINIMUM=3.5 -DDISABLE_FRONTEND=ON -DCMAKE_BUILD_TYPE=Release
cmake --build .recovery/tools/heimdall-build -j 2
patch --fuzz=0 -d "$samloader_src" -p1 < patches/samloader-fus-https.patch
export CARGO_HOME="$PWD/.recovery/tools/cargo-home"
cargo fetch --locked --manifest-path "$samloader_src/Cargo.toml"
cargo build --offline --locked --release --manifest-path "$samloader_src/Cargo.toml" -j 3
"$samloader_src/target/release/samloader" download -m SM-T515 -r MID \
  -v T515XXU8CVL1/T515OJM8CVC1/T515XXU8CVL1 -j 4 -d .recovery/firmware
```

## آزمون واقعی روی Omarchy

1. ابتدا `adb -d reboot download`، سپس `heimdall detect` و `heimdall download-pit --output …` اجرا شد. Heimdall رابط USB را باز کرد، نشست پروتکل را آغاز کرد، PIT را خواند و در پایان از دستگاه درخواست ری‌استارت کرد.
2. فایل PIT دستگاه ۸۱۹۲ بایت با SHA‑256 برابر `e9b384f52032d4783184cfe3b54c8b846918b23b91e4f6a1761ea7117d63dc83` است. PIT شامل ۳۸ ورودی است. ۳۳ نام اندروید و ۳۲ اندازهٔ ثابت با آن تطبیق داده شد. `USERDATA` در PIT شمار بلوک صفر دارد و اندروید اندازهٔ واقعی را نشان می‌دهد.
3. ADB پس از ری‌استارت `sys.boot_completed=1` و همان `orange/unlocked/0` و `T515XXU8CVL1` را گزارش کرد. خواندن دادهٔ خام `BOOT` و `VBMETA` از حساب shell مجاز نبود.
4. ورود سخت‌افزاری نیز آزمایش شد. مالک دستگاه را خاموش کرد، هر دو دکمهٔ صدا را هنگام اتصال کابل گرفت و به صفحهٔ `Downloading…` رسید. USB دوباره `04e8:685d` بود. `samloader detect` مستقیماً از Download Mode مدل `SM-T515`، نسخهٔ BL برابر `T515XXU8CVL1` و CSC `MID` را خواند. رابط تشخیصی وضعیت قفل یا مقادیر فیوز را به خروجی ابزار نداد.
5. `samloader dump-pit` مستقل از Heimdall همان ۸۱۹۲ بایت را خواند. تطابق کامل با `cmp` تأیید شد. ابزار تبلت را ری‌استارت کرد و ADB تکمیل بوت را مجدداً تأیید کرد.

| نام PIT | فایل مورد انتظار | ظرفیت |
|---|---|---:|
| BOOT | `boot.img` | ۳۲ MiB |
| RECOVERY | `recovery.img` | ۴۵ MiB |
| DTB | `dt.img` | ۸ MiB |
| DTBO | `dtbo.img` | ۸ MiB |
| VBMETA | `vbmeta.img` | ۵۱۲ KiB |

## بازیابی پس از بوت ناموفق

- برای نصب فعلی ابتدا [راهنمای بازگشت Ubuntu](stage-5.md) را ببینید. BOOT کارخانه به‌تنهایی ریشه و داده‌های قبلی را بازسازی نمی‌کند.
- اگر فقط پارتیشن مشخصی برای آزمایش نوشته شده، وارد Download Mode شوید، `heimdall detect` و خواندن PIT را اجرا کنید و آن را با PIT ثبت‌شده تطبیق دهید. سپس بازگردانی فقط همان پارتیشن را با فایل همان انتشار و نام دقیق PIT برنامه‌ریزی کنید. پیش از نوشتن، اندازه، SHA‑256 و اثر بر داده‌ها بررسی شود و تأیید صریح گرفته شود. اگر چند پارتیشن تغییر کرده‌اند، سابقهٔ تغییرات تعیین می‌کند کدام فایل‌ها باید به‌صورت هماهنگ برگردند.
- برای بازیابی محدود، گزینهٔ نام‌دار پارتیشن و فایل خام را در Heimdall به کار ببرید. سورس Heimdall در نبود `--repartition` جدول دستگاه را می‌خواند. در samloader 2.2.0 فرستادن آرشیو کامل می‌تواند PIT تعبیه‌شده در آن را خودکار بنویسد، حتی اگر PIT جداگانه در خط فرمان نداده باشید. این رفتار در سورس و آزمون mock دیده شد. [پیاده‌سازی فلش samloader](https://github.com/topjohnwu/samloader-rs/blob/4dfea027767f3268e70dc130f169d459bd153cbf/odin/src/flash.rs)
- برای سناریوی BOOT، فایل تأییدشدهٔ `.recovery/firmware/images/boot.img` و نام `BOOT` در PIT ثبت شده‌اند. بعد از هر بازگردانیِ مجاز، بوت Android، `sys.boot_completed`، نسخهٔ BL و Digest گزارش‌شدهٔ AVB را با مرجع معتبر همان Firmware تطبیق دهید. وارد کردن کل AP می‌تواند `userdata.img` آن را هم وارد طرح فلش کند. فهرست مجاز HOME_CSC را هم باید با فایل‌های واقعی بسته و دامنهٔ بازگردانی تطبیق داد.
- اگر Download Mode در دسترس نبود، کابل داده و درگاه مستقیم USB را بررسی کنید و مسیر دکمه‌های سخت‌افزاری را امتحان کنید. در صورت شکست، بازگردانی از این ابزارهای USB اثبات نشده است و مسیر رسمی Samsung یا مرکز خدمات لازم می‌شود.
- PIT فقط نقشهٔ پارتیشن‌هاست. فایل‌های شخصی و EFS یا دادهٔ کالیبراسیون را بازیابی نمی‌کند. نسخهٔ پشتیبان شخصی و بازخوانی آن پیش از آزمون نوشتنی هنوز بررسی نشده است.

تمام عملیات مستقیم روی تبلت در مرحلهٔ یک به خواندن اطلاعات، خواندن PIT و ری‌استارت محدود بوده‌اند. مسیر نوشتن و بازگرداندن واقعی پارتیشن اجرا نشده است.

## نقطهٔ ادامه

مسیر بازیابی محدود BOOT از دید دسترسی به Download Mode، تطابق PIT، نسخهٔ BL و اعتبارسنجی فایل stock شواهد دارد. بازیابی کاملِ چندپارتیشنی به بررسی رفتار تحت Firmware سامسونگ، منشأ ۲۵۶ بایت و نسخهٔ پشتیبان شخصی وابسته است. مقدار مستقل OEM LOCK و RP SWREV نیز در دست نیست. بوت بومی بعدی در [مرحلهٔ دو](stage-2.md) مستند است.

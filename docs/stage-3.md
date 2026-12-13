# مرحلهٔ ۳ — درایورهای برد، شبکه و SSH

## لمس، ری‌استارت و USB

- کرنل از درخت ثبت‌شده در [راهنمای ساخت](../README.md#source-inputs) است. چهار پچ USB SoC با شناسه‌های `20261125145458.2594179-2` تا `-5` و پچ برد `20261125-gta3xllte-usb-battery-v3-1-2ef962bf5423` روی آن اعمال شدند. سورس نسخهٔ پایه هنوز شمار ثابت PHY دارد. اصلاح `n_phy_cfg` به نسخه‌ای مربوط است که از شمار پویا استفاده می‌کند. [سری SoC](https://lore.landau.one/lkml/20261125145458.2594179-1-virag.david003%40gmail.com/T/) · [سری برد](https://lkml.indiana.edu/hypermail/linux/kernel/2611.3/05370.html)
- فایل `drivers/input/touchscreen/fts1ba90a.c` از commit `fc00f9f2fad40220e00073549b8c1ff10a01cdad` با SHA‑256 برابر `ef9abbaa7d73b80b8b297617284a806405f0080c081d04e7d192f0296d2777d8` است. تنظیمات ساخت در [پچ درایور](../patches/gta3xllte-fts-driver-build.patch) و تنظیمات برد در [پچ Device Tree](../patches/gta3xllte-touchscreen.patch) ثبت شدند. [سورس درایور](https://github.com/Mollomm1/linux-exynos7885/blob/fc00f9f2fad40220e00073549b8c1ff10a01cdad/drivers/input/touchscreen/fts1ba90a.c)

در آزمون RAM اولیه رویدادهای چندلمسی و BTN_TOUCH دریافت شد. روی Ubuntu خروجی Wayland قابلیت touch را اعلام کرد و مالک با کیبورد تعامل داشت. کیفیت مختصات و تأخیر هنوز اندازه‌گیری نشده‌اند. شناسایی CDC ACM و انتقال SSH روی آن آزموده شده است. این شاهدی برای USB Host نیست.

## مسیر Wi-Fi

[کرنل](../boot/build-kernel.sh) درایورهای ACPM و mailbox و ماژول‌های SCSC را با [قطعهٔ Device Tree](../boot/wifi-active.dtsi) می‌سازد. [بسته‌بند](../boot/package.sh) دادهٔ FVP را از BOOT رسمی و فایل‌های MX140 را از VENDOR خام استخراج می‌کند. اندازهٔ FVP برابر ۱۲٬۲۸۸ بایت و آغاز آن در BOOT برابر ۱۵٬۸۰۵٬۳۷۶ است. نوع بسته‌بندی ساختارهای ارتباطی برای Firmware اهمیت دارد. رفع خطای EILSEQ و اندازه‌های مرجع در [پژوهش](RESEARCH.md#53-wi-fi-bring-up) آمده‌اند.

[پیش‌آزمون](../boot/wifi-preflight) فقط وضعیت inert و اعتبار Firmware را بررسی می‌کند. [فعال‌سازی](../boot/wifi-active) وضعیت PMU، ریل مشترک و بیداری CP را پیش از اتصال FVP، آماده‌سازی ولتاژ و حافظه و شروع رادیو کنترل می‌کند. نشانهٔ آماده‌نبودن ریل مشترک را دور نزنید. [توقف](../boot/wifi-stop) وضعیت ماندهٔ پس از خاموش شدن را بررسی می‌کند. در آزمایش‌های اولیه پس از panic توان رادیو گاهی باقی ماند. کار هم‌زمان مودم و رادیو تأیید نشده است.

[واحد systemd](../boot/systemd/sm-t515-wifi.service) روی نصب داخلی، آماده‌سازی و اجرای wpa_supplicant را مدیریت می‌کند. DHCP با [networkd](../boot/systemd/10-wlan.network) مستقل است. در آزمون eMMC اتصال داخلی، DNS، همگام‌سازی ساعت، نصب بسته و SSH کلیدی تکرار شدند. نشانی DHCP پس از ری‌استارت تغییر کرد. استفادهٔ درایور از آدرس تصادفی هنگام نبود آدرس معتبر یکی از فرضیه‌هاست.

[راه دسترسی](../resume.md) پین میزبان را کنترل می‌کند. توقف یا تغییر واحد یا ماژول شبکه بدون مسیر مستقل برای بازگشت می‌تواند SSH را قطع کند. فایل‌های برد و ماژول‌ها را با BOOT و ریشهٔ همان انتشار بازیابی کنید.

## منشأ و مجوز SCSC

منشأ مستقیم فایل‌های پچ‌شده، درخت Linux 6.15 پورت T510 در `Mollomm1/linux-exynos7885@fc00f9f2fad40220e00073549b8c1ff10a01cdad` است. در مقایسهٔ Git blob با درخت Android هم‌خانواده `samsung-exynos7904-devs/android_kernel_samsung_gta3xl@03c5c9aa790ef39b88b25f37182404b64dc64246`، هر ۱۲ مسیر SCSC حاضر بودند. `mib_text_convert.c` یکسان بود و ۱۱ فایل دیگر فرق داشتند. این تطبیق نزدیکی خانوادهٔ سورس را نشان می‌دهد و انتشار رسمی سامسونگ برای همین بازبینی را تعیین نمی‌کند. [مرجع پورت](https://github.com/Mollomm1/linux-exynos7885/tree/fc00f9f2fad40220e00073549b8c1ff10a01cdad) · [درخت Android](https://github.com/samsung-exynos7904-devs/android_kernel_samsung_gta3xl/tree/03c5c9aa790ef39b88b25f37182404b64dc64246)

در آرشیو مرجع، `COPYING` و متن GPLv2 بررسی شدند. `COPYING` در درخت Android نیز با شناسهٔ Git ثبت‌شده تطبیق داشت. در شاخه‌های SCSC بررسی‌شده، فایل مجوز مستقل پیدا نشد. سرآیند ۱۲ فایل پچ‌شده اعلان مالکیت Samsung Electronics و عبارت حفظ حقوق دارند و شناسهٔ SPDX یا مجوز صریح همان فایل‌ها پیدا نشد. ماژول‌های SCSC در سورس عبارت‌های `MODULE_LICENSE("GPL")` و `MODULE_LICENSE("GPL and additional rights")` دارند. طبق قواعد Linux این اعلان جای مجوز سورس را نمی‌گیرد. دو فایل ACPM و پلتفرم خارج از SCSC صراحتاً `GPL-2.0-only` هستند. پاسخ مرکز رسمی سامسونگ برای جست‌وجوی مدل قابل دسترسی نبود و مجوز نسخهٔ دقیق SCSC احراز نشد. [قواعد مجوز Linux](https://docs.kernel.org/process/license-rules.html#module-license) · [مرکز سورس سامسونگ](https://opensource.samsung.com/)

پچ کامل، ماژول‌ها و Firmware فقط در بستهٔ خصوصی هستند. [جدول مجوزها و هش پچ](../patches/README.md) برای بازسازی لازم است.

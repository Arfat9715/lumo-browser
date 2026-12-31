# Lumo Browser installer (NSIS)

- `lumo.nsi` — installer script: per-user install (admin লাগে না),
  ` %LOCALAPPDATA%\Programs\Lumo Browser`-এ বসে, desktop + start-menu
  shortcut, default-browser প্রস্তাব (জোর নয় — Windows Settings খুলে দেয়,
  user নিজে বাছে), uninstall-এ browsing data রাখা/মোছার পছন্দ।
- `lumo.ico` — logo থেকে তৈরি multi-size icon (`make-ico.py` দিয়ে আবার
  বানানো যায়: `python3 make-ico.py`)।
- Build: `makensis /DVERSION=0.1.0 /DBUILD_DIR=<build output ফোল্ডার> lumo.nsi`
  Version placeholder দিয়ে release নয়।
- `STUB-PROGRESS-UI.md` — stub installer-এর download progress screen-এর
  design নোট (সংখ্যার লাইন, অবস্থা অনুযায়ী লেখা, রঙ) — stub-এ বসানোর জন্য।

## Design

Mockup: `../../design/installer.html` (Welcome → Download → Installing →
শেষে "Lumo খুলো" + default browser প্রস্তাব)। NSIS installer-এ তার
NSIS-সম্ভব রূপ বসানো: solid cream/orange (gradient নয়), logo-সহ
`welcome.bmp` বাম প্যানেল (welcome/finish), `header.bmp` উপরে ডানদিকে,
cream পেছনের রঙ, Segoe UI font, সহজ ইংরেজি লেখা, finish-এ
"Open Lumo Browser now"। ছবি দুটো আবার বানাতে:
`python3 make-installer-art.py` (brand logo থেকে)।

**সৎ সীমা:** NSIS/MUI2 জানালা Windows-এর পুরনো ধাঁচের — mockup-এর গোল
কোণ, মোটা গোল progress bar, stat card হুবহু NSIS-এ সম্ভব নয়।
হুবহু ওই সুন্দর UI চাইলে পরে Tauri-র মতো custom installer app লাগবে;
তাতে installer size বাড়বে (কয়েক MB) আর আলাদা test লাগবে। এখন
NSIS-ই ছোট, নিরাপদ, পরীক্ষিত পথ — সিদ্ধান্ত পরে নেওয়া যাবে।
- `lumo-stub.nsi` — ছোট stub (online) installer script, নিচে বিস্তারিত।
- `Lumo-Browser-Setup-Stub-0.0.0-placeholder.exe` — placeholder config দিয়ে
  compile করা test stub (3,207,983 byte ≈ 3.21 MB)। চালালে installer UI
  (welcome + showcase) দেখা যাবে, Install চাপলে download না করে
  "এখনো তৈরি নয়" বার্তা দেখাবে — আসল package এখনো নেই বলে। Release নয়।
- `assets/` + `make-showcase-assets.py` — stub-এর ভেতরের আসল UI সম্পদ:
  hi-res welcome/header, 5টা showcase slide (design preview + credit),
  Noto Sans + Bengali font, new-tab background, logo pack।

## ছোট stub installer — download করে install

Chrome/Firefox-এর মতো ছোট setup ফাইল: user ছোট EXE নামায়, চালালে ভেতরে
আসল full installer (`Lumo-Browser-Setup-<version>.exe`) GitHub Release থেকে
download হয়ে install হয়। Browser-এর ফাইল stub-এর ভেতরে থাকে না।
আরাফাতের চাওয়ায় stub এখন 3.21 MB (3–4 MB শ্রেণি) — ফাঁকা padding দিয়ে
নয়, installer UI-এর আসল সম্পদ দিয়ে: hi-res welcome/header ছবি,
showcase slide, বাংলা font, new-tab background আর logo pack
(`assets/`, install সফল হলে background/logo/font বসে যায়)।
সৎ নোট: showcase ছবিগুলো অনুমোদিত design preview; আসল release-এর
আগে আসল browser screenshot দিয়ে বদলে দিতে হবে।

কীভাবে কাজ করে (`lumo-stub.nsi`):

1. Welcome পেজে পরিষ্কার লেখা: কত বড় download হবে, internet লাগবে,
   admin password লাগবে না।
2. Download: progress bar + status, **Cancel** কাজ করে। ব্যর্থ হলে সহজ
   ভাষায় error + **Retry**। Pause/resume নেই (NSIS-এর built-in NSISdl
   plugin তা পারে না) — Retry মানে শুরু থেকে আবার download। ধীর
   internet-এ resume সত্যিই দরকার হলে পরে NScurl plugin ভাবা যাবে,
   বাইরের plugin-এর বিশ্বাস/hash যাচাই করে তবেই।
3. **SHA-256 যাচাই:** download শেষে Windows-এর `certutil` দিয়ে hash
   মেলানো হয়। মিললেই install; না মিললে ফাইল মুছে থেমে যাবে, আবার
   download-এর প্রস্তাব দেবে — ভুল/নষ্ট ফাইল কখনো install হবে না।
4. Install: full installer চুপচাপ (`/S`) চলে, শেষে "Start Lumo Browser"
   পছন্দ। Default-browser প্রস্তাব প্রথমবার Lumo খুললে popup-এ আসবে।
   সফল হলে download করা package মুছে ফেলা হয়।

**সিদ্ধান্ত — pinned version, "সবসময় latest" নয়:** stub নির্দিষ্ট version-ই
নামাবে, আর সেই ফাইলের SHA-256 stub-এর ভেতরে বসানো থাকবে। "Latest"
নামালে কোন ফাইল আসবে আগে জানা যায় না, ফলে hash যাচাই অর্থহীন হয়।
নতুন version এলে নতুন stub compile করতে হবে (ছোট কাজ)। Signing
certificate এলে signed manifest দিয়ে "latest" ভাবা যাবে।

**Config:** download ঠিকানা compile-এর সময় বসে —
`https://github.com/<owner>/<repo>/releases/download/<tag>/<package file>`।
Owner/repo এখনো ঠিক হয়নি, তাই script-এ placeholder আছে এবং guard
বসানো: placeholder/hash না বসিয়ে compile করা EXE download শুরুই করবে না।
আসল release-এ:

```
makensis /DVERSION=0.1.0 /DVERSION4=0.1.0.0 /DGITHUB_OWNER=<owner> ^
  /DGITHUB_REPO=<repo> /DEXPECTED_SHA256=<full installer-এর SHA-256> ^
  /DPACKAGE_SIZE_TEXT="about <আসল আকার> MB" lumo-stub.nsi
```

**Download source — সৎ নোট:** GitHub Release-এ ফাইল রাখা ফ্রি, আর stub
সেখান থেকেই নামাবে। কিন্তু repo public হলে (ফ্রি Actions/release-এর জন্য
সেটাই পথ) AGPL-3.0 অনুযায়ী প্রতিটা release-এর সঙ্গে ঠিক সেই version-এর
পুরো source-ও প্রকাশ করতে হবে (`../../LICENCE-CHECK.md` §5) — এটা
বাধ্যবাধকতা, পছন্দ নয়। Stub-এর hash যাচাই নিশ্চিত করে ফাইলটা ঠিক ফাইল
কিনা; publisher কে, তা নিশ্চিত করে শুধু code-signing certificate।

**SmartScreen:** stub-ও unsigned, download করা full installer-ও unsigned —
warning আসতে পারে (নিচের অংশ দেখো)। Stub চালাতে **More info → Run
anyway** লাগতে পারে। এটা website-এ আগেই সৎভাবে লিখে দিতে হবে।

**Offline বিকল্প সবসময় থাকবে:** full installer
(`Lumo-Browser-Setup-<version>.exe`) আলাদা download হিসেবে release পেজে
থাকবে — internet ছাড়া install, একই ফাইল অনেক PC-তে, বা ধীর internet-এ
বারবার download এড়াতে। Stub শুধু সুবিধার রাস্তা, একমাত্র রাস্তা নয়।

শুধু 64-bit Windows; 32-bit হলে stub পরিষ্কার বার্তা দিয়ে থামবে।

## SmartScreen warning — সৎ কথা (website-এও এভাবেই লিখতে হবে)

Lumo Browser-এর এখন code-signing certificate নেই, তাই Windows
**"Windows protected your PC / unknown publisher"** warning দেখাবে।
এটা লুকানোর কিছু নেই — নতুন, unsigned software-এ এটাই স্বাভাবিক।

Install করতে: **More info → Run anyway** চাপুন।

নিজে যাচাই করতে চাইলে download করা ফাইলের **SHA-256 hash** মিলিয়ে নিন
(website/release পেজে প্রকাশিত hash-এর সঙ্গে):

```powershell
Get-FileHash .\Lumo-Browser-Setup-<version>.exe -Algorithm SHA256
```

Hash না মিললে ফাইলটা চালাবেন না — আবার download করুন।
Donation এলে signing certificate কেনা প্রথম খরচের তালিকায় আছে,
তখন এই warning ধীরে ধীরে কমবে (CHROMIUM-BASE-PLAN.md §5)।

## যা যাচাই হয়েছে
- 2026-12-31: NSIS 3.09 (`makensis`) দিয়ে dummy `lumo.exe` বসিয়ে script
  compile পাশ করেছে, test installer তৈরি হয়েছে (সেটা কোথাও upload হয়নি,
  শুধু syntax প্রমাণ)। আসল Windows-এ install চালিয়ে দেখা হয়নি।
- 2026-12-31 (design বসানোর পর আবার): Ubuntu NSIS 3.09 package extract করে
  dummy `lumo.exe` দিয়ে compile পাশ — header/welcome bitmap, রঙ, font সব
  গৃহীত হয়েছে, test EXE তৈরি হয়েছিল /tmp-তে, মুছে ফেলা হয়েছে, upload হয়নি।
  জানালা চোখে দেখা (Windows-এ চালিয়ে) এখনো বাকি।
- 2026-12-31: stub script (`lumo-stub.nsi`) একই `makensis` দিয়ে warning
  ছাড়া compile পাশ করেছে — placeholder EXE 219,941 byte (≈0.21 MB),
  PE32 Windows executable। Dummy owner/repo/version/hash বসিয়ে compile-ও
  পাশ করেছে (সেই test EXE মুছে ফেলা হয়েছে)। Hash মেলানোর logic
  simulation-এ যাচাই হয়েছে (ছোট/বড় হাতের, space-সহ পুরনো certutil
  output, ভুল hash ধরতে পারা)। আসল Windows-এ stub চালিয়ে download →
  hash → install দেখা হয়নি — আসল package-ই এখনো নেই।

## যাচাই বাকি (আসল build এলে)
- [ ] `lumo.exe` নাম ঠিক কিনা (build output-এ আসল exe-র নাম)
- [ ] User data ফোল্ডারের আসল পথ (`USER_DATA_DIR` define)
- [ ] Install → চালু → shortcut → default browser তালিকায় Lumo → uninstall
      (data রেখে ও মুছে, দুইভাবেই) — নিজের Windows PC-তে হাতে test
- [ ] Browser চলমান অবস্থায় uninstall-এর আচরণ
- [ ] Stub: আসল package GitHub Release-এ তুলে আসল owner/repo/hash বসিয়ে
      compile, তারপর Windows-এ download (progress/Cancel/Retry) → hash
      যাচাই (ঠিক ও ইচ্ছে করে ভুল hash, দুটোই) → silent install → Lumo চালু
- [ ] Stub-এ SmartScreen আচরণ (stub ও download করা installer, দুটোতেই)

# Lumo Browser — Windows default-browser popup (first-run)

তারিখ: 2026-12-31 · নির্দেশ: Windows-এ Lumo প্রথম খুললে "default browser
করো" popup আসবে, এক click-এ default করার ব্যবস্থা, **জোর করে নয়**।
Design: `../../../design/default-browser.html` · Config: `default-browser.json`
· Registration: `../../installer/lumo.nsi`

> **সৎ অবস্থা:** এটা plan + config + design। Popup-এর আসল কোড (C++ patch)
> এখনো লেখা হয়নি, compile-test হয়নি — Chromium source এই VM-এ নেই।
> কোনটা config, কোনটা patch, কোনটা base এলে যাচাই — নিচে আলাদা করে লেখা।

## 1. Windows-এর আসল নিয়ম (যাচাই করা, 2026-12-31)

- **কোনো app নিজে থেকে জোর করে default হতে পারে না।** Windows 10/11-এ
  default বদলানো শুধু Windows-এর নিজের Settings UI দিয়েই হয়; user-এর
  পছন্দ hash দিয়ে সুরক্ষিত, registry সরাসরি লিখলে Windows তা মানবে না /
  ফিরিয়ে দেবে। Registry hack, UserChoice hash নকল, UCPD bypass — **এগুলো
  Lumo কখনো করবে না** (ভাঙে, antivirus ধরবে, বিশ্বাস নষ্ট হবে)।
- আসল পথ: **Settings → Apps → Default apps → Lumo Browser → Set default**।
  Windows 11-এ এই এক "Set default" click-এ সাধারণত `http`, `https`,
  `.htm`, `.html` — চারটাই Lumo-র হয়ে যায় (EEA অঞ্চলে আরও কিছু type
  যুক্ত হতে পারে, browser সেগুলোতে register করা থাকলে)।
- App যেটা পারে: **Settings-এর ঠিক জায়গাটা খুলে দেওয়া** —
  `ms-settings:defaultapps` (সাধারণ Default apps পেজ), আর Windows 11
  (21H2/22H2-তে 2023-04 update-এর পর থেকে, 23H2+) হলে সরাসরি Lumo-র
  নিজের পেজ: `ms-settings:defaultapps?registeredAppUser=Lumo%20Browser`
  (per-user install বলে `registeredAppUser`; নামটা HKCU
  `Software\RegisteredApplications`-এর value নামের সঙ্গে হুবহু মিলতে হবে)।
  পুরনো Windows-এ parameter উপেক্ষা হয়ে সাধারণ পেজ খুলবে — তখন user
  তালিকা থেকে Lumo বেছে নেবে। তাই popup-এ ধাপটা সহজ ভাষায় লেখা থাকবে।
- অর্থাৎ সৎ হিসাব: **Lumo-র popup-এ ১ click (Settings খোলে) + Windows
  Settings-এ ১ click (Set default) = মোট ২ click।** এক click-এ পুরোটা
  Windows হতে দেয় না — Chrome/Firefox/Brave সবার জন্যই একই নিয়ম।
  Popup-এর লেখায় এটা লুকানো হবে না।
- তালিকায় নাম উঠতে হলে installer-কে আগে register করতে হয় (নিচে §4):
  `StartMenuInternet` canonical নাম, `Capabilities` (ApplicationName,
  URLAssociations http/https, FileAssociations .htm/.html), ProgID
  (`LumoHTML` → `lumo.exe -- "%1"`), আর `RegisteredApplications`-এ নাম।
  Registration না থাকলে Settings-এর তালিকায় Lumo আসবেই না।

## 2. Chromium-এর নিজের ব্যবস্থা — আমরা কোনটা নেব

Chromium-এ আগে থেকেই আছে: startup-এ default কিনা পরীক্ষা
(`shell_integration` / `default_browser_prompt`), না হলে infobar prompt
("Make default"), click করলে Windows-এ `ShowMakeChromeDefaultSystemUI`
→ একই `ms-settings:defaultapps?registeredAppUser=…` deep link খোলে।
Pref: `browser.check_default_browser`। নতুন Chromium-এ modal dialog
surface-এর feature flag-ও আছে, কিন্তু default infobar-ই।

**Lumo-র সিদ্ধান্ত:** নিজের design-এর first-run popup (mockup অনুযায়ী),
Chromium-এর infobar নয় — কারণ নির্দেশ হলো Lumo-র নিজের সহজ ভাষা/design,
আর "এখন নয়" দিলে কবে আবার বলবে সেটা আমাদের নিয়মে চলবে (§3), Chromium-এর
nag-নিয়মে নয়। এজন্য `privacy/initial_preferences.json`-এ
`check_default_browser: false` **ইচ্ছে করেই** রাখা — নইলে দুটো prompt
একসঙ্গে আসবে। ভেতরের পরীক্ষা আর Settings খোলার কাজে Chromium-এর
shell-integration কোডই ব্যবহার হবে (নতুন করে লেখা নয়)।
Fallback: patch তৈরি না হলে v1-এ শুধু pref `true` করে Chromium infobar
চালু করা যায় — তখন design মিলবে না, এটা সৎভাবে জানাতে হবে।

## 3. Popup-এর নিয়ম (জোর নয় — এটাই মূল শর্ত)

কখন দেখাবে — সব শর্ত একসঙ্গে মিললে তবেই:
- Windows-এ installed build (portable/zip চালালে নয় — registration নেই,
  popup দেখালে Settings-এ Lumo পাওয়া যাবে না; তখন Settings পেজে নোট থাকবে)।
- Lumo এখন default নয় (http/https handler পরীক্ষা করে; ইতিমধ্যে default
  হলে কখনোই নয়)।
- প্রথম চালু (নতুন profile), প্রথম window/new-tab তৈরি হওয়ার পরে —
  welcome/import dialog-এর ওপরে নয়, কাজের মাঝখানে হঠাৎ নয়।
- Policy/managed অবস্থায় নয়।

বোতাম:
- **"Default করো"** → deep link-এ Windows Settings-এর Lumo পেজ খোলে
  (§1)। Popup বন্ধ হয়ে ছোট নির্দেশ থাকে: "Settings-এ **Set default**
  চাপো।" Lumo-তে ফিরে এলে (focus) আবার পরীক্ষা: default হয়ে গেলে ছোট
  ধন্যবাদ/checkmark, আর কখনো জিজ্ঞেস নয়। না হলে "এখন নয়" হিসেবেই গণনা —
  loop করে আবার popup নয়।
- **"এখন নয়"** (বা ✕ / Esc) → মনে রাখা হবে। আবার সর্বোচ্চ **৭ দিন পরে**,
  মোট **সর্বোচ্চ ৩ বার**; তারপর নিজে থেকে আর কখনো নয়।
- ছোট link **"আর কখনো দেখিও না"** → সঙ্গে সঙ্গে স্থায়ী বন্ধ।
- মনে রাখা: Local State pref-এ (profile-ভিত্তিক নয়, যাতে দ্বিতীয় profile
  আবার না জিজ্ঞেস করে) — `lumo.default_browser_prompt.*`
  (count, last_shown, never_again)। এই pref গুলো patch-এ register করতে
  হবে; এখন শুধু নাম/config (`default-browser.json`)।
- যেকোনো সময় নিজে করতে চাইলে: **Settings → Default browser →
  Make default** সবসময় থাকবে (Chromium-এর নিজের পেজ, branding মিলিয়ে)।
- Installer-এর প্রস্তাবের সঙ্গে মিল: installer-এ checkbox আছে (default
  **unchecked** — প্রথম-খোলা popup-ই মূল প্রস্তাব, দুবার জোর নয়)।
  Installer থেকে Settings-এ গিয়ে default করে ফেললে প্রথম চালুতে popup
  আসবেই না (আসল অবস্থা পরীক্ষা করে দেখানো হয়)।

## 4. Installer registration (`lumo.nsi` — আছে, এবার সম্পূর্ণ করা হলো)

আগে থেকেই ছিল: `StartMenuInternet\LumoBrowser` (+ DefaultIcon,
shell\open\command), `Capabilities` (ApplicationName/Description,
URLAssociations http/https → `LumoHTML`, FileAssociations .htm/.html),
ProgID `HKCU\Software\Classes\LumoHTML`, `RegisteredApplications`
"Lumo Browser", uninstall-এ সব মোছা।

2026-12-31 যোগ হলো:
- `Capabilities\ApplicationIcon` আর `Capabilities\StartMenu`
  (`StartMenuInternet` = `LumoBrowser`) — Microsoft-এর registration
  কাঠামোর বাকি অংশ, যাতে তালিকায় icon/নাম ঠিক আসে।
- ProgID-তে `FriendlyTypeName`।
- Installer-এর Settings খোলা এখন generic পেজ নয়, সরাসরি Lumo-র পেজ:
  `ms-settings:defaultapps?registeredAppUser=Lumo%20Browser`।
- Registration-এর পর `SHChangeNotify(SHCNE_ASSOCCHANGED)` — Windows-কে
  জানানো যে association বদলেছে, নইলে Settings-এর তালিকা পুরনো থাকতে পারে।
- Checkbox default unchecked (§3-এর কারণে)।

ইচ্ছে করে register করা হয়নি: `.pdf`, `.svg`, `ftp` ইত্যাদি — v1-এ শুধু
browser-এর মূল চারটা (http/https/.htm/.html), অন্য app-এর জায়গা দখল নয়।
পরে চাইলে আলাদা সিদ্ধান্তে যোগ হবে।

⚠️ `lumo.nsi` বদলের পর এই VM-এ `makensis` নেই বলে syntax compile-test
করা যায়নি (আগের version পাশ করেছিল)। Build machine-এ প্রথম কাজ:
`makensis` চালিয়ে যাচাই, তারপর আসল Windows-এ install → Settings তালিকায়
Lumo → Set default → link Lumo-তে খোলে কিনা, হাতে test।

## 5. কোনটা config / patch / base এলে যাচাই

| অংশ | ধরন | অবস্থা |
|---|---|---|
| Installer registration + deep link | config (NSIS) | লেখা হয়েছে; makensis + Windows test বাকি |
| `check_default_browser: false` | config (initial_preferences) | বসানো; pref key যাচাই বাকি |
| Popup-এর নিয়ম/ধ্রুবক (৭ দিন, ৩ বার, deep link) | config (`default-browser.json`) | লেখা; কোড না পড়লে নিজে কিছু করে না |
| First-run popup dialog (design অনুযায়ী) | **C++ patch লাগবে** | লেখা হয়নি |
| `lumo.default_browser_prompt.*` pref registration | **C++ patch লাগবে** | লেখা হয়নি |
| Focus-এ ফিরে default পরীক্ষা + ধন্যবাদ | **C++ patch লাগবে** | লেখা হয়নি |
| Chromium shell-integration নাম মেলানো | patch/config যাচাই | base এলে দেখতে হবে ↓ |

Base (ungoogled-chromium pinned version) এলে যাচাই:
1. `default_browser_prompt` / `shell_integration_win` / `shell_util`
   ungoogled-এ অক্ষত আছে কিনা।
2. Chromium-এর নিজের registration নাম (BrowserDistribution /
   `GetApplicationName`) installer-এর নামের সঙ্গে মেলে কিনা —
   "Lumo Browser" / canonical `LumoBrowser` / ProgID `LumoHTML`।
   না মিললে deep link Lumo-র পেজে যাবে না (সাধারণ পেজে পড়বে) আর
   Settings-এর "Make default" ভুল নাম খুঁজবে — তখন distribution
   constant patch করে মেলাতে হবে। **এটাই সবচেয়ে ঝুঁকির জায়গা।**
3. Windows 10, Windows 11 (পুরনো ও নতুন update), EEA/অ-EEA — প্রতিটায়
   popup → Settings → Set default → http/https/.htm/.html সব Lumo কিনা।
4. "এখন নয়" ৩ বার / "আর কখনো নয়" / ইতিমধ্যে default / portable —
   কোনো অবস্থাতেই বাড়তি nag আসে কিনা।

## সূত্র (2026-12-31 দেখা)

- Microsoft: "Launch the Default Apps settings page" —
  https://learn.microsoft.com/en-us/windows/apps/develop/launch/launch-default-apps-settings
  (`registeredAppUser` = per-user, নাম RegisteredApplications থেকে)
- Microsoft: Default Programs registration কাঠামো —
  https://docs.microsoft.com/en-gb/windows/win32/shell/default-programs
- Chromium source: `chrome/browser/ui/startup/default_browser_prompt.cc`,
  `chrome/browser/shell_integration_win.cc`, `chrome/installer/util/shell_util.cc`
  (Win11-এ `ms-settings:defaultapps?registeredAppUser/Machine=` deep link)

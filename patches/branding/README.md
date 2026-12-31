# Branding — Lumo Browser / Arafat Labs

ধরন: config + script। Compile-test হয়নি (Chromium source নেই)।

- নাম: **Lumo Browser**, company: **Arafat Labs**, logo: `../../brand/lumo-logo.png`
  (+ 16/32/48/96/128/256/512 size, `lumo-logo.svg`)। Solid colour, gradient নয়।
- `BRANDING.lumo` — Chromium-এর BRANDING ফাইলের Lumo সংস্করণ।
- `apply-branding.py` — BRANDING + icon বসায়, যা পায় না তা report করে।
- `../0001-branding.patch` — একই কাজের diff রূপ (script-টাই বেশি নির্ভরযোগ্য)।

Base এলে যাচাইয়ের তালিকা:
1. Window title, About পেজ (`chrome://version`, About Lumo), taskbar icon,
   Alt-Tab, shortcut icon, installer icon — সব জায়গায় Lumo নাম/logo কিনা।
2. `chrome/app/chromium_strings.grd`-তে থেকে যাওয়া "Chromium" লেখা —
   credit হিসেবে থাকা ঠিক আছে (BSD), product নাম হিসেবে নয়।
3. Windows `.ico` (16–256 multi-size) — `installer/make-ico.py` দিয়ে তৈরি
   `installer/lumo.ico` build tree-র ঠিক জায়গায় বসানো।
4. About → credits পেজে Chromium/ungoogled/BrowserOS/adblock-rust/SearXNG/
   Phosphor credit (design/about.html অনুযায়ী)।

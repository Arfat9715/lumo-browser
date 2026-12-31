# Extension sources — Chrome Web Store + Edge Add-ons + Developer mode

ধরন: **integration নোট + config খসড়া** (`extension-sources.json`)। কোড লেখা
হয়নি, compile-test হয়নি — Chromium base এলে যাচাই লাগবে (নিচে তালিকা)।
তারিখ: 2026-12-31 · Lumo Browser · Arafat Labs · কিছু upload করা হয়নি।

> এই ফোল্ডার আলাদা রাখা হয়েছে যাতে Chrome Web Store install নিয়ে কাজ করা
> অন্য অংশের (`../extension/` = Ask Pip preload, আর Chrome store install-এর
> কাজ) সঙ্গে সংঘাত না হয়। এখানে শুধু: **দুটো store source, Edge-এর সীমা,
> Developer mode (zip upload / unpacked load), নিরাপত্তা।**

## সিদ্ধান্ত (আরাফাতের নির্দেশ)

1. Chrome Web Store-এর extension চলবে (আলাদা কাজ চলছে)।
2. **Microsoft Edge Add-ons-এর extension-ও চলবে।**
3. **Developer mode থাকবে** — কেউ নিজের বানানো extension **zip upload**
   করে বা **unpacked folder load** করে চালাতে পারবে।
4. Developer mode **default OFF**; চালু করতে গেলে সতর্কবার্তা; অজানা
   extension = ঝুঁকি, permission আগেই দেখানো হবে।

## যাচাই করা তথ্য (web research, 2026-12-31)

### Edge extension Chromium browser-এ চলবে কিনা — হ্যাঁ, তবে শর্তসহ

- Edge নিজেই Chromium-ভিত্তিক; Edge Add-ons আর Chrome Web Store দুটোতেই
  একই **CRX প্যাকেজ format**, একই `manifest.json`, প্রায় একই extension
  API। Developer-রা একই ZIP দুই store-এ জমা দেয়। তাই Edge store-এর
  extension Lumo-তে (Chromium base) চলার কথা — এটা format-এর দিক থেকে
  সত্যি।
- **কিন্তু Edge Add-ons website থেকে সরাসরি "Get" বোতামে install Lumo-তে
  কাজ করবে কিনা নিশ্চিত নয়।** ওই বোতাম Edge browser-এর নিজের install
  ব্যবস্থার সঙ্গে বাঁধা; অন্য Chromium browser-এ site বোতাম বন্ধ রাখতে
  বা "Edge download করুন" দেখাতে পারে। এটা **base build এলে আসল browser-এ
  পরীক্ষা করে** জানতে হবে — এখন প্রতিশ্রুতি দেওয়া যাবে না।
- বিকল্প রাস্তা জানা আছে: Edge store-এর CRX download/update ঠিকানা
  `https://edge.microsoft.com/extensionwebstorebase/v1/crx`
  (Microsoft-এর নিজের documentation-এ আছে; Chrome-এরটা
  `https://clients2.google.com/service/update2/crx`)। দুটোই একই
  update-protocol পরিবারের। অর্থাৎ extension ID জানা থাকলে CRX নামিয়ে
  install prompt / drag-drop দিয়ে বসানো যায় — ungoogled-chromium-এ
  Chrome store-এর CRX ঠিক এভাবেই বসে (তাদের FAQ-তে লেখা)।
- **Signature-এর সীমা:** আসল Chrome Windows/Mac-এ store-এর বাইরের CRX
  সরাসরি install আটকায় (`CRX_REQUIRED_PROOF_MISSING` error) — store-এর
  প্রমাণ (proof) ছাড়া নেয় না। ungoogled-chromium-এ এই বাধা পেরোনোর
  পরিচিত উপায়: `chrome://flags/#extension-mime-request-handling` →
  **Always prompt for install**, অথবা Developer mode চালু করে
  `chrome://extensions`-এ CRX **drag-drop**। Edge store-এর সই করা CRX
  Lumo-র Chromium proof-যাচাইয়ে পাশ করবে কিনা **base এলে যাচাই** —
  না পাশ করলে উপরের flag/drag-drop রাস্তাই ভরসা।
- **Auto-update নিজে থেকে হবে না।** ungoogled-chromium Google-এর update
  service সরিয়ে দেয়, তাই store থেকে বসানো extension-ও নিজে update
  হয় না। পরিচিত সমাধান: `chromium-web-store` helper extension (MIT,
  NeverDecaf) — semi-automatic update check দেয়। Lumo-তে হয় এই helper
  বসাতে হবে, নয়তো নিজের update-check patch লিখতে হবে দুই store-এর
  ঠিকানার জন্য। **সিদ্ধান্ত + কাজ base এলে।** ততদিন সৎ কথা: install
  হবে, update হাতে করতে হতে পারে।
- **সব Edge extension চলবে এমন নয়:** যেগুলো Edge-এর নিজস্ব API বা
  Microsoft account/sign-in-এর ওপর নির্ভর করে, বা `chrome.identity`
  জাতীয় Chrome-নির্ভর API ব্যবহার করে, সেগুলো ভাঙতে পারে। Store
  badge-এ source দেখানো হবে যাতে user বোঝে কোনটা কোথা থেকে এলো।

### Developer mode — Chromium-এ আগে থেকেই আছে, zip upload নেই

- `chrome://extensions`-এ **Developer mode toggle + Load unpacked**
  (manifest.json-ওয়ালা folder বাছা) Chromium-এর নিজের ব্যবস্থা —
  ungoogled-chromium-এও থাকে। অর্থাৎ unpacked load-এর জন্য **patch
  লাগে না**, শুধু নিশ্চিত করতে হবে আমরা এটা বন্ধ/সরিয়ে দিইনি, আর
  পেজটা Lumo-র design-এ সাজানো (design/extensions.html)।
- **Zip সরাসরি load Chromium পারে না** — zip আগে extract করে folder
  বানাতে হয়। তাই "zip upload" বোতামটা **আমাদের নতুন কাজ**: zip নেওয়া
  → নিরাপদে extract (নিচে) → manifest যাচাই → permission দেখানো →
  unpacked হিসেবে load। এটা extensions পেজের WebUI + C++ patch —
  **base এলে লিখতে ও পরীক্ষা করতে হবে।** ততদিন user নিজে extract
  করে Load unpacked দিলেই চলবে (design-এ দুটো বোতামই রাখা)।
- CRX drag-drop: Developer mode চালু থাকলে extensions পেজে CRX
  ফেলে install হয় (ungoogled-এ পরিচিত রাস্তা)। Zip-এর মতোই
  permission prompt আসবে।
- Unpacked/zip extension **auto-update হয় না**, folder মুছে/সরিয়ে
  ফেললে (folder load-এর ক্ষেত্রে) extension ভেঙে যাবে — zip upload-এর
  ক্ষেত্রে আমরা profile-এর ভেতরে নিজের folder-এ extract করে রাখব,
  যাতে user-এর আসল ফাইল সরলেও চলে।

### MV3 সীমা — পুরোনো extension চলবে না

- Manifest V2 (MV2) শেষ: Chrome 138 (জুলাই 2025) থেকে MV2 extension
  আর চলে না, Edge-এও 2026-এর শেষে consumer MV2 বন্ধ। **Lumo শুধু
  Manifest V3 extension চালাবে** — store-এর হোক বা নিজের zip হোক।
  কেউ পুরোনো MV2 zip দিলে পরিষ্কার বাংলায়/ইংরেজিতে বলতে হবে:
  "এটা পুরোনো ধরনের (MV2), নতুন browser-এ চলে না" — চুপচাপ ব্যর্থ নয়।
- MV3-তেও সীমা আছে: background service worker ঘুমিয়ে পড়ে,
  blocking webRequest নেই (declarativeNetRequest) — ad-blocker জাতীয়
  extension-এর ক্ষমতা MV2-র চেয়ে কম। এটা Chromium-এর নিয়ম, Lumo-র
  দোষ নয়; design/README-তে সৎভাবে বলা থাকবে।

## Plan — কোনটা config, কোনটা patch, কোনটা base এলে যাচাই

| অংশ | ধরন | অবস্থা |
|---|---|---|
| Chrome Web Store বোতাম/link | config (`extension-sources.json`) | store install-এর মূল কাজ অন্য অংশে |
| Edge Add-ons বোতাম/link | config | বসানো; সরাসরি "Get" চলবে কিনা **base এলে যাচাই** |
| Edge CRX ঠিকানা (update_url) | config | Microsoft doc থেকে; আসল CRX নামিয়ে **যাচাই বাকি** |
| `extension-mime-request-handling` flag default | config/patch খসড়া | ungoogled-এর flag; Lumo-তে default "Always prompt" করা নিরাপদ কিনা **যাচাই** (prompt ছাড়া কখনো নয়) |
| Developer mode toggle + Load unpacked | Chromium-এর নিজের | আছে; বন্ধ না করা + design মেলানো **base এলে যাচাই** |
| Zip upload বোতাম | **নতুন C++/WebUI patch** | plan তৈরি, কোড বাকি |
| Permission সতর্কবার্তা (সহজ ভাষা) | WebUI patch | design তৈরি, কোড বাকি |
| Source badge (Chrome/Edge/Developer) | WebUI patch | design তৈরি, কোড বাকি |
| Extension auto-update (দুই store) | helper বা নিজের patch | **সিদ্ধান্ত বাকি** |
| MV2 zip-এ পরিষ্কার error | WebUI patch | design-এ লেখা, কোড বাকি |

## নিরাপত্তা নিয়ম (বাধ্যতামূলক)

1. **Developer mode default OFF।** চালু করতে গেলে সতর্কবার্তা:
   "Developer mode-এ বসানো extension কোনো store যাচাই করেনি। অজানা
   extension আপনার password, ব্যাংক, সব website-এর তথ্য চুরি করতে
   পারে। শুধু নিজের বানানো বা পুরো বিশ্বাসের extension বসান।"
   [বুঝেছি, চালু করুন] [বাতিল] — বাতিলই সহজ/প্রধান পছন্দ নয়,
   দুটোই পরিষ্কার; ভুল করে চালু হওয়া চলবে না।
2. **Install-এর আগে permission তালিকা সহজ ভাষায়** — যেমন "সব
   website-এ আপনার তথ্য পড়তে ও বদলাতে পারবে", "browser history
   দেখতে পারবে"। Chromium-এর নিজের permission prompt-এর ওপরে এই
   সহজ ভাষা; prompt বাদ দেওয়া যাবে না।
3. **Source badge প্রতিটা extension-এ:** Chrome Web Store /
   Edge Add-ons / Developer (যাচাই হয়নি — লাল/সতর্ক রঙ)। Developer
   extension কখনো store-এর মতো দেখানো যাবে না।
4. **Zip নিরাপদ extract:** zip-slip (path traversal `../`) আটকানো,
   আকার/ফাইল-সংখ্যার সীমা, manifest.json মূল folder-এ আছে কিনা,
   MV3 কিনা, executable/native ফাইল থাকলে বাড়তি সতর্কবার্তা।
   Extract হবে profile-এর ভেতরে আলাদা folder-এ, user-এর ফাইল
   ছোঁয়া হবে না।
5. **চুপচাপ install কখনো নয়** — store, CRX, zip, unpacked: সব
   রাস্তায় user-এর স্পষ্ট সম্মতি + permission prompt।
6. Developer mode চালু থাকলে extensions পেজে স্থায়ী সতর্ক ব্যানার;
   বন্ধ করলে developer extension বন্ধ হয়ে যাবে কিনা user-কে আগেই
   জানানো (Chromium-এর আচরণ base এলে যাচাই করে লেখা হবে)।
7. এক ক্লিকে **Remove** প্রতিটা extension-এ; developer extension
   সরালে তার extract করা folder-ও মুছবে।

## Design

`../../design/extensions.html` — installed তালিকা (source badge-সহ),
Chrome Web Store + Edge Add-ons বোতাম, Developer mode toggle (off),
zip upload / Load unpacked বোতাম, সতর্কবার্তা। Solid cream/orange,
gradient নয়, Phosphor Fill icon, 8-point spacing।

## সূত্র (2026-12-31 যাচাই)

- Microsoft Learn — Edge extension বিকল্প বিতরণ ও update_url:
  https://learn.microsoft.com/el-gr/microsoft-edge/extensions/developer-guide/alternate-distribution-options
- Microsoft Support — Edge-এ Chrome Web Store থেকে extension:
  https://support.microsoft.com/en-us/edge/add-turn-off-or-remove-extensions-in-microsoft-edge
- ungoogled-chromium FAQ — CRX download/install, flag, drag-drop:
  https://ungoogled-software.github.io/ungoogled-chromium-wiki/faq
- chromium-web-store helper (MIT) — store install + semi-auto update:
  https://github.com/NeverDecaf/chromium-web-store
- MV2 শেষের timeline (Chrome 138, Edge 2026 শেষ):
  https://www.ghacks.net/2021/09/24/manifest-v2-chrome-extensions-will-stop-working-in-june-2023/

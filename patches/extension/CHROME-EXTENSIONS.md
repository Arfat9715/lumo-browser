# Chrome extension support — Lumo Browser

তারিখ: 2026-12-31 · আরাফাতের নির্দেশ: **Lumo-তে Chrome extension চলতে হবে,
Chrome Web Store থেকে install সহ।** Company: Arafat Labs।
কিছু upload করা হয়নি।

> **সৎ অবস্থা:** এটা integration নোট + config (`extension-support.json`)।
> কোনো C++ patch এখনো লেখা হয়নি, compile-test হয়নি — এই VM-এ Chromium
> source নেই। কোনটা config, কোনটা patch লাগবে, কোনটা base এলে যাচাই লাগবে,
> নিচে আলাদা করে লেখা আছে। "বসানো হয়েছে" মানে এখানে শুধু plan/config
> বসানো — আসল browser-এ চলা প্রমাণিত নয়।

## যাচাই করা অবস্থা (2026-12-31, web research)

### 1. Extension চলা আর Web Store থেকে install — দুটো আলাদা জিনিস

- **Extension চলবে:** ungoogled-chromium হলো Chromium-ই; extension platform
  (MV3 API, `chrome://extensions`, developer mode, CRX) ভেতরে আছে।
  Install করা MV3 extension সাধারণত Chrome-এর মতোই চলে।
- **কিন্তু default-এ Web Store থেকে সরাসরি install হয় না।**
  ungoogled-এর নিজের FAQ পরিষ্কার বলেছে: *"Yes, but not via the Chrome
  Webstore interface"* — Web Store পেজের "Add to Chrome" বোতাম কাজ করে না
  (greyed/নিষ্ক্রিয় থাকে), কারণ Google service-এর সঙ্গে বাঁধা অংশ
  (`window.chrome.webstorePrivate` জাতীয় private API) ungoogled-এ নেই/
  বন্ধ। এটা bug নয়, ungoogled-এর উদ্দেশ্যই Google integration সরানো।
- তাই Lumo-তে শুধু base বসালেই আরাফাতের নির্দেশ পূরণ হবে না — নিচের
  রাস্তাটা আলাদা করে বসাতে হবে।

### 2. পরিচিত workaround (আজ যা কাজ করে)

1. **Flag:** `chrome://flags/#extension-mime-request-handling` →
   **Always prompt for install** (command-line রূপ:
   `--extension-mime-request-handling=always-prompt-for-install`)।
   এটা ungoogled-এর নিজের যোগ করা flag; default-এ unset (সাধারণ আচরণ),
   তখন CRX install-এ `CRX_REQUIRED_PROOF_MISSING` /
   "Apps, extensions and user scripts cannot be added from this website"
   error আসে। Flag বসালে CRX URL খুললেই install prompt আসে —
   user-কে permission দেখে confirm করতে হয়, চুপচাপ install হয় না।
2. **CRX সরাসরি:** Web Store-এর download URL-এর ছাঁচ দিয়ে CRX আনা যায়:
   `https://clients2.google.com/service/update2/crx?response=redirect&acceptformat=crx2,crx3&prodversion=[VERSION]&x=id%3D[EXTENSION_ID]%26installsource%3Dondemand%26uc`
   তারপর flag-এর prompt, অথবা `file://` দিয়ে খোলা, অথবা developer mode-এ
   `chrome://extensions`-এ drag-and-drop। সাধারণ user-এর জন্য এটা কঠিন।
3. **`chromium-web-store` helper extension** (NeverDecaf, MIT licence):
   Web Store পেজে "Add to Chromium" বোতাম/ডান-ক্লিক মেনু যোগ করে,
   install করায়, আর update আছে কিনা badge-এ দেখায় (semi-automatic —
   badge-এ click করে update, কখনো browser restart লাগে)।
   ungoogled-এর FAQ নিজেই এই helper-কে install+update-এর পূর্ণ সমাধান
   হিসেবে দেখিয়েছে। Helper-এরও ওপরের flag-টা লাগে।

### 3. Update check — Google API key লাগে না, কিন্তু সীমা আছে

- ওপরের `clients2.google.com/service/update2/crx` endpoint-এ **কোনো
  Google API key লাগে না** — URL-এ extension ID আর browser version-ই
  যথেষ্ট; helper এভাবেই update যাচাই করে। Lumo-র নিজের কোনো Google
  API key বসানোর দরকার/অনুমতিও নেই (LICENCE-CHECK.md §1: Chrome-এর
  বন্ধ অংশ, Google API key বসানো যাবে না)।
- **Built-in auto-update নেই:** ungoogled FAQ অনুযায়ী extension
  auto-update-এর built-in ব্যবস্থা নেই। Helper ছাড়া update আসবে না;
  helper দিলেও সেটা Chrome-এর মতো নীরব auto-update নয় — badge দেখে
  user-এর click, মাঝে মাঝে restart।
- **Privacy সৎ কথা:** Web Store থেকে install/update মানেই Google-এর
  server-এ request যাবে (IP, কোন extension, browser version)।
  "Lumo কখনো Google-কে কিছু পাঠায় না" — এই দাবি তখন আর সত্যি থাকবে না।
  সৎ রূপ: *"তুমি নিজে extension install/update করলেই শুধু Google-এর
  Web Store server-এ যোগাযোগ হয়; বাকি সময় নয়।"* Update check
  default-এ চালু থাকলে সেটা মাঝে মাঝে নিজে থেকেই Google-এ যাবে —
  তাই update check-এর default (চালু/বন্ধ/opt-in) আরাফাতের সিদ্ধান্ত,
  config-এ এখন opt-in ধরা আছে।
- **Google-নির্ভর extension ভাঙতে পারে:** Google account sign-in,
  `chrome.identity`, sync বা অন্য Google service লাগে এমন extension
  install হলেও পুরো কাজ নাও করতে পারে — Lumo-তে Google sign-in নেই।
  Paid extension, Web Store-এর বাইরের নীতি-বাঁধা extension-ও একই ঝুঁকিতে।
- Endpoint-টা Google-এর; তারা ছাঁচ বদলালে/বন্ধ করলে এই রাস্তা ভাঙতে পারে।
  Helper-এর ইতিহাসে Web Store বদলের সঙ্গে সঙ্গে fix লেগেছে
  (যেমন Chromium ~145+-এ বোতাম ভাঙা) — প্রতি Chromium update-এ
  extension install আবার test করা monthly কাজের অংশ (BASE-PLAN §7)।

### 4. MV2 বনাম MV3 — Chromium 159-এ সীমা

- **Stock Chrome/Chromium 159: MV2 শেষ।** Chrome 138-এ (2025-07-24) MV2
  সবার জন্য বন্ধ, 139-এ enterprise override policy-ও সরানো হয়েছে, আর
  **2026-08-31 থেকে Chrome Web Store-এ MV2 extension আর নেই**।
  অর্থাৎ **Web Store থেকে যা পাওয়া যাবে তা শুধু MV3** — এটাই Lumo-র
  প্রতিশ্রুতির সীমা।
- **ungoogled-এর বাড়তি:** ungoogled-chromium-এর core patch set-এ
  `extensions-manifestv2.patch` আছে, যা MV2 বন্ধের gate সরিয়ে MV2
  extension চালু রাখে (2026-এর শেষেও 158/159 build-এ আছে বলে
  একাধিক সূত্র বলেছে)। তাই base থেকে এলে developer-এর নিজের দেওয়া
  MV2 CRX/unpacked হয়তো চলতে পারে — কিন্তু:
  - Web Store-এ MV2 নেই, তাই store থেকে MV2 install-এর প্রশ্নই ওঠে না;
  - upstream Chromium একদিন MV2-র ভেতরের machinery সরিয়ে দিলে এই
    patch আর টিকবে না;
  - **তাই MV2-কে Lumo-র feature হিসেবে প্রতিশ্রুতি দেওয়া যাবে না।**
    Base এলে pinned ungoogled version-এ patch-টা আছে কিনা আর আসল
    MV2 extension চলে কিনা যাচাই করে, তখনই যা বলার বলা যাবে।

## Lumo-তে বসানোর রাস্তা (সিদ্ধান্ত)

সাধারণ user যেন flag খুঁজতে বা helper আলাদা install করতে না হয় —
সব তৈরি অবস্থায় আসবে। ছোট patch set-এর নিয়ম (BASE-PLAN §2) মেনে:

### ক) Config (এখন বসানো: `extension-support.json`)

- কোন flag default হবে, helper কোনটা, update check-এর আচরণ,
  MV3-only প্রতিশ্রুতি — এই সিদ্ধান্তগুলো config-এ লেখা।
- Config নিজে কিছু চালায় না; নিচের patch/preload এগুলো পড়ে/মেনে বসবে।

### খ) Patch লাগবে (base এলে লিখতে হবে, এখন লেখা হয়নি)

1. **Flag default:** `--extension-mime-request-handling=always-prompt-for-install`
   user-এর হাতে না ছেড়ে Lumo-র default করা — হয় ungoogled-এর flag-এর
   default মান বদলে ছোট patch, নয়তো browser startup-এ switch যোগ করে।
   কোন ফাইলে (about_flags / switch সংজ্ঞা) সেটা pinned version-এ দেখে
   ঠিক করতে হবে। **যাচাই বাকি।**
   - নিরাপত্তার দিক: এই default মানে যেকোনো site CRX পাঠালে install
     prompt উঠবে। Prompt-এ permission তালিকা দেখিয়ে user confirm না
     করলে install হবে না — তবু prompt-এর বিরক্তি/ভুল click-এর ঝুঁকি
     আছে। বিকল্প `download-as-regular-file` নিরাপদ কিন্তু install কঠিন।
     Default কোনটা, চূড়ান্ত সিদ্ধান্ত আরাফাতের; plan-এ prompt ধরা আছে
     কারণ নির্দেশ হলো Web Store থেকে সহজে install।
2. **Helper preload:** `chromium-web-store`-এর MIT code fork করে নিজের
   নামে (যেমন "Lumo Extension Helper", নিজের icon — Chrome Web Store-এর
   নাম/logo নয়) agent extension-এর পাশাপাশি preload করা।
   - ধরন: preload config + fork করা extension code; C++ patch শুধু
     component/external extension বসানোর জায়গাটুকুতে (agent-এর সঙ্গে
     একই ব্যবস্থা, `extension/README.md`)।
   - MIT শর্ত: copyright + licence notice রাখতে হবে, credit পেজে নাম।
   - Version pin + hash ধরে রাখতে হবে; helper-এর update Lumo-র নিজের
     update-এর সঙ্গে আসবে, আলাদা চুপচাপ নয়।
   - **যাচাই বাকি:** fork-এর permission তালিকা (helper-এর `<all_urls>`
     জাতীয় বড় permission লাগতে পারে) — user-কে সৎভাবে দেখানো,
     Web Store পেজে বোতাম আসা, install, update badge — সব আসল
     build-এ test করে।
3. **Native Web Store integration (এখন নয়):** Brave/Vivaldi-র মতো
   browser-এর ভেতরেই Web Store install বসানো (webstorePrivate জাতীয়
   private API ফিরিয়ে আনা) বড় ও ভঙ্গুর patch, ungoogled-এর domain
   substitution-এর সঙ্গে সংঘাতও আছে। v1-এ নয়; helper রাস্তা চললে
   পরে ভাবা যাবে। Chrome-এর হুবহু এক-click অভিজ্ঞতার প্রতিশ্রুতি
   এখন দেওয়া যাবে না।

### গ) নিজের agent extension preload-এর সঙ্গে সংঘাত নেই

- Ask Pip agent extension আর extension-helper দুটো আলাদা extension,
  আলাদা ID, আলাদা কাজ — একই preload ব্যবস্থায় পাশাপাশি বসতে পারে,
  একটা অন্যটাকে আটকায় না। User-এর install করা extension-ও আলাদা।
- শুধু খেয়াল: helper যেন agent extension-কে "update আছে" বলে Web
  Store-এ খুঁজতে না যায় (agent store-এ নেই) — helper-এর update তালিকা
  থেকে Lumo-র নিজের preload extension বাদ রাখতে হবে। **যাচাই বাকি।**
- Agent-এর API-key audit gate (API-KEY-AUDIT.md) আগের মতোই আলাদা;
  extension support বসালে সেই gate পাশ হয়ে যায় না।

## Base এলে যাচাইয়ের তালিকা (একটাও বাদ নয়)

1. Pinned ungoogled version-এ flag-টা আছে কিনা, default বদলানোর
   জায়গা কোনটা; `chrome://version`-এ switch দেখা যাচ্ছে কিনা।
2. Helper preload অবস্থায় Web Store পেজে বোতাম আসে কিনা; আসল MV3
   extension (যেমন পরিচিত একটা) install → চলে → permission prompt ঠিক
   দেখায় কিনা।
3. Update: পুরনো version বসিয়ে badge/update click/restart-এর আচরণ।
4. `extensions-manifestv2.patch` pinned version-এ আছে কিনা; থাকলে
   MV2 CRX চলে কিনা — ফল যাই হোক, প্রতিশ্রুতি সেই অনুযায়ী।
5. Google sign-in লাগে এমন extension-এর আচরণ — ভাঙলে user-কে
   আগেই জানানোর লেখা ঠিক করা।
6. Agent sidebar preload + helper + user extension একসঙ্গে: sidebar
   খোলে, helper agent-কে update তালিকায় তোলে না, কোনোটা অন্যটাকে
   disable করে না।
7. Privacy লেখা: install/update-এ Google server-এ যোগাযোগের কথা
   website/privacy পেজে স্পষ্ট আছে কিনা।

## Licence নোট (এক লাইন)

Chrome Web Store Google-এর service এবং Chrome নাম/logo Google-এর
trademark — Lumo শুধু সত্যি তথ্য হিসেবে "Chrome Web Store থেকে extension
install করা যায়" বলতে পারবে, নিজের brand হিসেবে নয়; আর প্রতিটা
extension-এর নিজের licence/শর্ত মানা user-এর দায়িত্ব, Lumo extension
বিতরণ করছে না (LICENCE-CHECK.md §6-এর সঙ্গে মিলিয়ে)।

## সূত্র

- ungoogled-chromium FAQ (Web Store interface-এ install হয় না, CRX URL,
  flag, built-in auto-update নেই):
  https://ungoogled-software.github.io/ungoogled-chromium-wiki/faq
- chromium-web-store helper (install বোতাম, semi-automatic update, MIT):
  https://github.com/NeverDecaf/chromium-web-store
- MV2 বন্ধের timeline (138-এ বন্ধ, 139-এ policy সরানো, 2026-08-31
  store থেকে MV2 সরানো):
  https://developer.chrome.google.cn/docs/extensions/develop/migrate/mv2-deprecation-timeline?hl=en
- ungoogled-এর MV2 patch:
  https://github.com/ungoogled-software/ungoogled-chromium/blob/master/patches/core/ungoogled-chromium/extensions-manifestv2.patch

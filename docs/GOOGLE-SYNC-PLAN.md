# Lumo Browser — Google account, password ও Sync পরিকল্পনা

তারিখ: 2026-12-31 · Company: **Arafat Labs** · Browser: **Lumo Browser**
অবস্থা: research/plan মাত্র — কিছু upload করা হয়নি।

## এক লাইনে সৎ কথা

**Lumo-তে Chrome-এর মতো Google account যোগ করে Google Sync চালু করা যাবে না।**
কিন্তু Gmail, YouTube, Facebook, GitHub-সহ সব website-এ login চলবে, আর
password save/autofill, bookmark, history — সবই এই computer-এ (local) চলবে।
অন্য device-এ নিতে হলে প্রথমে import/backup, পরে Lumo-র নিজের sync লাগবে।

## কেন Google Sync পাওয়া যাবে না

- Chrome Sync (bookmark, password, history, tab, setting Google account-এ
  sync হওয়া) open-source Chromium-এর অংশ নয় — এটা Google-এর private
  (নিজস্ব) সেবা, শুধু আসল Chrome-এর জন্য।
- কিছু তৃতীয় পক্ষের Chromium browser Google-এর চাবি (API key) ব্যবহার করে
  এই sync চালাচ্ছিল। Google তা ধরে **15 March 2021** থেকে তৃতীয় পক্ষের
  browser-এর জন্য এই private API বন্ধ করে দিয়েছে। এরপর থেকে ওই
  browser-গুলোতে browser-level Google sign-in আর কাজ করে না।
- নিজের নামে Google Cloud থেকে API key বানিয়ে Lumo-র ভেতরে বসিয়ে
  সবার কাছে ছড়িয়ে দেওয়াও বৈধ/নিরাপদ পথ নয়: Google-এর শর্তে key
  এভাবে বিলি করা যায় না, quota-ও ব্যক্তিগত ব্যবহারের মাপের। কোনো
  build-এ "sync চলছে" দেখালেও সেটা যেকোনো দিন বন্ধ হতে পারে — Lumo
  এমন প্রতিশ্রুতি দেবে না, এই ফাঁকি পথ নেওয়াও হবে না।
- ungoogled-chromium ভিত্তি হলে আরও স্পষ্ট: ওখানে Google sign-in/sync
  ইচ্ছা করেই code থেকে সরানো। এটা bug নয়, নকশাই এমন।

## কী চলবে, কী চলবে না

| কাজ | Lumo-তে চলবে? | ব্যাখ্যা |
|---|---|---|
| Browser-এ Google account যোগ করা (profile ছবি, "Turn on sync") | ❌ না | উপরের 2021-এর বন্ধের কারণে |
| Gmail / YouTube / Drive website-এ login | ✅ হ্যাঁ | এটা website login, browser sync নয়। একাধিক Google account-ও website-এর switcher দিয়ে চলবে |
| Facebook, GitHub, অন্য সব website-এ login | ✅ হ্যাঁ | সাধারণ website login (cookie দিয়ে মনে থাকে) |
| "Sign in with Google" বোতাম অন্য site-এ | ✅ সাধারণত হ্যাঁ | এটাও website-এর login প্রবাহ; তবে কোনো extension Google identity চাইলে তা নাও চলতে পারে |
| Password save ও autofill | ✅ হ্যাঁ, local | Chromium-এর নিজের password manager: save-এর প্রস্তাব, autofill, Windows-এ OS-এর সুরক্ষায় (DPAPI) encrypted হয়ে এই PC-তেই থাকে |
| Password Google Password Manager-এ যাওয়া / ফোনের Chrome-এ পাওয়া | ❌ না | সেটা Google Sync-এর অংশ। Lumo-র password শুধু Lumo-তেই |
| Address / card autofill | ✅ local, ❌ Google Pay sync নয় | এই PC-তে save হলে autofill হবে; Google account থেকে আসবে না |
| Bookmark, history, open tab, setting | ✅ local, ❌ Google sync নয় | এই PC-তে সব ঠিকঠাক; অন্য device-এ নিজে থেকে যাবে না |
| আলাদা profile (কাজ / ব্যক্তিগত) | ✅ হ্যাঁ, local | প্রতিটা profile-এর bookmark/password/history আলাদা, সবই এই PC-তে |
| Passkey | ⚠️ যাচাই বাকি | Windows Hello দিয়ে local passkey চলতে পারে; Google-এর সঙ্গে sync হওয়া passkey চলবে না। Release-এর আগে আসল build-এ test করে তবেই বলা হবে |

## তাহলে user-এর জন্য ব্যবস্থা কী (ধাপে ধাপে)

### ধাপ ১ — প্রথম release-এই (server লাগে না, খরচ নেই)

1. **Import wizard (প্রথম চালুতে):** Chrome / Edge / Brave / Firefox থেকে
   bookmark, history, saved password এক ক্লিকে আনা। এটাই সবচেয়ে জরুরি —
   user যেন খালি browser না পায়।
2. **File দিয়ে আনা-নেওয়া:** bookmark HTML file, password CSV file
   import/export। সতর্কবার্তা স্পষ্ট থাকবে: CSV file-এ password খোলা
   লেখা থাকে — কাজ শেষে মুছে ফেলতে হবে।
3. **Encrypted backup file:** একটা passphrase দিয়ে bookmark, password,
   setting এক file-এ export; অন্য PC-র Lumo-তে সেই file import। File-টা
   user নিজে USB/Drive-এ রাখবে — Arafat Labs-এর server-এ কিছু যাবে না।
   এটা sync নয়, কিন্তু server ছাড়া device বদলের সৎ সমাধান।
4. **Settings-এ সৎ ব্যাখ্যা পেজ:** "Google Sync কেন নেই" — সহজ ভাষায়,
   সঙ্গে Import আর Backup বোতাম। লুকানো নয়, আগেই বলা।
5. যাদের ফোন-PC দুই জায়গাতেই password লাগে, তাদের জন্য পরামর্শ:
   Bitwarden-এর মতো আলাদা password manager extension — সেটা সব
   browser/device-এ চলে, Lumo-র ওপর নির্ভর করে না।

### ধাপ ২ — পরে, user বাড়লে (নিজের sync)

Brave আর Vivaldi দুজনেই Google ছাড়া নিজের sync চালায় — প্রমাণ আছে
পথটা বাস্তব, কিন্তু দুটোরই নিজের server ও দল আছে:

- **Brave-ধাঁচ (সুপারিশ):** account-ই লাগে না। QR code বা গোপন শব্দের
  তালিকা দিয়ে device জোড়া লাগে ("sync chain"); data device-এই
  encrypt হয়ে server-এ যায়, server শুধু বন্ধ খাম (ciphertext) রাখে,
  পড়তে পারে না। অসুবিধা: সব device আর code দুটোই হারালে data ফেরত
  পাওয়ার উপায় নেই — user-কে আগেই বলতে হবে।
- **Vivaldi-ধাঁচ:** নিজের account + আলাদা encryption passphrase।
  সুবিধা পরিচিত login অভ্যাস; অসুবিধা account, password reset, অপব্যবহার
  সামলানোর দায়িত্ব Arafat Labs-এর ঘাড়ে।

Lumo-র জন্য Brave-ধাঁচই মানানসই (account নেই, privacy-র কথার সঙ্গে মেলে)।
কিন্তু সৎ শর্ত: sync server মানেই মাসে মাসে খরচ, সবসময় চালু রাখা, আর
password-এর মতো সংবেদনশীল data-র নিরাপত্তার দায়িত্ব। তাই এটা প্রথম
release-এ নয় — আগে browser, তারপর user, তারপর sync। Sync এলে
bookmark/password/history/tab/setting — প্রতিটা আলাদা করে চালু-বন্ধ
করার সুযোগ থাকবে।

### কখনোই নয়

- Google-এর API key লুকিয়ে বসিয়ে Chrome Sync চালানোর চেষ্টা।
- "Google account যোগ করুন" বোতাম দেখিয়ে আসলে website login খুলে
  দেওয়ার ভান।
- Password কোনো server-এ খোলা অবস্থায় রাখা, বা backup file-কে
  "sync" বলে চালানো।

## Release-এর আগে যাচাই তালিকা

- [ ] Gmail/YouTube/Facebook/GitHub login + browser বন্ধ করে আবার খুললে
      login মনে থাকে কিনা
- [ ] Password save প্রস্তাব, autofill, ভুল site-এ autofill না হওয়া
- [ ] Chrome থেকে import (bookmark + password + history) আসল PC-তে
- [ ] Encrypted backup export → অন্য profile-এ import, ভুল passphrase-এ
      ব্যর্থ হওয়া
- [ ] Passkey (Windows Hello) চলে কিনা — ফল অনুযায়ীই প্রচারে বলা হবে
- [ ] ungoogled ভিত্তি নিলে local password manager-এর অংশ যেন patch-এ
      কাটা না পড়ে, তা build-এ নিশ্চিত করা

## সূত্র

- Google-এর 2021-এর সিদ্ধান্ত (15 March 2021 থেকে private Chrome API,
  Chrome Sync-সহ, তৃতীয় পক্ষের Chromium browser-এর জন্য বন্ধ):
  - https://www.xda-developers.com/google-cracks-down-third-party-chromium-browser-chrome-sync/
  - https://www.bleepingcomputer.com/news/google/google-to-kill-chrome-sync-feature-in-third-party-browsers/
  - https://groups.google.com/a/chromium.org/g/embedder-dev/c/NXm7GIKTNTE
  - https://www.ghacks.net/2021/01/16/sync-and-other-features-may-stop-working-in-some-chromium-browsers-in-march-2021/
- API key ও browser sign-in কেন থাকে না; ungoogled-chromium-এ sign-in/sync
  ইচ্ছা করে সরানো, password local থাকে, website (Gmail/YouTube) login চলে:
  - https://chromiumbuilds.org/docs/google-sync-and-api-keys/
  - https://chromiumbuilds.org/docs/ungoogled-explained/
  - https://opensourcealternative.dev/tools/ungoogled-chromium/
  - https://windowsforum.com/news/ungoogled-chromium-on-windows-install-guide-gemini-alternative-and-security-trade-offs.447961/
- Website login বনাম browser sync আলাদা জিনিস:
  - https://peekgate.com/guides/cross-browser/chrome-vs-chromium/
  - https://www.makeuseof.com/i-found-a-chrome-like-android-browser-that-actually-feels-cleaner
- নিজের sync-এর দুই প্রমাণিত ধাঁচ (Brave sync chain, Vivaldi account +
  end-to-end encryption):
  - https://www.bravebrowserdownload.com/blog/browser-features/sync-brave-across-devices/
  - https://vivaldi.com/blog/help-test-sync/
  - https://www.ghacks.net/2017/11/29/vivaldi-lands-sync-functionality-in-latest-browser-snapshot/

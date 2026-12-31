# Privacy / telemetry-off defaults

ধরন: config + নোট। Compile-test হয়নি; pref key যাচাই বাকি।

- ভিত্তি ungoogled-chromium: Google phone-home আগেই সরানো — এটাই আসল কাজ।
- `initial_preferences.json` তার ওপরে Lumo-র default: third-party cookie block,
  Do Not Track on, search suggestion off, sign-in/sync off, credit-card autofill off,
  translate off, metrics/usage statistics off, Chromium-এর default-browser
  infobar off (Lumo-র নিজের first-run popup আসবে — `../default-browser/`,
  "এখন নয়" দিলে ৭ দিন পর, মোট সর্বোচ্চ ৩ বার, জোর নয়)।
- কোনো account বাধ্যতামূলক নয় — Lumo-তে account ব্যবস্থাই এখন নেই।
- User সবই Settings-এ বদলাতে পারবে; default মানে জোর নয়।

সৎ সীমা:
- Safe Browsing: ungoogled-এ কী অবস্থা যাচাই না করে দাবি করা যাবে না।
- `lumo.*` pref-এর পেছনে এখনো কোড নেই — নাম মাত্র।
- "কোনো tracking নেই" দাবি release-এর আগে network traffic দেখে
  (fresh profile, কিছু না ছুঁয়ে) যাচাই করতে হবে।

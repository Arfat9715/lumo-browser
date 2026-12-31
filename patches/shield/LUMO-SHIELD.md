# Lumo Shield — native ad blocker integration নোট

ধরন: integration নোট মাত্র। কোনো কোড লেখা/compile/test হয়নি।
Design: `../../design/ad-blocker.html`। নাম **Lumo Shield** —
Brave-এর নাম/logo/"Shields" নাম ব্যবহার নয় (trademark)।

## Engine: adblock-rust (MPL-2.0)
- Brave-এর তৈরি Rust library, EasyList/uBlock-ধাঁচের filter list পড়ে,
  network request block + cosmetic filtering-এর নিয়ম দেয়।
- Licence MPL-2.0 (file-level copyleft): library-র ফাইল বদলালে সেই ফাইল
  MPL-এ source-সহ রাখতে হবে; Lumo-র নিজের নতুন ফাইলে নিজের licence চলবে।
  Credit পেজে adblock-rust/Brave-এর নাম থাকবে (নাম ব্যবহার মানে branding নয়,
  credit দেওয়া বাধ্যতামূলক সৌজন্য/licence-এর দিক)।
- Filter list (EasyList, EasyPrivacy ইত্যাদি) নিজ নিজ licence-এ —
  official source থেকে update, credit-সহ; list বদলে নিজের নামে চালানো নয়।

## Chromium-এ বসানোর জায়গা (প্রস্তাব, যাচাই বাকি)
1. **Network স্তর:** `services/network`-এ URLLoader throttle / proxy হিসেবে
   প্রতিটা request adblock-rust engine-কে জিজ্ঞেস করে block/allow।
   Rust <-> C++ সেতু: `cxx` crate (Chromium-এর Rust ব্যবস্থা `//build/rust`
   দিয়ে; ungoogled tree-তে Rust toolchain-এর অবস্থা যাচাই করতে হবে)।
2. **Cosmetic স্তর:** content script দিয়ে element hiding / scriptlet —
   extension-এর মতো করে, কিন্তু browser-এর ভেতরে। Scriptlet চালানো
   নিরাপত্তার দিক থেকে সংবেদনশীল; প্রথম সংস্করণে শুধু element hiding
   রাখার প্রস্তাব।
3. **UI:** address bar-এ Shield icon + per-site on/off + blocked সংখ্যা
   (design অনুযায়ী), Settings-এ filter list বাছাই। WebUI patch লাগবে।
4. **Update:** filter list নির্দিষ্ট সময়ে official source থেকে নামবে;
   কত ঘন ঘন, user বন্ধ করতে পারবে কিনা — privacy পেজে সৎভাবে লেখা।

## ধাপ (একসঙ্গে সব নয়)
1. Extension-অবস্থায় পরিচিত blocker দিয়ে ধারণা যাচাই (এখনকার fork)।
2. Native network blocking (শুধু block/allow, UI ছাড়া) — গতি মাপা।
3. Shield UI + per-site toggle।
4. Cosmetic filtering।

## সৎ সীমা
- এটা সবচেয়ে ভারী feature patch; মাসিক Chromium update-এ ভাঙার ঝুঁকি
  সবচেয়ে বেশি এখানেই। তাই base স্থির হওয়ার আগে নয় (plan §8)।
- "সব ad বন্ধ" দাবি কখনো নয় — filter list-এর ওপর নির্ভরশীল।

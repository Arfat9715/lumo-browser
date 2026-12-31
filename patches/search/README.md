# Search — Lumo Search default + engine picker

ধরন: config + patch-খসড়া। Compile-test হয়নি।

- `search-engines.json` — **picker-এর পুরো তালিকা (10টা engine)**:
  Lumo Search (default), Google, Bing, DuckDuckGo, Brave Search, Yahoo,
  Yandex, Ecosia, Startpage, Mojeek। প্রতিটার যাচাই করা search URL
  template, এক লাইনের সৎ privacy নোট (কে tracking করে, কে করে না),
  কোনটা কোথায় ভালো। User Settings থেকে বদলাতে পারবে।
- `lumo-search-opensearch.xml` — OpenSearch config (instance নিজে থেকেও এটা
  serve করলে browser auto-discover করতে পারে)।
- `search-provider.json` — Lumo provider-এর মান + configurable instance
  URL-এর পরিকল্পনা।
- `../0002-default-search.patch` — prepopulated engines-এ বসানোর খসড়া।

একই তালিকা extension স্তরে এখনই চলছে fork-এর agent UI-তে:
`fork/agent/apps/app/lib/search/search-engines.ts` (home search box-এর
পাশে picker + Settings card, পছন্দ save থাকে)। দুই জায়গার তালিকা
মিলিয়ে রাখতে হবে। Address-bar-এর engine বদলানো Chromium base এলে হবে;
extension অবস্থায় শুধু home search box-এর engine বদলায় — এটাই সৎ সীমা।

**Trademark নোট:** Google/Bing/DuckDuckGo/Brave/Yahoo/Yandex/Ecosia/
Startpage/Mojeek নাম শুধু তালিকায় তথ্য হিসেবে plain text-এ যাবে।
কোনো logo/icon/favicon bundle করা হবে না, নিজের brand হিসেবে দাবি নয়।

বাকি/যাচাই:
1. আসল domain (SEARCH-PLAN.md — VPS+domain এখনো নেই)। Placeholder দিয়ে release নয়।
2. Autocomplete endpoint SearXNG instance-এ চালু আছে কিনা; বাকি engine-এর
   suggest_url গুলো আসলেই উত্তর দেয় কিনা (search-engines.json-এর নোট দেখো)।
3. Settings-এ instance URL বদলানোর UI (WebUI patch, base এলে)।
4. User অন্য engine বেছে নিলে update-এ যেন জোর করে Lumo ফিরে না আসে — test করতে হবে।
5. Chromium-এর নিজের prepopulated তালিকায় Google/Bing/Yahoo/Yandex আগে
   থেকেই থাকে; DuckDuckGo/Brave/Ecosia/Startpage/Mojeek যোগ করতে হবে।
   দেশভিত্তিক default তালিকায় Lumo-কে সবার ওপরে রাখতে হবে যাতে picker-এ
   প্রথমে দেখায়।

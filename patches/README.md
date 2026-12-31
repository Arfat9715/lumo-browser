# Lumo Browser — patch set (ungoogled-chromium-এর ওপরে)

> **সৎ অবস্থা (2026-12-31):** এই ফোল্ডারের কোনো patch-ই আসল Chromium source-এ
> বসিয়ে compile-test করা হয়নি, কারণ এই VM-এ Chromium source নেই (~100 GB)।
> প্রতিটা ফাইলে আলাদা করে লেখা আছে কোনটা **আসল patch**, কোনটা **config**,
> আর কোনটা **base এলে যাচাই লাগবে**। Patch-এর context line upstream-এ বদলে
> গেলে `git apply` ব্যর্থ হতে পারে — তখন হাতে মেলাতে হবে, এটাই স্বাভাবিক।

## স্তর (ক্রম)

1. Chromium source (depot_tools দিয়ে, নির্দিষ্ট version tag-এ)
2. ungoogled-chromium-এর patch set (তাদের `patches/` + `domain_substitution.list`)
   — Windows-এর জন্য `ungoogled-software/ungoogled-chromium-windows` repo-র
   নির্দেশ অনুসরণ করতে হবে (সেই repo-র build script-ই আসল রাস্তা)।
3. **এই ফোল্ডারের Lumo patch/config** — `series` ফাইলের ক্রমে।
4. `args.gn` দিয়ে GN generate → Ninja build।

## ফাইল তালিকা ও ধরন

| ফাইল | ধরন | যাচাই বাকি |
|---|---|---|
| `0001-branding.patch` | আসল patch (BRANDING ফাইল) | context মিলিয়ে দেখা |
| `branding/apply-branding.py` | script (icon + BRANDING বসায়) | আসল tree-তে চালিয়ে দেখা |
| `branding/BRANDING.lumo` | config | — |
| `0002-default-search.patch` | patch-খসড়া (prepopulated engines) | **অবশ্যই যাচাই** — JSON কাঠামো version-ভেদে বদলায় |
| `search/lumo-search-opensearch.xml` | config (OpenSearch) | instance URL বসানো |
| `search/search-provider.json` | config | — |
| `search/search-engines.json` | config (picker-এর 10 engine, default Lumo) | suggest endpoint + prepopulated-এ বসানো |
| `extension/component-extension.json` | config | fork dist তৈরি হলে path মেলানো |
| `extension/README.md` | integration নোট | component loader-এ hook যাচাই |
| `extension/CHROME-EXTENSIONS.md` | integration নোট (Chrome extension + Web Store install) | flag default patch + helper preload আসল build-এ test |
| `extension/extension-support.json` | config | প্রতিটা মান base এলে যাচাই |
| `privacy/initial_preferences.json` | config (Chromium-এর নিজের ব্যবস্থা) | pref key গুলো version-এ আছে কিনা |
| `privacy/README.md` | নোট | — |
| `tor/DARK-WEB-ACCESS.md` + `tor/tor-proxy.pac` | নোট + config | Tor binary bundle সিদ্ধান্ত বাকি |
| `shield/LUMO-SHIELD.md` | integration নোট (কোড নয়) | adblock-rust FFI পুরোটাই বাকি |
| `update/update-config.json` + README | config placeholder | update server-ই নেই এখনো |
| `default-browser/DEFAULT-BROWSER.md` + `default-browser.json` | plan + config (first-run popup) | C++ patch লেখা হয়নি; shell-integration নাম মেলানো + Windows test বাকি |
| `args.gn` | config (GN flags) | ungoogled-এর flags.gn-এর সঙ্গে মেলানো |

## নিয়ম

- Patch ছোট রাখা (CHROMIUM-BASE-PLAN.md §2) — মাসিক update-এর খরচ এখানেই।
- Solid colour, gradient নয় — logo/design-এর সব জায়গায়।
- Brave নাম/logo/"Shields" নাম ব্যবহার নয় (trademark) — নিজের নাম **Lumo Shield**।
- Licence: Chromium BSD-3, ungoogled BSD-3, agent UI + SearXNG AGPL-3.0
  (release-এর সঙ্গে source প্রকাশ বাধ্যতামূলক), adblock-rust MPL-2.0।

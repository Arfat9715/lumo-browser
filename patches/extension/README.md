# Agent extension preload (component extension)

ধরন: integration নোট + config। কোড লেখা হয়নি, compile-test হয়নি।

## লক্ষ্য
`fork/`-এর agent extension (Ask Pip sidebar) Lumo Browser-এর ভেতরে বসানো,
যাতে আলাদা করে install না করেই প্রথম খোলাতেই পাওয়া যায়।

## সম্ভাব্য রাস্তা (base এলে যাচাই করে বাছতে হবে)
1. **Component extension (আসল Chromium পদ্ধতি):**
   `chrome/browser/extensions/component_loader.cc`-তে extension-এর
   manifest + resource register করা হয়; extension-এর ফাইল browser-এর
   resource (.pak) বা install folder-এ থাকে। এটা C++ patch — ছোট কিন্তু
   প্রতি Chromium update-এ মেলাতে হবে। Manifest V3 component extension-এর
   সীমাবদ্ধতা (service worker, sidePanel API) যাচাই জরুরি।
2. **External extension:** installer install folder-এ extension রেখে
   Chromium-এর external-extension JSON/registry ব্যবস্থায় বসায়।
   Patch লাগে না, user সরাতে পারে — কিন্তু "ভেতরে বসানো" ভাবটা কম,
   আর update আলাদা করে সামলাতে হয়।

প্রথমে রাস্তা 2 দিয়ে test release, পরে 1 — এই ক্রমটাই কম ঝুঁকির প্রস্তাব,
সিদ্ধান্ত আরাফাতের।

## Chrome extension support-এর সঙ্গে সম্পর্ক
User-এর Chrome extension (Web Store থেকে install সহ) আলাদা ব্যবস্থা —
`CHROME-EXTENSIONS.md` + `extension-support.json`। Agent preload-এর সঙ্গে
সংঘাত নেই: আলাদা ID/কাজ, একই preload পদ্ধতিতে helper-ও পাশাপাশি বসবে;
শুধু helper-এর update তালিকা থেকে agent-কে বাদ রাখতে হবে (যাচাই বাকি)।

## বাকি
- fork dist build করে আসল path/আকার জানা (`component-extension.json`-এর placeholder বদলানো)।
- Extension ID স্থির করা, update ব্যবস্থা (browser update-এর সঙ্গে একই প্যাকেজে)।
- API-KEY-AUDIT.md-এর gate পাশ করা।
- Sidebar খোলা/বন্ধ, model picker, কোনো default/preselected AI নয় — fork-এর
  বর্তমান আচরণ preload অবস্থায়ও একই আছে কিনা test।

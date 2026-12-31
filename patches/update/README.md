# Update ব্যবস্থা — placeholder

ধরন: config placeholder + নোট। Server নেই, কোড নেই, test নেই।

- Chromium-এর নিজের Omaha update ব্যবস্থা Google-কেন্দ্রিক; ungoogled সেটা
  সরিয়ে দেয়। Lumo-র জন্য বাস্তব রাস্তা: নিজের ছোট update feed
  (version + download URL + SHA-256 + signature) যা browser মাঝে মাঝে
  দেখে popup দেখায় (`design/update-popup.html`), user রাজি হলে installer
  নামিয়ে hash যাচাই করে চালায়।
- Code-signing certificate না থাকলে SmartScreen warning update-এর সময়ও
  আসবে — installer/README.md-র সৎ নির্দেশনা সেখানেও প্রযোজ্য।
- Feed host করার জায়গা (GitHub Releases-এর asset + ছোট JSON-ই যথেষ্ট হতে
  পারে) সিদ্ধান্ত বাকি; খরচ প্রায় শূন্য থেকে শুরু করা যায়।
- `update-config.json`-এর placeholder domain বদলে আসল না বসিয়ে
  কোনো build release নয়।

# Dark Web Access (Tor) — config/patch নোট

ধরন: নোট + PAC config। কোড লেখা হয়নি, Tor bundle করা হয়নি, test হয়নি।
Design: `../../design/tor-private.html`।

## আচরণ (লক্ষ্য)
- "Dark Web Access" window/profile: সব traffic Tor SOCKS5 দিয়ে যাবে।
- সাধারণ window-এ `.onion` ঠিকানা খুললে **blocked** পেজ: "এটা .onion ঠিকানা,
  Dark Web Access window-তে খুলুন" — চুপচাপ DNS-এ পাঠানো নয় (সেটা leak)।
- Tor চালু না থাকলে Dark Web window খুলবে না / পরিষ্কার error দেখাবে;
  কখনোই সরাসরি (clearnet) connection-এ fallback নয়। এটাই সবচেয়ে জরুরি নিয়ম।

## প্রস্তাবিত বাস্তবায়ন (base এলে যাচাই)
1. আলাদা profile/user-data-dir নিয়ে browser process:
   `--proxy-server=socks5://127.0.0.1:9050` (বা bundled Tor-এর port)
   সঙ্গে `--host-resolver-rules` দিয়ে সরাসরি DNS বন্ধ, যাতে .onion নাম
   local DNS resolver-এর কাছে না যায় (SOCKS5 remote DNS ব্যবহার হবে)।
   ঠিক flag-এর রূপ Chromium version অনুযায়ী যাচাই করতে হবে।
2. `.onion` block সাধারণ profile-এ: navigation intercept করে block পেজ
   (C++ patch, ছোট) — অথবা অন্তত PAC দিয়ে .onion-কে মৃত proxy-তে পাঠানো
   (`tor-proxy.pac` দেখো)। PAC একা যথেষ্ট নয়: DNS leak ও WebRTC leak
   আলাদা করে বন্ধ করতে হবে, সেটা patch ছাড়া পুরোপুরি হয় না।
3. WebRTC: Tor profile-এ `webrtc.ip_handling_policy` সবচেয়ে কড়া মানে
   বসানো; যাচাই ছাড়া "leak নেই" দাবি নয়।
4. Fingerprinting: Tor Browser-এর মতো শক্ত প্রতিরোধ Lumo-তে নেই —
   user-কে সৎভাবে বলতে হবে এটা Tor Browser-এর বিকল্প নয়, শুধু
   .onion খোলার সুবিধা।

## Tor binary — খোলা সিদ্ধান্ত
- এখন: user-এর নিজের Tor (Tor Browser/daemon, port 9050) ধরে config।
- পরে: Tor expert bundle bundle করা যায় (BSD licence, credit লাগবে),
  কিন্তু আকার বাড়ে + Tor update-এর দায়িত্ব Lumo-র ঘাড়ে আসে।
  সিদ্ধান্ত আরাফাতের, খরচ/আকার দেখিয়ে নিতে হবে।

## যাচাই তালিকা (base এলে)
- [ ] .onion সাধারণ window-এ blocked, DNS query বাইরে যায়নি (packet দেখে)
- [ ] Tor বন্ধ থাকলে Dark Web window clearnet-এ খোলে না
- [ ] check.torproject.org Tor দিয়ে যাচ্ছে দেখায়
- [ ] WebRTC leak test
- [ ] Download/history Dark Web profile-এ থেকে যায় না (বা সৎভাবে জানানো)

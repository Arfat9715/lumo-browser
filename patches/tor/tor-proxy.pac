// Lumo Dark Web Access — PAC config (ধরন: config, একা যথেষ্ট নয়)
// DARK-WEB-ACCESS.md পড়ো: PAC শুধু routing ঠিক করে; DNS/WebRTC leak
// বন্ধ করা আর .onion block পেজের জন্য patch লাগবে।
//
// ব্যবহারের ধারণা:
//  - Dark Web profile: সবকিছু Tor SOCKS5 (127.0.0.1:9050) দিয়ে।
//    Tor না চললে connection fail হবে — ইচ্ছা করেই কোনো DIRECT fallback নেই।
//  - সাধারণ profile-এ এই PAC ব্যবহার নয়; সেখানে .onion blocked পেজ দেখাবে।

function FindProxyForURL(url, host) {
  // Dark Web profile: সব traffic Tor দিয়ে, ব্যতিক্রম নেই।
  return "SOCKS5 127.0.0.1:9050";
}

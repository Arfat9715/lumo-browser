#!/usr/bin/env python3
"""Lumo branding বসানোর script — Chromium source tree-তে চালাতে হবে।

ধরন: script (এই VM-এ syntax যাচাই করা; আসল tree-তে চালানো হয়নি)।
কাজ:
  1. chrome/app/theme/chromium/BRANDING <- BRANDING.lumo দিয়ে বদলানো
     (আগেরটা BRANDING.orig হিসেবে রাখা হয়)
  2. brand/lumo-logo-*.png গুলো Chromium-এর icon জায়গাগুলোতে কপি করা
     (তালিকা নিচে ICON_TARGETS — version অনুযায়ী যাচাই লাগবে, কারণ
     Chromium icon-এর পথ মাঝে মাঝে বদলায়; যে পথ নেই সেটা skip করে
     report দেয়, চুপচাপ ভান করে না)

ব্যবহার:
  python3 apply-branding.py --chromium-src /path/to/chromium/src \
      --brand-dir ../../../../brand [--dry-run]
"""
import argparse, shutil, sys
from pathlib import Path

# (brand ফাইল, Chromium tree-তে সম্ভাব্য গন্তব্য) — যাচাই বাকি তালিকা।
ICON_TARGETS = [
    ("lumo-logo-16.png",  "chrome/app/theme/chromium/product_logo_16.png"),
    ("lumo-logo-32.png",  "chrome/app/theme/chromium/product_logo_32.png"),
    ("lumo-logo-48.png",  "chrome/app/theme/chromium/product_logo_48.png"),
    ("lumo-logo-64.png",  "chrome/app/theme/chromium/product_logo_64.png"),
    ("lumo-logo-128.png", "chrome/app/theme/chromium/product_logo_128.png"),
    ("lumo-logo-256.png", "chrome/app/theme/chromium/product_logo_256.png"),
    # Windows .ico: installer/lumo.ico আলাদা করে তৈরি (installer/make-ico.py);
    # Chromium build নিজের .ico বানায় chrome/app/chromium.ico থেকে —
    # সেটা বদলাতে হলে ওই পথে lumo.ico কপি করতে হবে (যাচাই বাকি)।
]

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--chromium-src", required=True)
    ap.add_argument("--brand-dir", required=True)
    ap.add_argument("--dry-run", action="store_true")
    a = ap.parse_args()
    src, brand = Path(a.chromium_src), Path(a.brand_dir)
    if not (src / "chrome/app/theme/chromium").is_dir():
        sys.exit(f"ভুল পথ মনে হচ্ছে: {src}/chrome/app/theme/chromium নেই")
    here = Path(__file__).resolve().parent
    branding_dst = src / "chrome/app/theme/chromium/BRANDING"
    print(f"BRANDING: {branding_dst}")
    if not a.dry_run:
        if branding_dst.exists():
            shutil.copy2(branding_dst, branding_dst.with_suffix(".orig"))
        shutil.copy2(here / "BRANDING.lumo", branding_dst)
    done, skipped = [], []
    for name, rel in ICON_TARGETS:
        s, d = brand / name, src / rel
        if not s.exists():
            skipped.append(f"{name} (brand ফোল্ডারে নেই)"); continue
        if not d.parent.is_dir():
            skipped.append(f"{rel} (গন্তব্য ফোল্ডার নেই — পথ বদলেছে?)"); continue
        print(f"icon: {name} -> {rel}")
        if not a.dry_run:
            shutil.copy2(s, d)
        done.append(rel)
    print(f"\nহয়েছে: {len(done)}  বাদ: {len(skipped)}")
    for s in skipped:
        print("  বাদ:", s)
    if skipped:
        print("বাদ যাওয়া গুলো হাতে যাচাই করতে হবে — script ভান করবে না।")

if __name__ == "__main__":
    main()

"""Stamp a copy of healthscan.cfm with its own one-time key and build time.

usage: python build_scan.py gdm-healthscan/healthscan.cfm out/healthscan.cfm [built_epoch]
Prints the key. The scan file runs only with ?key=<that key> and only for 48 hours.
"""
import secrets
import sys
import time

src, dst = sys.argv[1], sys.argv[2]
built = int(sys.argv[3]) if len(sys.argv) > 3 else int(time.time())
key = secrets.token_urlsafe(24)
text = open(src, encoding="utf-8").read()
text = text.replace("__SCAN_KEY__", key).replace("__BUILT_EPOCH__", str(built))
open(dst, "w", encoding="utf-8").write(text)
print(key)

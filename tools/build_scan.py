"""Build a ready-to-run copy of the scan.

usage (from the repository folder):  python3 tools/build_scan.py [out_dir] [built_epoch]
Writes out/gdm-healthscan/ (both files) and prints the key to use in the link.
The copy runs only with ?key=<that key> and only for 48 hours.
"""
import os
import secrets
import shutil
import sys
import time

here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
out = os.path.join(sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "out"), "gdm-healthscan")
built = int(sys.argv[2]) if len(sys.argv) > 2 else int(time.time())
key = secrets.token_urlsafe(24)
os.makedirs(out, exist_ok=True)
with open(os.path.join(here, "gdm-healthscan", "healthscan.cfm"), encoding="utf-8") as f:
    text = f.read()
text = text.replace("__SCAN_KEY__", key).replace("__BUILT_EPOCH__", str(built))
with open(os.path.join(out, "healthscan.cfm"), "w", encoding="utf-8") as f:
    f.write(text)
shutil.copy(os.path.join(here, "gdm-healthscan", "Application.cfc"), out)
print(f"Built {out}. Key: {key}")
print(f"Open: https://YOURSITE/gdm-healthscan/healthscan.cfm?key={key}")

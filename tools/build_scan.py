"""Build a ready-to-run copy of the scan for running through a web server.

usage (from the repository folder):
  python3 tools/build_scan.py [--root CODE_FOLDER] [--type health|lucee] [out_dir] [built_epoch]

Writes out/gdm-healthscan/ (all three files) and prints the key to use in the link.
The copy runs only with ?key=<that key> and only for 48 hours.
--root sets the folder to scan on the server, for code that is not in the folder
above gdm-healthscan, for example D:/sites/myapp.
Running offline with CommandBox needs no build: see README.md.
"""
import argparse
import os
import secrets
import shutil
import time

here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ap = argparse.ArgumentParser()
ap.add_argument("--root", default="")
ap.add_argument("--type", default="health", choices=["health", "lucee"],
                help="health (default) or lucee: the ColdFusion to Lucee scan")
ap.add_argument("out_dir", nargs="?", default=os.path.join(here, "out"))
ap.add_argument("built_epoch", nargs="?", type=int, default=None)
a = ap.parse_args()
if '"' in a.root or "#" in a.root:
    raise SystemExit("--root cannot contain \" or #")
out = os.path.join(a.out_dir, "gdm-healthscan")
built = a.built_epoch if a.built_epoch is not None else int(time.time())
key = secrets.token_urlsafe(24)
os.makedirs(out, exist_ok=True)
with open(os.path.join(here, "gdm-healthscan", "healthscan.cfm"), encoding="utf-8") as f:
    text = f.read()
text = (text.replace("__SCAN_KEY__", key)
            .replace("__BUILT_EPOCH__", str(built))
            .replace('"__SCAN_ROOT__"', '"' + a.root + '"')
            .replace('"__SCAN_TYPE__"', '"' + a.type + '"'))
with open(os.path.join(out, "healthscan.cfm"), "w", encoding="utf-8") as f:
    f.write(text)
for name in ("Application.cfc", "index.cfm"):
    shutil.copy(os.path.join(here, "gdm-healthscan", name), out)
print(f"Built {out}. Key: {key}")
if a.root:
    print(f"Scans: {a.root}")
if a.type == "lucee":
    print("Type: ColdFusion to Lucee scan")
print(f"Open: https://YOURSITE/gdm-healthscan/healthscan.cfm?key={key}")

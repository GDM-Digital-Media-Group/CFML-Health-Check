#!/bin/bash
# Run the scan against a site folder in a running ColdFusion or Lucee container,
# the way the browser page does: page, steps until done, download, delete.
# usage: tests/run_docker.sh CONTAINER PORT WEBROOT SITE_DIR [BUILT_EPOCH]
#   Lucee images (lucee/lucee):            WEBROOT=/var/www, container port 8888
#   Adobe images (adobecoldfusion/...):    WEBROOT=/app,     container port 8500
# Set SCAN_ROOT=/some/path to put the site there (outside the web root) and build with --root.
# Set SCAN_TYPE=lucee to build the ColdFusion to Lucee scan.
# Set STEP_SECONDS=1 to make each step short, so a site needs several steps.
# Each run uses a new folder name, because Lucee and Adobe CF cache compiled
# templates by path.
set -e
c=$1; port=$2; web=$3; site=$4; built=${5:-}
here=$(cd "$(dirname "$0")/.." && pwd)
d=gdm-healthscan-$RANDOM
tmp=$(mktemp -d)

key=$(python3 "$here/tools/build_scan.py" ${SCAN_ROOT:+--root "$SCAN_ROOT"} ${SCAN_TYPE:+--type "$SCAN_TYPE"} "$tmp/b" $built | sed -n "s/.*Key: //p"); mv "$tmp/b/gdm-healthscan" "$tmp/$d"

if [ -n "$SCAN_ROOT" ]; then docker exec "$c" mkdir -p "$SCAN_ROOT"; docker cp "$site/." "$c:$SCAN_ROOT/"; else docker cp "$site/." "$c:$web/"; fi
docker cp "$tmp/$d" "$c:$web/$d"
docker exec "$c" sh -c "chmod -R a+rwX $web"
u="localhost:$port/$d/healthscan.cfm"
echo "folder:    $(curl -s -o /dev/null -w "%{http_code}" "localhost:$port/$d/")"
echo "no key:    $(curl -s -o /dev/null -w '%{http_code}' "$u")"
echo "wrong key: $(curl -s -o /dev/null -w '%{http_code}' "$u?key=nope")"
echo "page:      $(curl -s -o "$tmp/page.html" -w '%{http_code}' "$u?key=$key") $(grep -c 'Download summary' "$tmp/page.html") button(s)"
echo "get early: $(curl -s -o /dev/null -w '%{http_code}' "$u?key=$key&do=get")"
for n in $(seq 1 200); do
  out=$(curl -s "$u?key=$key&do=step${STEP_SECONDS:+&seconds=$STEP_SECONDS}")
  echo "step $n:    $out"
  case "$out" in *'"running"'*) ;; *) break ;; esac
done
curl -s -o "$tmp/summary.json" -w "get:       %{http_code}\n" "$u?key=$key&do=get"
cat "$tmp/summary.json"; echo
echo "get again: $(curl -s -o /dev/null -w '%{http_code}' "$u?key=$key&do=get")"
echo "finish:    $(curl -s "$u?key=$key&do=finish")"
docker exec "$c" sh -c "test -e $web/$d && echo 'scan folder still present' || echo 'scan folder removed'"

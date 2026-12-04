#!/bin/bash
# sweet-batch-check.sh TAG : pass/fail lines for the visible-fault batch (0189+) in logs/xnu-TAG.txt
#   health: panic, SpringBoard execs, metaltest result, freezes, swaps/s
#   brightness (xnu 0175, sweetbacklight=2), Files (xnu 0176, sweetsbext=1), wallpaper (metal 0025, sweetmetal_xr=1)
cd "$(dirname "$0")/.."
L=logs/xnu-$1.txt
[ -f "$L" ] || { echo "no $L" >&2; exit 2; }
c() { rg -a -c "$1" "$L" 2>/dev/null || echo 0; }
echo "== $1 ($(wc -c < "$L") bytes)"
echo "health: panic $(c 'panic\(') | SpringBoard exec $(c 'exec SpringBoard') | backboardd exec $(c 'exec backboardd') | freeze $(c 'SWEET FREEZE')"
rg -a -o 'METALTEST: done [^|]{0,40}' "$L" | tail -1
echo "crashes: $(rg -a -o 'CRASH [A-Za-z.]+\[' "$L" | sort | uniq -c | sort -rn | head -6 | tr '\n' ' ')"
echo "-- brightness"
rg -a -o 'SWEET BL: [^|]{0,100}' "$L" | sort | uniq -c | sort -rn | head -14
echo "-- files / sandbox"
rg -a -o 'SWEET Sandbox: (issue|consume|[A-Za-z.]+ op [56])[^|]{0,140}' "$L" | head -12
echo "LocalStorageFileProvider exec $(c 'exec LocalStorageFileProvider') | fileproviderd exec $(c 'exec fileproviderd')"
echo "-- wallpaper"
echo "XR alias said $(c 'XR formats: served') | CAMetalLayerInvalid $(c "exception 'CAMetalLayerInvalid'") | AegirPoster exec $(c 'exec AegirPoster') | PosterBoard exec $(c 'exec PosterBoard')"

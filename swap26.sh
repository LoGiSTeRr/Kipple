#!/bin/bash
# What a full disk does to a Mac that runs out of memory: a program wants more memory than the Mac has, with a lot of space free and with little.
[ "$GITHUB_ACTIONS" = "true" ] && [ "$(uname)" = "Darwin" ] || { echo "This only runs on a GitHub macOS runner."; exit 1; }
cd "$(dirname "$0")" || exit 1
OUT="$PWD/lab.md"; mkdir -p ~/lab shots; limit() { local t=$1; shift; perl -e 'alarm shift; exec @ARGV' "$t" "$@"; }
echo "# Memory and free space, macOS $(sw_vers -productVersion), $(sysctl -n machdep.cpu.brand_string), $(($(sysctl -n hw.memsize)/1073741824)) GB of memory, $(date -u +%F) ${GITHUB_SHA::7}" > "$OUT"
cat > ~/lab/mem.py <<'P'
import os, sys, time
gb = float(sys.argv[1]); blocks = []; t = time.perf_counter()
for i in range(int(gb * 16)):
    blocks.append(bytearray(os.urandom(64 * 2**20)))
    if i % 32 == 31: print(f"  {(i + 1) / 16:.0f} GB after {time.perf_counter() - t:.1f} s", flush=True)
t = time.perf_counter()
for b in blocks:
    for k in range(0, len(b), 16384): b[k] = (b[k] + 1) % 256
print(f"  touched all of it again in {time.perf_counter() - t:.1f} s", flush=True)
P
for gb in 999 10 5 3 999; do f=$(python3 work.py leave $gb); { echo; echo "## $f"; sysctl -n vm.swapusage; } >> "$OUT"
  for want in 6 10 14; do echo "$want GB wanted:" >> "$OUT"; limit 110 python3 ~/lab/mem.py $want >> "$OUT" 2>&1; echo "  ended with $?, $(python3 work.py free) GB free, $(sysctl -n vm.swapusage)" >> "$OUT"; screencapture -x "shots/mem-$gb-$want.png"; sleep 6; done
done
log show --last 25m --predicate 'process == "kernel" AND (eventMessage CONTAINS "memorystatus: killing" OR eventMessage CONTAINS "low swap" OR eventMessage CONTAINS "out of swap")' --style compact 2>/dev/null | tail -15 | cut -c1-220 >> "$OUT"
for s in shots/*.png; do sips -Z 1000 "$s" >/dev/null; done

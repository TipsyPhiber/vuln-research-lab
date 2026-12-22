#!/bin/bash
# Replay each unique crash under the ASan build and collect the one-line cause.
# Usage (inside the lab): ./triage.sh swftophp
C="${1:-swftophp}"; cd "/fuzz/campaigns/$C"
TARGET=/fuzz/targets/libming/util/swftophp
CR=out/default/crashes
[ -d "$CR" ] || { echo "no crashes dir yet"; exit 0; }
n=0
for f in "$CR"/id:*; do
  [ -e "$f" ] || continue
  n=$((n+1))
  line=$(ASAN_OPTIONS=abort_on_error=0:detect_leaks=0 "$TARGET" "$f" 2>&1 \
         | grep -m1 -E "ERROR: AddressSanitizer|SUMMARY: AddressSanitizer" | sed 's/^ *//')
  printf '%-45s %s\n' "$(basename "$f")" "${line:-no ASan report (exit $?)}"
done
echo "[*] $n crash files"
echo "[*] de-duplicate by the SUMMARY line; that bucket count is your real bug count"

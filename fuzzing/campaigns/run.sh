#!/bin/bash
# Run an AFL++ campaign. Usage (inside the lab): ./run.sh swftophp
# Runs in the foreground with the AFL status screen. Ctrl-C to stop; resume
# later by running the same command (AFL continues from out/).
set -e
C="${1:-swftophp}"
cd "/fuzz/campaigns/$C"
TARGET=/fuzz/targets/libming/util/swftophp
export AFL_SKIP_CPUFREQ=1 AFL_IMPORT_FIRST=1
RESUME=""; [ -d out/default/queue ] && RESUME="-" && echo "[*] resuming existing campaign"
exec afl-fuzz -i "${RESUME:-seeds}" -o out -m none -t 2000 -- "$TARGET" @@

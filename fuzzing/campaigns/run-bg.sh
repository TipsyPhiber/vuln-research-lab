#!/bin/bash
# Start a campaign detached, logging to out/fuzz.log, so it survives closing the shell.
# Usage (inside the lab): ./run-bg.sh swftophp ; then: tail -f campaigns/swftophp/out/fuzz.log
set -e
C="${1:-swftophp}"; cd "/fuzz/campaigns/$C"
TARGET=/fuzz/targets/libming/util/swftophp
export AFL_SKIP_CPUFREQ=1 AFL_NO_UI=1 AFL_IMPORT_FIRST=1
RESUME="seeds"; [ -d out/default/queue ] && RESUME="-"
mkdir -p out
nohup afl-fuzz -i "$RESUME" -o out -m none -t 2000 -- "$TARGET" @@ >out/fuzz.log 2>&1 &
echo "[*] campaign $C running as PID $! ; log: campaigns/$C/out/fuzz.log"

#!/bin/bash
# Downloads the fuzzing target, libming 0.4.8, into fuzzing/targets/libming.
# Run this on the host: the lab container has no network. Then build it inside
# fuzzing/shell.sh as the README describes.
set -euo pipefail
cd "$(dirname "$0")"
if [ -d libming ]; then echo "fuzzing/targets/libming already exists"; exit 0; fi
mkdir -p download
curl -fsSL -o download/src.tar.gz https://github.com/libming/libming/archive/refs/tags/ming-0_4_8.tar.gz
tar xzf download/src.tar.gz
mv libming-ming-0_4_8 libming
echo "[*] libming 0.4.8 is in fuzzing/targets/libming. Next: fuzzing/shell.sh"

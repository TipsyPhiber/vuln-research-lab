#!/bin/bash
# Downloads everything the Android track needs (all git-ignored):
#   frida-venv/              Frida command-line tools (Python venv, at the repo root)
#   android/tools/jadx/      jadx decompiler
#   android/tools/frida-server   Frida server for the x86_64 emulator
#   android/apks/            OWASP MASTG UnCrackable crackmes, checksums verified
# Safe to re-run: anything already present is skipped.
set -euo pipefail
cd "$(dirname "$0")"
LAB="$(cd .. && pwd)"

FRIDA_VERSION=17.25.2        # frida-server must match the frida Python package
FRIDA_TOOLS_VERSION=14.11.0
JADX_VERSION=1.5.6
MASTG=https://github.com/OWASP/mastg/raw/master/Crackmes/Android

if [ ! -x "$LAB/frida-venv/bin/frida" ]; then
  echo "[*] Frida $FRIDA_VERSION -> frida-venv/"
  python3 -m venv "$LAB/frida-venv"
  "$LAB/frida-venv/bin/pip" install -q "frida==$FRIDA_VERSION" "frida-tools==$FRIDA_TOOLS_VERSION"
fi

mkdir -p tools apks

if [ ! -x tools/jadx/bin/jadx ]; then
  echo "[*] jadx $JADX_VERSION -> android/tools/jadx/"
  curl -fsSL -o tools/jadx.zip "https://github.com/skylot/jadx/releases/download/v$JADX_VERSION/jadx-$JADX_VERSION.zip"
  unzip -q -o tools/jadx.zip -d tools/jadx && rm tools/jadx.zip
  chmod +x tools/jadx/bin/*
fi

if [ ! -x tools/frida-server ]; then
  echo "[*] frida-server $FRIDA_VERSION (android-x86_64) -> android/tools/frida-server"
  curl -fsSL "https://github.com/frida/frida/releases/download/$FRIDA_VERSION/frida-server-$FRIDA_VERSION-android-x86_64.xz" \
    | xz -d > tools/frida-server.part
  mv tools/frida-server.part tools/frida-server
  chmod +x tools/frida-server
fi

for n in 1 2 3; do
  f="UnCrackable-Level$n.apk"
  [ -f "apks/$f" ] || { echo "[*] $f -> android/apks/"; curl -fsSL -o "apks/$f" "$MASTG/Level_0$n/$f"; }
done

# The write-ups were made against these exact builds. If a checksum fails, upstream has
# changed the APK: the levels may still work, but offsets in the write-ups may differ.
(cd apks && sha256sum -c --quiet <<'EOF'
1da8bf57d266109f9a07c01bf7111a1975ce01f190b9d914bcd3ae3dbef96f21  UnCrackable-Level1.apk
4c7980ef1f6cc29508f38417c2a5b5b7721eeb4a3d7f00a0c1a08f5192fa6ddd  UnCrackable-Level2.apk
6827f776b7d2844342711be6f13695ae8d1a5f209fc0072dbaf8b85e2fcff4b7  UnCrackable-Level3.apk
EOF
)
echo "[*] Done. Next: android/start.sh"

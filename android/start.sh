#!/bin/bash
# Boots the emulator (if it isn't running), gets a root adb shell, and starts frida-server.
# Run android/setup.sh once first. Then: source frida-venv/bin/activate && frida-ps -U
LAB="$(cd "$(dirname "$0")/.." && pwd)"
SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Android/Sdk}}"
ADB="$SDK/platform-tools/adb"
AVD="${AVD:-vr_lab}"

if ! "$ADB" devices | grep -q emulator; then
  "$SDK/emulator/emulator" -avd "$AVD" -no-snapshot -no-boot-anim >/dev/null 2>&1 &
  "$ADB" wait-for-device
  until [ "$("$ADB" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; do sleep 2; done
fi
"$ADB" root >/dev/null; sleep 2; "$ADB" wait-for-device

if ! "$ADB" shell test -x /data/local/tmp/frida-server; then
  "$ADB" push "$LAB/android/tools/frida-server" /data/local/tmp/frida-server >/dev/null
  "$ADB" shell chmod 755 /data/local/tmp/frida-server
fi
"$ADB" shell "pidof frida-server >/dev/null || (nohup /data/local/tmp/frida-server >/dev/null 2>&1 &)"
sleep 2; "$LAB/frida-venv/bin/frida-ps" -U | head -3 && echo "Ready: emulator rooted, frida-server running."

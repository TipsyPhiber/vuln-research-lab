# Android reverse engineering

Work through the OWASP MASTG **UnCrackable** crackmes on a rooted emulator, using jadx for
static analysis and Frida for runtime hooks.

| Level | What's new | Write-up |
| --- | --- | --- |
| 1 | Java root checks, a hard-coded AES secret, spawn vs. attach | [`notes/level1/WALKTHROUGH.md`](notes/level1/WALKTHROUGH.md) |
| 2 | JNI, a native secret check, fork/ptrace anti-debugging, reading arm64, filtering libc hooks by caller | [`notes/level2/WALKTHROUGH.md`](notes/level2/WALKTHROUGH.md) |
| 3 | Tamper detection and integrity checks | In progress |

The write-ups give away the secrets. Try each level yourself first.

## 1. Create the emulator (once)

Install the Android SDK command-line tools, then:

```bash
sdkmanager "platform-tools" "emulator" "system-images;android-34;google_apis;x86_64"
avdmanager create avd -n vr_lab -k "system-images;android-34;google_apis;x86_64"
```

Use a `google_apis` image, not `google_play`. Only `google_apis` images allow `adb root`, which
Frida needs. If your SDK isn't in `~/Android/Sdk`, set `ANDROID_HOME`. If you name the AVD
something else, set `AVD=<name>` before running `start.sh`.

## 2. Download the tools and crackmes (once)

```bash
android/setup.sh
```

This puts everything in git-ignored folders:

| Path | What |
| --- | --- |
| `frida-venv/` (repo root) | Frida 17.25.2 command-line tools in a Python venv |
| `android/tools/jadx/` | jadx 1.5.6 |
| `android/tools/frida-server` | Frida server for the x86_64 emulator. Its version must match the Python package. |
| `android/apks/` | The three UnCrackable APKs, verified against pinned SHA-256 checksums |

## 3. Start a session

```bash
android/start.sh                  # boots the emulator, roots adb, starts frida-server
source frida-venv/bin/activate
frida-ps -U | head                # any process list means Frida can see the device
```

Then open a walkthrough. The commands in each one assume `LAB` is set to the repo root
(Step 0 of each walkthrough sets it).

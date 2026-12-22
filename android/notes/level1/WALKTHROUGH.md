# UnCrackable Level 1 — walkthrough

Target: OWASP MASTG **UnCrackable-Level1.apk** (`owasp.mstg.uncrackable1`), a training crackme.
Goal: get past the root check and recover the secret string.
Environment: `vr_lab` emulator (Android 14, x86_64, `google_apis`, root via `adb root`), Frida 17.25.2, jadx 1.5.6.

Everything referenced here is in this folder:

| Path | What it is |
|---|---|
| `img/` | Screenshots taken with `adb exec-out screencap -p` |
| `decompiled/` | jadx output (`decompiled/sources/sg/vantagepoint/...`) |
| `hook.js` | The Frida script |
| `frida-run1.log` | Frida's console output from the run |

---

## Step 0 — start the lab

```bash
export LAB=$(git rev-parse --show-toplevel)   # the repo root; the commands below use it
$LAB/android/start.sh                 # boots emulator, adb root, starts frida-server
source $LAB/frida-venv/bin/activate
frida-ps -U | head                        # any process list = Frida can see the device
```

## Step 1 — run the app and see what it does

```bash
adb shell am start -n owasp.mstg.uncrackable1/sg.vantagepoint.uncrackable1.MainActivity
```

![launch](img/01-launch.png)

One text box and a VERIFY button. On a "normal" rooted phone the app would show **"Root detected!"**
and exit here. On this emulator it doesn't — keep that in mind; Step 4 shows why.

## Step 2 — decompile with jadx

```bash
$LAB/android/tools/jadx/bin/jadx-gui $LAB/android/apks/UnCrackable-Level1.apk &
# or headless, what I used:
$LAB/android/tools/jadx/bin/jadx -d decompiled $LAB/android/apks/UnCrackable-Level1.apk
```

The app is only five small classes, and the names are obfuscated (`a`, `b`, `c`). Read them in this order:

**`MainActivity.onCreate`**: the startup checks. Any `true` shows a dialog whose OK button calls `System.exit(0)`.

```java
if (c.a() || c.b() || c.c()) { a("Root detected!"); }
if (b.a(getApplicationContext())) { a("App is debuggable!"); }
```

**`sg.vantagepoint.a.c`**: three classic root checks.
- `c.a()`: is there an `su` binary anywhere on `$PATH`?
- `c.b()`: does `Build.TAGS` contain `test-keys`?
- `c.c()`: do any of seven known SuperSU file paths exist?

**`MainActivity.verify`**: VERIFY calls `sg.vantagepoint.uncrackable1.a.a(input)`, which shows "Success!" if it returns true.

**`sg.vantagepoint.uncrackable1.a.a(String)`**: the secret check:

```java
bArrA = sg.vantagepoint.a.a.a(b("8d127684cbc37c17616d806cf50473cc"),
        Base64.decode("5UJiFctbmgbDoLXmpL12mkno8HT4Lv8dlat8FxR2GOc=", 0));
return str.equals(new String(bArrA));
```

**`sg.vantagepoint.a.a.a(key, ciphertext)`**: AES decryption (`Cipher.getInstance("AES")` is ECB with PKCS#5/7 padding on Android).

**The key insight:** the app *decrypts the real secret at runtime and compares it to your input*. So the plaintext
secret passes through `sg.vantagepoint.a.a.a()` every time you press VERIFY. That's the hook point.

## Step 3 — plan the hooks

| Hook | Why |
|---|---|
| `sg.vantagepoint.a.c.a/b/c` → return `false` | Neutralise root detection *at its source* rather than hooking `System.exit` |
| `sg.vantagepoint.a.a.a` → call the original, log the return value | The return value **is** the secret |

Hooking the root checks rather than `System.exit` is the better habit. It's targeted, it doesn't break other
code paths that call `exit`, and logging the real return value first tells you which check would have fired.

## Step 4 — write and run the Frida script

See [`hook.js`](hook.js). The core of it:

```js
Java.perform(() => {
  const RootCheck = Java.use('sg.vantagepoint.a.c');
  ['a', 'b', 'c'].forEach(name => {
    RootCheck[name].implementation = function () {
      const real = this[name]();                 // call the original first
      console.log(`[root] c.${name}() real=${real}  -> returning false`);
      return false;
    };
  });

  const Crypto = Java.use('sg.vantagepoint.a.a');
  Crypto.a.implementation = function (key, ciphertext) {
    const plain = this.a(key, ciphertext);       // let the app decrypt for us
    console.log(`[aes]  plaintext  = "${str(plain)}"`);
    return plain;
  };
});
```

`-f` **spawns** the app with the hooks in place *before* `onCreate` runs. Attaching to an already-running app
would be too late for the root check.

```bash
frida -U -f owasp.mstg.uncrackable1 -l hook.js
```

Output at launch:

```
Spawned `owasp.mstg.uncrackable1`. Resuming main thread!
[*] hooks installed
[root] c.a() real=false  -> returning false
[root] c.b() real=false  -> returning false
[root] c.c() real=false  -> returning false
```

![hooked launch](img/02-hooked-launch.png)

**Finding:** all three root checks really return `false` on this emulator, which is why Step 1 showed no dialog:
- `Build.TAGS` is `dev-keys`, not `test-keys` (check with `adb shell getprop ro.build.tags`), so `c.b()` is false.
- `/system/xbin/su` *does* exist and *is* on `$PATH`, yet `c.a()` returns false. My hypothesis is that SELinux
  stops an untrusted app from stat-ing the `su` binary, so `File.exists()` returns false. **This is unconfirmed.**
  To check it, look for `avc: denied` lines in `adb logcat` while the app starts.
- None of the 2014-era SuperSU paths in `c.c()` exist on a modern image.

The hook still matters: on a Magisk-rooted physical phone, some of these checks can fire.

## Step 5 — trigger the decrypt and read the secret

Type anything and press VERIFY:

![wrong guess](img/03-wrong-guess.png)

The hook fires anyway, because the comparison happens *after* decryption:

```
[aes]  key        = 8d127684cbc37c17616d806cf50473cc
[aes]  ciphertext = e5426215cb5b9a06c3a0b5e6a4bd769a49e8f074f82eff1d95ab7c17147618e7
[aes]  plaintext  = "I want to believe"
```

## Step 6 — enter the secret

![success](img/04-success.png)

## Step 7 — cross-check statically (no Frida)

The key and ciphertext are both hard-coded, so the same answer falls out offline:

```bash
echo "5UJiFctbmgbDoLXmpL12mkno8HT4Lv8dlat8FxR2GOc=" | base64 -d \
  | openssl enc -d -aes-128-ecb -K 8d127684cbc37c17616d806cf50473cc
# I want to believe
```

## Takeaways

- **Static first, then dynamic.** jadx told me exactly which method to hook. Frida just confirmed it at runtime.
- **Hook where the secret is used, not where it's stored.** Any check of the form "decrypt the secret, then
  compare" leaks the plaintext to a hook on the decrypt or on `String.equals`.
- **Spawn vs. attach.** Startup checks run in `onCreate`, so you need `frida -f` (spawn) to hook before they run.
- **Root detection is fragile.** These checks miss modern root completely. That's a defensive lesson too.
- **Level 1 is all Java.** Level 2 moves the secret check into a native library (`libfoo.so`, which ships with
  **arm64-v8a** and x86_64 builds), so that's where JNI, `Interceptor.attach` and ARM64 reversing come in.

## Try it yourself

1. `adb uninstall owasp.mstg.uncrackable1 && adb install $LAB/android/apks/UnCrackable-Level1.apk`
2. Write your own hook script from scratch, without copying `hook.js`. Then try a variant that hooks
   `java.lang.String.equals` instead of the AES function.
3. Check the SELinux hypothesis in Step 4 with `adb logcat`.
4. Take your own screenshots with `adb exec-out screencap -p > shot.png`.

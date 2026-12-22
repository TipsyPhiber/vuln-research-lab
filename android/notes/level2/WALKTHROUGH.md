# UnCrackable Level 2 — walkthrough

Target: OWASP MASTG **UnCrackable-Level2.apk** (`owasp.mstg.uncrackable2`), a training crackme.
New since Level 1: the secret check moves into a **native library** (`libfoo.so`) called through **JNI**, and
there's a **native anti-debugging** routine.
Environment: `vr_lab` emulator (Android 14, x86_64, root via `adb root`), Frida 17.25.2, jadx 1.5.6, NDK LLVM tools.

| Path | What it is |
|---|---|
| `img/` | Screenshots (`adb exec-out screencap -p`) |
| `decompiled/` | jadx output |
| `lib/lib/<abi>/libfoo.so` | The native library, extracted for all four ABIs |
| `disasm-arm64.txt` | arm64 disassembly of every function discussed below |
| `hook.js` | Frida script: Java root hooks + native `fork`/`strncmp` hooks |
| `hook-force.js` | Same script with `FORCE_SUCCESS = true` (return-value bypass) |
| `frida-run1.log`, `frida-run2-force.log` | Frida console output from both runs |

---

## Step 0 — set up

```bash
export LAB=$(git rev-parse --show-toplevel)   # the repo root; the commands below use it
$LAB/android/start.sh
source $LAB/frida-venv/bin/activate
adb install $LAB/android/apks/UnCrackable-Level2.apk
```

## Step 1 — run it: the app dies on launch

```bash
adb shell am start -n owasp.mstg.uncrackable2/sg.vantagepoint.uncrackable2.MainActivity
```

The app flashes and you're back on the home screen:

![dies on launch](img/01-dies-on-launch.png)

`adb logcat` shows why, and it's not a root check:

```
E AndroidRuntime: FATAL EXCEPTION: main          <- pid 6587, NOT the app's pid (6565)
E AndroidRuntime: java.lang.RuntimeException: Unable to start activity ...: Bad file descriptor
E AndroidRuntime:   at android.os.IServiceManager$Stub$Proxy.checkService(...)
I ActivityManager: Process owasp.mstg.uncrackable2 (pid 6565) has died
```

A *second* process with the app's code crashed, and then the app itself exited. Keep that in mind for Step 3.

## Step 2 — the Java side (jadx)

```bash
$LAB/android/tools/jadx/bin/jadx -d decompiled $LAB/android/apks/UnCrackable-Level2.apk
```

`MainActivity`:

```java
static { System.loadLibrary("foo"); }          // loads libfoo.so
private native void init();

protected void onCreate(Bundle bundle) {
    init();                                    // native, runs FIRST
    if (b.a() || b.b() || b.c()) { a("Root detected!"); }      // same 3 root checks as Level 1
    if (a.a(getApplicationContext())) { a("App is debuggable!"); }
    new AsyncTask<...>() {                      // polls Debug.isDebuggerConnected() every 100 ms
        ...                                     // and shows "Debugger detected!" (a Java debugger, not Frida)
    }.execute(null, null, null);
    this.m = new CodeCheck();
    ...
}
```

`CodeCheck`:

```java
private native boolean bar(byte[] bArr);
public boolean a(String str) { return bar(str.getBytes()); }
```

So both the interesting check (`bar`) and the thing killing the app (`init`) are **native**. Time to leave Java.

## Step 3 — the native side (arm64 static analysis)

The APK ships `libfoo.so` for four ABIs:

```bash
unzip -o UnCrackable-Level2.apk 'lib/*' -d lib
file lib/lib/*/libfoo.so      # arm64-v8a, armeabi-v7a, x86, x86_64
```

The emulator runs the **x86_64** build, but real phones run **arm64-v8a**, so that's the one I read. The NDK
ships the LLVM tools:

```bash
T=$ANDROID_HOME/ndk/28.2.13676358/toolchains/llvm/prebuilt/linux-x86_64/bin   # use the NDK version you have
$T/llvm-nm -D --defined-only lib/lib/arm64-v8a/libfoo.so | grep Java_
#   0000000000000dac T Java_sg_vantagepoint_uncrackable2_CodeCheck_bar
#   0000000000000d8c T Java_sg_vantagepoint_uncrackable2_MainActivity_init
$T/llvm-nm -D --undefined-only lib/lib/arm64-v8a/libfoo.so
#   fork getppid ptrace waitpid pthread_create _exit strncmp ...   <- anti-debug + compare
```

The JNI functions are found by **name** (`Java_<package>_<class>_<method>`), not registered with
`RegisterNatives`, so the exports map one-to-one onto the Java `native` methods.

### 3a. `bar()` — the secret check

Full listing in `disasm-arm64.txt`. Annotated:

```asm
dac: sub  sp, sp, #0x50
db8: stp  x29, x30, [sp, #0x40]      ; save frame pointer + link register (AAPCS64 frame record)
dc0: mrs  x22, TPIDR_EL0             ; thread pointer...
dc4: ldr  x8, [x22, #0x28]           ; ...+0x28 = Bionic's stack-guard slot -> stack canary
dc8: mov  x19, x2                    ; x2 = 3rd arg = jbyteArray (x0 = JNIEnv*, x1 = this)
dcc: mov  x20, x0                    ; x20 = JNIEnv*
dd8: adrp x8, 0x13000
ddc: ldrb w8, [x8, #0xc]             ; global flag at 0x1300c...
de0: cmp  w8, #0x1
de4: b.ne fail                       ; ...must be 1 (set by init()), else return false

dec: ldr  q0, [x8, #0xea0]           ; 16 bytes from .rodata      = "Thanks for all t"
df0: mov  w8, #0x6568                ;
df4: movk w8, #0x6620, lsl #16       ; w8  = 0x66206568 (LE)      = "he f"
df8: mov  w9, #0x7369                ; w9  = 0x7369               = "is"
dfc: mov  w10, #0x68                 ; w10 = 0x68                 = "h"
e08: str  q0,  [sp]                  ; build the string on the stack:
e0c: str  w8,  [sp, #0x10]           ;   sp+0x00 "Thanks for all t"
e10: strh w9,  [sp, #0x14]           ;   sp+0x10 "he f"   sp+0x14 "is"   sp+0x16 "h"
e14: strb w10, [sp, #0x16]           ;   -> "Thanks for all the fish"

e28: ldr  x8, [x8, #0x5c0]           ; JNIEnv vtable slot 0x5c0/8 = 184 = GetByteArrayElements
e2c: blr  x8                         ; x21 = pointer to your input bytes
e40: ldr  x8, [x8, #0x558]           ; slot 0x558/8 = 171 = GetArrayLength
e44: blr  x8
e48: cmp  w0, #0x17                  ; length must be exactly 23...
e4c: b.ne fail                       ; ...or it doesn't even compare
e50: mov  x1, sp                     ; strncmp(input, secret, 23)
e54: mov  w2, #0x17
e5c: bl   strncmp@plt
e60: cbz  w0, success                ; 0 -> return true
```

Decoding the constants:

```python
d = open('lib/lib/arm64-v8a/libfoo.so', 'rb').read()
d[0xea0:0xeb0] + (0x66206568).to_bytes(4, 'little') + (0x7369).to_bytes(2, 'little') + b'\x68'
# b'Thanks for all the fish'   (23 bytes)
```

The secret never appears as one string in the binary (`strings` won't find it). It's split across a
`.rodata` load and immediates, which is a cheap trick against `strings`/grep. Reading the assembly gets past it.

### 3b. `init()` and the anti-debug routine

```asm
init:
d94: bl   0x918                      ; anti-debug routine
d98: adrp x8, 0x13000
da0: strb w9, [x8, #0xc]             ; flag = 1   <- the flag bar() checks
```

So you **can't just skip `init()`**: `bar()` would always return false.

```asm
0x918 (anti-debug):
934: bl   fork
93c: str  w0, [x8, #0x8]             ; save child pid in a global
940: cbz  w0, child                  ; fork() == 0 -> we are the child
     ; parent:
958: bl   pthread_create(watcher @0x8dc)
95c: b    return
child:
960: bl   getppid
978: bl   ptrace(PTRACE_ATTACH=0x10, ppid)   ; occupy the parent's single tracer slot
97c: cbnz x0, return                 ; *** attach failed -> RETURN (not exit!) ***
990: ...  ptrace(PTRACE_CONT=7) / waitpid loop, _exit(0) when the parent dies

0x8dc (parent's watcher thread):
8f8: bl   waitpid(child_pid)
914: bl   _exit(0)                   ; child died -> kill the app
```

**The idea:** a process can have only one tracer, so if the app's own child is already attached, `gdb`/`strace`
can't attach.

**Why it kills the app on Android 14:** the child's `PTRACE_ATTACH` fails. My hypothesis, not yet confirmed: an
untrusted app's process isn't allowed to ptrace its parent. Check `adb logcat | grep avc` and
`adb shell cat /proc/sys/kernel/yama/ptrace_scope`. Then at `0x97c` the child *returns* into `init()` and carries on
running the app's Java code in a forked copy of the process. Its Binder file descriptor isn't valid after `fork`,
so it crashes ("Bad file descriptor", Step 1). The parent's watcher sees the child die and calls `_exit(0)`.
That's the whole crash in Step 1, explained from the disassembly.

The x86_64 build has the same logic (`fork` at `+0x8e5`, `cmp $0x17` at `+0x1181`, `strncmp` at `+0x1191`),
so the hooks below work on the emulator.

## Step 4 — the hook plan

| Problem | Hook |
|---|---|
| Anti-debug fork/ptrace kills the app | Replace libc `fork()`, **only for calls from libfoo**, so it returns `0`. The app takes the child branch in its own process: the attach fails harmlessly, the routine returns, and `init()` still sets the flag. No child process, no watcher thread. |
| Root checks | Same as Level 1, now in `sg.vantagepoint.a.b` |
| Read the secret | `Interceptor.attach` on libc `strncmp`, filtered to calls from libfoo, and read `args[1]` |
| Bypass without the secret (optional) | `Interceptor.attach` on `Java_..._CodeCheck_bar`, then `retval.replace(1)` in `onLeave` |

Two native-hooking details matter here:
- **Filter by caller.** `strncmp` and `fork` are called all over the process. `this.returnAddress` is compared
  against `libfoo.so`'s base and size, so only libfoo's calls are touched.
- **Timing.** `libfoo.so` isn't loaded yet when the script starts (`System.loadLibrary` runs in a static
  initializer), but `libc.so` always is. So the script hooks **libc** functions immediately and checks for libfoo lazily.

## Step 5 — run it

```bash
frida -U -f owasp.mstg.uncrackable2 -l hook.js
```

```
[*] fork hook installed
[*] native strncmp hook installed
Spawned `owasp.mstg.uncrackable2`. Resuming main thread!
[*] Java hooks installed
[fork] called from libfoo+0x8ea -> returning 0 (no child)      <- anti-debug neutralised
[root] b.a() real=false  -> returning false
[root] b.b() real=false  -> returning false
[root] b.c() real=false  -> returning false
```

(`+0x8ea` is the return address, the instruction right after `call fork@plt` at `+0x8e5` in the x86_64 build.)

The app now survives launch:

![hooked launch](img/02-hooked-launch.png)

## Step 6 — read the secret

**Guess 1: `wrongguess` (10 chars).** "Nope", and **no** `strncmp` line in the log. That matches `cmp w0, #0x17`:
the wrong length never reaches the compare.

![short guess](img/03-short-guess.png)

**Guess 2: 23 × `A`.** Still "Nope", but now the hook fires:

```
[strncmp] called from libfoo+0x1196, n=23
[strncmp]   your input = "AAAAAAAAAAAAAAAAAAAAAAA"
[strncmp]   secret     = "Thanks for all the fish"
```

![23-char guess](img/04-23-char-guess.png)

The hook and the static decoding from Step 3a agree.

## Step 7 — enter the secret

```
[strncmp]   your input = "Thanks for all the fish"
[strncmp]   secret     = "Thanks for all the fish"
```

![success](img/05-success.png)

## Step 8 — bonus: bypass without knowing the secret

```bash
frida -U -f owasp.mstg.uncrackable2 -l hook-force.js     # FORCE_SUCCESS = true
```

```
[*] bar() hooked at 0x778e78a71110 (libfoo base 0x778e78a70000)
[bar] real return = 0  -> forcing 1
```

Input: `literally anything`.

![forced success](img/06-forced-success.png)

Recovering the secret and forcing the return value are two different results. The first reads data out of the
app. The second changes its control flow. A real app that gates features on a native boolean is exposed to the second.

## Takeaways

- **JNI is the seam.** The Java side only says `native boolean bar(byte[])`. The real logic sits behind a
  `Java_<pkg>_<class>_<method>` export, which `nm` lists directly.
- **Reading AArch64:** AAPCS64 args (`x0` = `JNIEnv*`, `x1` = `this`, `x2` = first Java arg), the `stp x29, x30`
  frame record, the stack canary loaded from `TPIDR_EL0+0x28`, `mov`/`movk` immediates building constants, and
  JNIEnv vtable calls (`ldr x8, [x8, #off]; blr x8`, off/8 = function index).
- **Anti-debug that kills its own app.** The fork-and-ptrace-self trick is broken on modern Android. The fix
  wasn't to "bypass" a debugger check. It was to understand the control flow well enough to steer `fork()` down the
  branch that's harmless.
- **Hook libc, filter by caller.** `this.returnAddress` + module ranges let you hook globally used functions
  surgically, even before the target library is loaded.
- **Know the length check.** Reading `cmp w0, #0x17` first told me why a short wrong guess never hit the hook.

## Try it yourself

1. Reinstall, then write your own `hook.js` from scratch. Try hooking `bar` with `Interceptor.attach` and reading
   the input through the `JNIEnv` instead of hooking `strncmp`.
2. Load `lib/lib/arm64-v8a/libfoo.so` in **IDA or Ghidra** and compare the decompiler's view of `bar` with the
   annotated listing above.
3. Confirm *why* the child's `PTRACE_ATTACH` fails (SELinux vs. Yama; see Step 3b).
4. Try the alternative anti-debug fix: `Interceptor.replace` the routine at libfoo+`0x918` (arm64) / its x86_64
   equivalent with a no-op, and make sure `bar()` still works (it should, because `init()` still sets the flag).

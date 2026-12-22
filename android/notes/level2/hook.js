// UnCrackable Level 2: Frida hooks (Java + native)
// Run: frida -U -f owasp.mstg.uncrackable2 -l hook.js
//
// 1. Java: neutralise the three root checks in sg.vantagepoint.a.b.
// 2. Native: hook libc's strncmp, but only report calls made FROM libfoo.so.
//    CodeCheck.bar() (JNI, in libfoo.so) compares your input against the
//    secret with strncmp(input, secret, 23), so the secret is argument 1.
// 3. Optional: set FORCE_SUCCESS = true to make bar() return true for any input
//    by rewriting its return value, which bypasses the check without knowing the secret.

const FORCE_SUCCESS = false;

Java.perform(() => {
  const RootCheck = Java.use('sg.vantagepoint.a.b');
  ['a', 'b', 'c'].forEach(name => {
    RootCheck[name].implementation = function () {
      const real = this[name]();
      console.log(`[root] b.${name}() real=${real}  -> returning false`);
      return false;
    };
  });
  console.log('[*] Java hooks installed');
});

// libfoo.so is loaded by MainActivity's static initializer (System.loadLibrary),
// so it may not exist yet when this script runs. libc always does, so hook libc
// functions and check whether the caller is inside libfoo.
const libc = Process.getModuleByName('libc.so');

function calledFromFoo(ctx) {
  const foo = Process.findModuleByName('libfoo.so');
  if (foo === null) return null;
  const ra = ctx.returnAddress;
  return (ra.compare(foo.base) >= 0 && ra.compare(foo.base.add(foo.size)) < 0) ? foo : null;
}

// --- anti-debug: init() -> fork(); child ptrace-attaches to the parent ----
// On Android 14 the child's PTRACE_ATTACH fails, the child falls back into the
// app's Java code and crashes, and the parent's watcher thread sees the child die
// and calls _exit(0). Returning 0 from fork() makes the app take the child branch
// in its own process: the attach fails harmlessly, the function returns, and
// init() still sets the flag bar() needs.
const forkPtr = libc.getExportByName('fork');
const realFork = new NativeFunction(forkPtr, 'int', []);
Interceptor.replace(forkPtr, new NativeCallback(function () {
  const foo = calledFromFoo(this);
  if (foo !== null) {
    console.log(`[fork] called from libfoo+0x${this.returnAddress.sub(foo.base).toString(16)} -> returning 0 (no child)`);
    return 0;
  }
  return realFork();
}, 'int', []));
console.log('[*] fork hook installed');

const strncmp = libc.getExportByName('strncmp');

Interceptor.attach(strncmp, {
  onEnter(args) {
    const foo = calledFromFoo(this);
    if (foo === null) return;
    const ra = this.returnAddress;
    const n = args[2].toInt32();
    console.log(`[strncmp] called from libfoo+0x${ra.sub(foo.base).toString(16)}, n=${n}`);
    console.log(`[strncmp]   your input = "${args[0].readCString(n)}"`);
    console.log(`[strncmp]   secret     = "${args[1].readCString(n)}"`);
  }
});
console.log('[*] native strncmp hook installed');

if (FORCE_SUCCESS) {
  // Hook the JNI function itself once libfoo is loaded.
  const waitForFoo = setInterval(() => {
    const foo = Process.findModuleByName('libfoo.so');
    if (foo === null) return;
    clearInterval(waitForFoo);
    const bar = foo.getExportByName('Java_sg_vantagepoint_uncrackable2_CodeCheck_bar');
    Interceptor.attach(bar, {
      onLeave(retval) {
        console.log(`[bar] real return = ${retval.toInt32()}  -> forcing 1`);
        retval.replace(ptr(1));
      }
    });
    console.log(`[*] bar() hooked at ${bar} (libfoo base ${foo.base})`);
  }, 50);
}

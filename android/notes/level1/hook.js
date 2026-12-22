// UnCrackable Level 1: Frida hooks
// Run: frida -U -f owasp.mstg.uncrackable1 -l hook.js
//
// 1. Neutralise the three root checks in sg.vantagepoint.a.c (log the real
//    result first, so you can see which ones would have fired).
// 2. Hook the AES decrypt in sg.vantagepoint.a.a.a(key, ciphertext). The app
//    decrypts the real secret and compares it to your input, so the plaintext
//    passes through this function on every press of VERIFY.

function hex(bytes) {
  return Array.from(bytes, b => ('0' + (b & 0xff).toString(16)).slice(-2)).join('');
}
function str(bytes) {
  return String.fromCharCode.apply(null, Array.from(bytes, b => b & 0xff));
}

Java.perform(() => {
  // --- 1. root detection -------------------------------------------------
  const RootCheck = Java.use('sg.vantagepoint.a.c');
  ['a', 'b', 'c'].forEach(name => {
    RootCheck[name].implementation = function () {
      const real = this[name]();
      console.log(`[root] c.${name}() real=${real}  -> returning false`);
      return false;
    };
  });

  // --- 2. the secret -----------------------------------------------------
  const Crypto = Java.use('sg.vantagepoint.a.a');
  Crypto.a.implementation = function (key, ciphertext) {
    const plain = this.a(key, ciphertext);
    console.log(`[aes]  key        = ${hex(key)}`);
    console.log(`[aes]  ciphertext = ${hex(ciphertext)}`);
    console.log(`[aes]  plaintext  = "${str(plain)}"`);
    return plain;
  };

  console.log('[*] hooks installed');
});

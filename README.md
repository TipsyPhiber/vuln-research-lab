# Vulnerability Research Lab

A hands-on lab for learning vulnerability research on Linux and Android: memory-corruption
exploits, coverage-guided fuzzing and mobile reverse engineering. Every target is either built
to be broken or an old library release with publicly documented bugs. Everything runs inside a
container or an emulator, so nothing touches your host or anyone else's system.

The exercises build on each other. You read the target, form a theory, prove it in a
debugger or with a hook, and then write down what you found. The walkthroughs show that whole
loop, including the parts that didn't work the first time.

## Tracks

| Track | Folder | What you do | Status |
| --- | --- | --- | --- |
| Exploit development | [`exploit-dev/`](exploit-dev/levels/README.md) | Six small C programs, each adding one mitigation: overwrite a variable, ret2win, shellcode, ROP in a static binary, ret2libc with ASLR, then canary + PIE + full RELRO | 6 levels, reference solutions |
| Fuzzing | [`fuzzing/`](fuzzing/README.md) | Build libming 0.4.8 with AFL++ and AddressSanitizer, fuzz `swftophp`, triage the crashes and match them to CVEs | Campaign scripts and full guide |
| Android reverse engineering | [`android/`](android/README.md) | The OWASP MASTG UnCrackable crackmes with jadx and Frida: Java hooks, JNI, native anti-debugging, reading arm64 | Levels 1–2 written up, Level 3 in progress |
| Heap exploitation | [`heap/`](heap/README.md) | glibc heap bugs | Toolchain ready, levels planned |
| ARM64 | [`arm64/`](arm64/README.md) | AArch64 exploitation under `qemu-user` | Toolchain ready, levels planned |

If you're new to this, start with `exploit-dev`. Each level adds exactly one new idea.

## Requirements

- A Linux x86-64 host
- Docker, for `exploit-dev`, `fuzzing`, `heap` and `arm64`
- For `android` only: Python 3 and the Android SDK (platform-tools, emulator and an Android 14
  x86_64 `google_apis` system image). See [`android/README.md`](android/README.md).

## Quick start

```bash
git clone https://github.com/TipsyPhiber/vuln-research-lab.git
cd vuln-research-lab

# Exploit development: builds the image on first run, then opens a shell at /lab
exploit-dev/shell.sh
cd levels && make && ./level0
```

```bash
# Fuzzing: fetch the target on the host (the container has no network), then open the lab
fuzzing/targets/fetch.sh
fuzzing/shell.sh
```

```bash
# Android: download Frida, jadx and the crackmes, then boot the emulator with frida-server
android/setup.sh
android/start.sh
```

## How the containers are set up

- Each track's folder is mounted into its container (`/lab`, or `/fuzz` for fuzzing). Anything
  you write there stays on your host.
- Containers run as your own user, not root, and with no network (`--network none`).
- The exploit, heap and arm64 shells add `SYS_PTRACE` and an unconfined seccomp profile. That
  lets `gdb` attach and lets `setarch -R` turn ASLR off for a single process. Nothing changes
  on the host.
- Images are built on first use from the Dockerfiles in this repo: `vrlab-exploit`,
  `vrlab-fuzz` and `vrlab-adv` (shared by heap and arm64).

## Spoilers

This repo includes full solutions:

- `exploit-dev/levels/solutions/`: a working, commented exploit for every level
- `android/notes/levelN/WALKTHROUGH.md`: step-by-step write-ups that reveal each secret

Try each level on your own first. Once you've solved one, the write-up is still worth reading,
because it explains *why* each step works.

## Use responsibly

These techniques are for learning and for testing you're authorized to do. Only use them on
software you own or have written permission to test. Everything in this lab is a deliberately
vulnerable training program or an old release whose bugs are already public.

## Credits

This lab stands on the work of others. Their software is downloaded by the setup scripts and
is not redistributed here.

- [OWASP MASTG](https://github.com/OWASP/mastg): the UnCrackable Android crackmes
- [libming](https://github.com/libming/libming): the fuzzing target
- [AFL++](https://github.com/AFLplusplus/AFLplusplus): the fuzzer and its Docker image
- [GEF](https://github.com/hugsy/gef), [pwntools](https://github.com/Gallopsled/pwntools),
  [ROPgadget](https://github.com/JonathanSalwan/ROPgadget), [ropper](https://github.com/sashs/Ropper)
- [Frida](https://frida.re) and [jadx](https://github.com/skylot/jadx)

## Contributing

Corrections, new levels and second fuzzing targets are welcome. Open an issue or a pull
request. If you add a level, keep the house style: one new idea per level, a short source file
whose top comment states only the goal, and a reference solution with comments explaining why
each step works.

## License

The lab's own code, scripts and write-ups are released under the [MIT License](LICENSE).
Third-party targets and tools keep their own licenses.

# ARM64 exploitation (planned)

The toolchain is ready, and the levels are being written. You build and debug AArch64 binaries
on an ordinary x86-64 host, with `qemu-user` running them.

```bash
arm64/shell.sh     # builds the shared vrlab-adv image on first run; this folder is /lab
```

Inside the shell:

```bash
aarch64-linux-gnu-gcc -g -o hello hello.c
qemu-aarch64 ./hello                         # QEMU_LD_PREFIX is preset, so dynamic binaries run

# debug: start under a gdb stub, then attach with gdb-multiarch
qemu-aarch64 -g 1234 ./hello &
gdb-multiarch -ex 'target remote :1234' ./hello
```

For a worked example of reading real arm64 code, see the Android Level 2 write-up
([`android/notes/level2/WALKTHROUGH.md`](../android/notes/level2/WALKTHROUGH.md)). It covers
AAPCS64 arguments, frame records, the stack canary at `TPIDR_EL0+0x28` and `mov`/`movk`
constants.

Levels will go in `levels/src/`, notes in `notes/`.

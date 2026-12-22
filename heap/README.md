# Heap exploitation (planned)

The toolchain is ready, and the levels are being written.

```bash
heap/shell.sh      # builds the shared vrlab-adv image on first run; this folder is /lab
```

The image is Ubuntu 24.04 (glibc 2.39) with gdb + GEF, pwntools, ROPgadget, ropper, `patchelf`,
`strace` and `ltrace`. As in `exploit-dev`, `setarch -R ./prog` turns ASLR off for one process
while you study a bug.

Levels will go in `levels/src/`, notes in `notes/`.

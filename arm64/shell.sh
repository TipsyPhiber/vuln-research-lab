#!/bin/bash
# Opens a shell in this lab. This folder is mounted at /lab. No network.
# SYS_PTRACE + unconfined seccomp let gdb attach and turn ASLR off per process (setarch -R).
cd "$(dirname "$0")"
docker image inspect vrlab-adv >/dev/null 2>&1 || docker build --network=host -t vrlab-adv ../adv-docker/
TTY=""; [ -t 0 ] && TTY="-t"
exec docker run --rm -i $TTY -u "$(id -u):$(id -g)" --network none --hostname arm64-lab -e TERM=xterm-256color \
  --cap-add=SYS_PTRACE --security-opt seccomp=unconfined \
  -v "$PWD":/lab -w /lab vrlab-adv "${@:-bash}"

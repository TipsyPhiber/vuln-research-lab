#!/bin/bash
# Opens a shell in the fuzzing lab. This folder is mounted at /fuzz.
cd "$(dirname "$0")"
docker image inspect vrlab-fuzz >/dev/null 2>&1 || docker build --network=host -t vrlab-fuzz docker/
TTY=""; [ -t 0 ] && TTY="-t"
UID_GID="$(id -u):$(id -g)"
exec docker run --rm -i $TTY -u "$UID_GID" --network none --hostname fuzz-lab \
  -e TERM=xterm-256color -v "$PWD":/fuzz -w /fuzz vrlab-fuzz "${@:-bash}"

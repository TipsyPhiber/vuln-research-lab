# Shared image for the arm64 and heap labs.
# x86-64 tools (gdb+GEF, pwntools) plus an AArch64 cross toolchain run under qemu-user.
FROM ubuntu:24.04
ENV DEBIAN_FRONTEND=noninteractive LC_ALL=C.UTF-8 LANG=C.UTF-8
RUN apt-get update && apt-get install -y --no-install-recommends \
      build-essential gdb gdb-multiarch gdbserver python3 python3-pip python3-dev git wget curl ca-certificates \
      file binutils binutils-aarch64-linux-gnu gcc-aarch64-linux-gnu libc6-dev-arm64-cross \
      qemu-user patchelf strace ltrace vim less tmux netcat-openbsd \
    && rm -rf /var/lib/apt/lists/*
RUN pip3 install --no-cache-dir --break-system-packages pwntools ROPgadget ropper
RUN wget -q -O /opt/gef.py https://raw.githubusercontent.com/hugsy/gef/2025.01/gef.py \
    && mkdir -p /etc/gdb && echo 'source /opt/gef.py' > /etc/gdb/gdbinit
# qemu-aarch64 needs to find the AArch64 dynamic loader and libc
ENV QEMU_LD_PREFIX=/usr/aarch64-linux-gnu
WORKDIR /lab
CMD ["bash"]

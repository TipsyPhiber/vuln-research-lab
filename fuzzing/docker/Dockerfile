FROM aflplusplus/aflplusplus:stable
# AFL++ image already has afl-clang-lto/fast, ASan support and the afl-* tools.
RUN apt-get update && apt-get install -y --no-install-recommends \
      gdb vim less file binutils tmux ca-certificates \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /fuzz
CMD ["bash"]

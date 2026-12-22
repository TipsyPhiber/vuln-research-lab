# Fuzzing lab

Fuzz a real, old C program (libming 0.4.8, the Flash/SWF toolkit) that has many documented
SWF-parser CVEs. You build it with AFL++ instrumentation and AddressSanitizer, fuzz the
`swftophp` tool, then triage and root-cause the crashes.

Everything runs in a container. This folder is mounted at `/fuzz`. The container has no
network, so fetch the target on the host first:

```
fuzzing/targets/fetch.sh   # downloads libming 0.4.8 into targets/libming
fuzzing/shell.sh           # builds the image on first run, drops you in /fuzz
```

## Layout

```
targets/fetch.sh      downloads the target source
targets/libming/      the target source (libming 0.4.8), built inside the container
campaigns/
  make_seeds.py       generates small valid SWF seed files
  run.sh              run a campaign in the foreground (AFL status screen)
  run-bg.sh           run a campaign detached, logging to out/fuzz.log
  triage.sh           replay every crash under ASan, print the bug class
  swftophp/seeds/     the starting corpus (from make_seeds.py)
notes/                your triage notes and root-cause writeups
```

## 1. Build the target (once)

Inside the lab shell:

```
cd targets/libming
export CC=afl-clang-fast AFL_USE_ASAN=1
./autogen.sh && ./configure --disable-shared --disable-freetype --without-expat
make
```

The build stops near the end on an unrelated utility (`makeswf`) that needs libraries we
didn't install. That's fine. The tool you fuzz, `util/swftophp`, builds before that and is
what matters. Confirm it:

```
ls -la util/swftophp
```

It is instrumented two ways: AFL++ edge coverage (so the fuzzer sees which branches a given
input reaches) and AddressSanitizer (so a memory bug becomes an immediate, detailed crash
instead of silent corruption).

## 2. Fuzz

```
cd /fuzz/campaigns
./run.sh swftophp          # foreground, watch the AFL status screen
# or, to let it run for days while you do other things:
./run-bg.sh swftophp
tail -f swftophp/out/fuzz.log
```

Re-running either script resumes where it left off. Let it run. Crashes land in
`swftophp/out/default/crashes/`.

Read the AFL status screen while it runs: `corpus count` (inputs it's keeping), `saved
crashes`, `exec speed`, and `cycles done`. A campaign that's finding new coverage keeps
growing the corpus; once it stops, the target is mostly explored by this harness.

## 3. Triage

Raw crash files are not bugs yet. Many different inputs trigger the *same* underlying bug, and
some crashes are uninteresting (see below). Triage turns a pile of crash files into a short
list of distinct, understood bugs.

```
cd /fuzz/campaigns
./triage.sh swftophp
```

For each crash this replays it under ASan and prints the one-line cause. Group the output by
the ASan `SUMMARY` line: that's your real bug count, not the raw file count.

Then, for each distinct bug:

1. **Minimize the input.** `afl-tmin -i <crash> -o min.swf -- /fuzz/targets/libming/util/swftophp @@`
   shrinks it to the smallest file that still crashes, which makes root-causing far easier.
2. **Get the full ASan report.** Run the target on the minimized file and read the whole
   stack trace: the faulting function, the read/write size, and the allocation it came from.
3. **Read the source** at that function. Work out why the bounds check is missing or wrong.
4. **Write it up** in `notes/<bug>.md`: the crashing input, the ASan summary, the faulting
   line, the root cause in one paragraph, and a guess at severity.

## A note on the first crashes you'll see

The quickest crash on this target is usually a `SEGV` from **stack exhaustion** (the parser
recurses on malformed nested structures until the stack runs out). It's a real robustness bug
but a low-value one, and it's not the interesting class. The CVEs worth writing up are the
**heap buffer overflows** and **use-after-frees** in the tag parsers, which ASan reports as
`heap-buffer-overflow` / `heap-use-after-free` with a specific allocation site. Those take
more runtime and often show up after the corpus has grown. Don't stop at the first SEGV.

## 4. Map a bug to a CVE (or report a new one)

libming 0.4.8 has dozens of assigned CVEs. Once you understand a bug, search the function name
and bug class against the libming CVE list and GitHub issues to see if it's known. Matching
your crash to an existing CVE and explaining the fix is a complete n-day analysis and a solid
blog post. If you find something with no matching CVE, that's a candidate to report upstream.

## Second target

When you've worked through libming, pick a second target with a different bug profile so you're
not only finding SWF parser bugs. Good next choices are a small image or font parser. The
harness pattern is identical: build with `afl-clang-fast` + `AFL_USE_ASAN=1`, seed with valid
inputs, `run.sh`, `triage.sh`.

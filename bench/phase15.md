# Phase 1.5 — Windows first-pass investigation

On 10,000 new notes, metadata discovery took **0.974 s** compared with **82.036 s** in the original run. The first command that requested read access to note data still paid a large cost. In this run it was stats at **84.500 s**. The change helps clients that only need a file list.

## Experiment

The original scan opened every file with read access, checked its type and link count, then emitted the path. The new scan calls `DirFd.fstatat` with `AT_SYMLINK_NOFOLLOW` on a validated leaf name. On Windows, Blood 0.0.30 requests attribute access through a handle relative to the parent. The original read open requests generic read access. Both paths check the file type and hard link count. The content commands still verify the descriptor they read. [Windows metadata implementation](https://github.com/anomalyco/blood/blob/v0.0.30/std/sys/pal/win/fs/meta.blood) · [Windows open implementation](https://github.com/anomalyco/blood/blob/v0.0.30/std/sys/pal/win/fs/open.blood)

A temporary Blood build based on the Phase 1 sources accumulated elapsed nanoseconds around `list_dir`, `open_at_bytes`, `fstat` and stdout writes. It redirected paths to the null device. The timing includes the runtime and OS call inside each operation. On a separate fresh tree generated with the exact benchmark Markdown, the original instrumented scan took **83.294 s**, of which **82.504 s (99.05%)** was spent opening files for read access. Metadata checks took 229.388 ms, directory listing 17.197 ms and output 184.107 ms. A repeat took 542.684 ms, including 313.784 ms in read opens. This reproduced the original delay and isolated the operation responsible.

A second build substituted metadata lookup for the read open. For a separate control, each variant received a fresh tree with 100 directories of 100 files, each containing 281 repeated ASCII bytes.

| Probe | First scan (ms) | Repeat (ms) | First read opens (ms) | First metadata (ms) |
| --- | ---: | ---: | ---: | ---: |
| Read access | 8,910.949 | 1,085.854 | 8,304.848 | 197.541 |
| Attributes | 916.292 | 916.710 | — | 806.689 |

On the repeated-byte read-access probe, listing took 14.790 ms and output took 121.385 ms. A separate 500-file test under the system temp directory measured 436.851 ms in the read opens out of 467.471 ms total. The repeated-byte workload showed a smaller cold penalty than the varied note bodies. The measurements locate the wait at read-access opens. The individual kernel or filesystem filter responsible remains unidentified. System filter enumeration returned access denied. No system settings were changed.

## Full release benchmark

Same host and [protocol as Phase 1](results.md), including the 281-byte Markdown generator, five repeats, separate memory sample and 1% match rate. The new tree was scanned before stats and search. A new process ran each command. The first pass is specific to the command order. Caches were left intact. The table uses milliseconds and sampled MiB. [All 69 records](phase15.csv)

| Notes | Command | First | Repeat median | Repeat range | Wall median | MiB |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | scan | 10.030 | 11.221 | 10.293–11.582 | 78.002 | 11.11 |
| 100 | stats | 888.662 | 14.558 | 12.815–16.043 | 78.793 | 11.10 |
| 100 | search | 14.042 | 15.000 | 13.360–18.421 | 82.233 | 11.29 |
| 1,000 | scan | 93.848 | 93.343 | 89.642–98.090 | 158.638 | 11.12 |
| 1,000 | stats | 6,813.142 | 123.986 | 115.528–129.231 | 190.398 | 12.30 |
| 1,000 | search | 132.028 | 126.613 | 124.042–128.517 | 194.353 | 11.13 |
| 10,000 | scan | 973.745 | 946.034 | 914.162–965.808 | 1,016.580 | 11.18 |
| 10,000 | stats | 84,500.472 | 692.924 | 664.115–835.841 | 743.947 | 11.12 |
| 10,000 | search | 684.577 | 641.343 | 629.153–754.172 | 693.561 | 11.15 |

First process startup proxy was 88.902 ms and the repeat median was 69.805 ms using `--version`. The release binary was 296,960 bytes with SHA-256 `ADA68224BDBC7230FECF80BD20AD19F342D0738B0F914B060F285D50CE3DAC00`. Repeat scan, stats and search were slower than the Phase 1 run. The startup proxy also rose. These are separate runs under varying machine load. The first-pass improvement applies to discovery only.

## Filesystem checks

The native release suite passed six tests and the CLI harness passed 26 checks. The Windows race harness ran 60 processes during 334 swaps between regular entries and an external file symlink and directory junction. It observed 25 partial results and zero outside hits or unexpected counts. The worker retries sharing violations. These tests sample interleavings and do not establish safety against every concurrent change. See [architecture](../docs/architecture.md) for storage assumptions and limits.

Reproduce with `./bench/measure.ps1` and `./tests/races.ps1 -Rounds 20` after building. Use fresh synthetic data and an ordinary local filesystem.

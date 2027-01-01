# Windows first-read investigation

On 10,000 fresh synthetic notes, reading four adjacent files concurrently reduced first-pass search from 82.365 s to 18.586 s and stats from 81.683 s to 18.669 s. This overlaps the waits for file access. The first read still costs much more than a repeat.

## What the trace established

The [earlier instrumented run](phase15.md) attributed 82.504 of 83.294 s to read-access opens. The Windows implementation in Blood 0.0.30 calls the native handle-relative open with generic read access. Metadata discovery requests only attributes. [Blood Windows open implementation](https://github.com/anomalyco/blood/blob/v0.0.30/std/sys/pal/win/fs/open.blood)

On the sequential baseline, Windows performance counters sampled at one-second intervals captured 57 samples during the first search and 36 during first stats. Search used 2.55 CPU seconds across 58 elapsed seconds between the first and last samples. Stats used 1.47 CPU seconds across 36 seconds. The Defender process (MsMpEng) averaged 107% and 135% of one logical processor respectively. Median C: disk reads per second were 3.93 and 21.48. The engine was mostly waiting while Defender was active. These counters include unrelated system activity and cannot attribute a particular file open to a filter.

Microsoft Defender real-time protection was active. The targeted recording attempt using `New-MpPerformanceRecording -Seconds 3` returned access denied (0x80070005) in this non-elevated session. The exact Windows component remains unidentified. Confirming Defender's contribution requires a per-file trace in an administrator session. [Microsoft performance analyzer instructions](https://learn.microsoft.com/en-us/defender-endpoint/tune-performance-defender-antivirus)

## Rerun

Windows 11 build 26300, Ryzen 7 7445HS, 16 GiB, NVMe, Blood 0.0.30, Clang and LLD 20.1.8. Run `./bench/measure.ps1 -Separate` after the release build. Each command gets its own new synthetic tree of 281-byte notes, grouped in hundreds, with one matching note per group. Tree creation precedes timing. The harness checks counts, words, characters and bytes. Each command uses a fresh process for its first run, five repeats and a separate sampled memory run. The OS cache was left intact. Timings are internal milliseconds, with the median of five repeats. Different runs can experience different background activity. Small fresh trees varied substantially.

| Notes | Command | Sequential first | Four reads first | Sequential repeat | Four reads repeat |
| ---: | --- | ---: | ---: | ---: | ---: |
| 100 | scan | 11.622 | 7.589 | 10.338 | 7.782 |
| 100 | search | 944.523 | 128.066 | 13.621 | 6.444 |
| 100 | stats | 90.087 | 28.918 | 13.023 | 6.492 |
| 1,000 | scan | 89.335 | 66.495 | 96.258 | 80.148 |
| 1,000 | search | 6,108.194 | 1,283.218 | 141.497 | 53.092 |
| 1,000 | stats | 3,036.473 | 1,107.424 | 143.505 | 51.430 |
| 10,000 | scan | 897.369 | 654.186 | 544.259 | 670.046 |
| 10,000 | search | 82,365.103 | 18,586.377 | 1,433.937 | 578.166 |
| 10,000 | stats | 81,682.638 | 18,668.880 | 1,165.019 | 509.008 |

[Sequential measurements](first-read-baseline.csv) · [Batched measurements](first-read-batched.csv)

The baseline is commit 3674007. Both runs used the same separate-tree protocol. The first `--version` process took 91.167 ms and 60.524 ms respectively. The binary grew from 296,960 to 522,240 bytes with the scheduler. The largest sampled working set across the small-note benchmark was 12.30 MiB sequential and 12.78 MiB batched. A separate stats test on four 8 MiB notes reached 27.11 MiB and 67.39 MiB respectively. These are sampled process peaks and can miss late allocations. Four files at the 32 MiB limit can hold 128 MiB of input before conversions and other overhead.

## Implementation and verification

The walker groups four adjacent Markdown entries within a directory. Blood's task pool loads the notes through independent no-follow handles and the caller counts or prints in the original order. A failed read stays local to that entry. Scan continues to check metadata serially. There is no retained index.

The native release checks passed six tests and lint reported zero findings. The CLI passed 27 checks including ordered results across a four-note group with a locked file and invalid UTF-8. The Windows replacement test passed 60 processes across 252 swaps, with 21 partial results and no outside content observed. These are sampled interleavings. The benchmark and safety tests used synthetic files only.

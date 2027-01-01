# Phase 1 measurements

**First-pass latency is the main open issue.** A scan of 10,000 fresh files took 82.036 s internally. The next five had a median of 0.668 s. The gap reproduced qualitatively across two independently generated corpora. No cause was isolated. Disk cache, filesystem filtering, file creation and background activity are possible contributors. These numbers describe one machine and workload.

## Results

All time columns below are milliseconds. First is the first internal measurement for that command. Repeat is the median of five subsequent internal measurements. Wall is the corresponding median of five process times. Memory is a separate sampled process peak in MiB.

| Notes | Command | First | Repeat | Repeat range | Wall | MiB |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | scan | 917.617 | 7.365 | 5.987–9.415 | 58.994 | 11.10 |
| 100 | stats | 9.681 | 8.365 | 7.717–10.721 | 61.866 | 11.10 |
| 100 | search | 9.230 | 9.209 | 8.249–10.015 | 60.831 | 12.29 |
| 1,000 | scan | 6,444.920 | 73.695 | 68.133–77.194 | 130.144 | 11.12 |
| 1,000 | stats | 84.887 | 81.441 | 77.043–91.481 | 134.065 | 11.11 |
| 1,000 | search | 80.255 | 79.343 | 76.699–102.008 | 132.552 | 11.18 |
| 10,000 | scan | 82,035.907 | 668.175 | 646.427–774.319 | 718.633 | 11.12 |
| 10,000 | stats | 822.685 | 569.707 | 536.914–783.771 | 617.350 | 11.12 |
| 10,000 | search | 568.390 | 565.931 | 524.504–601.439 | 615.796 | 11.14 |

The first `--version` process in the harness took **63.008 ms** from launch through exit and output collection. Five further processes had a median of **50.281 ms** (48.966–52.422 ms). This is a fresh-process startup proxy including harness overhead. The executable had run before and OS caches were not flushed. True cache-cold startup remains unmeasured.

The release executable occupied **295,936 bytes**. SHA-256 was `BF1E4C1CD96CE741F12EDB3E1ECCC5BF6ED62AFA90EF13AB484AC5F75A695873`.

## Protocol

- Measured 2027-01-01. Windows 11 Home Single Language x64 build 26300, AMD Ryzen 7 7445HS (6 cores, 12 threads), 16 GB installed class, 15.27 GiB visible, NVMe SSD. PowerShell 7.7.0, Blood 0.0.30, Clang and LLD 20.1.8. Default `blood build` release, native Windows.
- Run `./bench/measure.ps1` from the repository after building. [Generator and runner](measure.ps1) create 100 notes per directory, 281 bytes per note, with five-digit IDs, frontmatter, a wikilink and repeated plain words. One note per directory contains `needle`. Search for `NEEDLE` returned 1, 10 and 100 matching lines. The script checks successful exit and counts. The large-file and Unicode cases are correctness tests outside this corpus.
- For each size the harness creates files, then runs scan, stats and search in that order. Only scan gets the first pass over a new tree. Later commands benefit from previous activity. Each sample launches a new process. Internal timers cover root traversal through result writes before the final summary. Wall time includes process overhead and draining redirected output. Scan emits one row per note and search one row per 100 notes. Their wall times are not equivalent workloads.
- A separate run per cell polls `PeakWorkingSet64` with a 1 ms sleep, taking the highest observed value. Sampling may miss a late allocation. These are lower bounds on peak resident working set, including runtime pages, not heap sizes. See [Windows memory counters](https://learn.microsoft.com/en-us/windows/win32/api/psapi/ns-psapi-process_memory_counters). The maximum observed was 12.29 MiB for the 100-note search.
- [Raw measurements](measurements.csv) contain 69 rows including startup. `Run=0` without `MemoryRun` is the first pass. Use runs 1–5 for medians. Zero memory in timing rows means unsampled. The initial trial with a 60-second guard timed out on the 10,000-note scan. A separate stats probe on that dataset took 35.518 s and another scan took 657.411 ms. The full recorded run used a new tree and a 240-second guard. No failed run was counted as a completed measurement.

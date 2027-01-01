# Phase 2 — Incremental indexing benchmark

On 10,000 synthetic notes, indexed search took **43.753 ms** versus **741.745 ms** for direct search. Indexed stats took **34.847 ms** versus **821.775 ms**. These are internal medians for queries against the last successful snapshot. An unchanged refresh still checks every entry and took 735.542 ms. A refresh plus one search cost more than a direct search in this run.

## Results

Milliseconds. Build is a single first run. All other columns are medians of five runs. Edit changes one note without changing its length. The script verifies that a refresh reads zero bodies and an edit reads exactly one.

| Notes | Build | Refresh | Edit | Direct stats | Indexed stats | Direct search | Indexed search |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 100 | 293.084 | 13.132 | 24.668 | 9.458 | 5.463 | 10.085 | 5.611 |
| 1,000 | 2,380.074 | 86.009 | 101.712 | 83.443 | 6.460 | 84.230 | 7.487 |
| 10,000 | 27,711.543 | 735.542 | 786.499 | 821.775 | 34.847 | 741.745 | 43.753 |

On 10,000 notes, median elapsed process time including startup and output collection was 817.740 ms for direct search and 121.538 ms for indexed search. Corresponding stats times were 899.849 and 106.907 ms. At 100 notes the search wall times were 87.977 and 87.189 ms. Process startup dominates that workload.

The 10,000-note vault held 2,810,000 bytes of Markdown. Its first index occupied 5,028,986 bytes. Two retained generations occupied 10,057,972 bytes at the end. Maximum sampled working sets were 13.04 MiB for direct search, 27.90 MiB for indexed search and 32.83 MiB for an edit refresh. The index decodes complete snapshots in memory. Peak sampling can miss short-lived allocations.

## Method

Run `./bench/index.ps1` after a native release build. The [93 raw observations](index.csv) use a new synthetic vault for each size and a separate sibling store. The generator writes 281-byte notes, 100 per folder, with one matching line per folder. The initial build runs first. Each round runs unchanged refresh, direct and indexed stats, direct and indexed search for NEEDLE, then a one-note edit and refresh. The harness compares all result text and stats except timers. The next round checks the refreshed snapshot. Direct and indexed queries share a previously read corpus. The OS cache was left intact. All runs used fresh processes. Wall time includes process launch, polling memory and draining output. Internal time covers engine work through result emission before the summary.

Windows 11 x64 build 26300, Ryzen 7 7445HS, 16 GiB RAM, NVMe, PowerShell 7.7.0, Blood 0.0.30 and Clang/LLD 20.1.8. Release SHA-256 `EB44E296ACE8D24CA7737D86DA5E384871AFE73517B91E4B576DEB8C57301881`. A preliminary serial build took 90.802 s on another fresh 10,000-note tree. The final build reused the four-note reader for initial ingestion. The two first-run measurements can vary with host activity.

# Persistent snapshots

## Operation

The CLI uses a dedicated local directory for each vault and ordered ignore list. `index ABS_ROOT ABS_STORE` creates or refreshes the snapshot. The store must exist and be empty on first use. Both paths must be absolute, on ordinary local storage, and disjoint in both directions. The engine checks each ancestor by directory identity and opens each component without following links. It rejects unknown entries in the store, multi-link files, parent components, and Windows UNC and device paths. The source tree is read-only.

`stats ABS_ROOT --index ABS_STORE` and `search ABS_ROOT QUERY --index ABS_STORE` read the saved generation. They check root identity and ignore rules without traversing the source notes. Results stay at that generation until a successful refresh. A file that has since been deleted or locked can still appear. Direct commands remain available for current filesystem results.

## Refresh

A writer holds a nonblocking exclusive lock on `vault-engine.lock`. The index walker enumerates entries in the same sorted depth-first order as direct search. It compares each relative path, full volume and file identity, size, modification time and change time to the previous record. A match reuses the saved body and counts. New, changed and renamed paths require a read. Removed paths disappear from the next generation. An initial build reads four adjacent notes concurrently, while later refreshes check metadata before opening individual changed files. Each read verifies type and link count on the opened handle and compares metadata before and after reading.

The `read` and `reused` counters describe source bodies. An unchanged refresh reports `written=false` and skips snapshot publication. Incremental work happens at the source level. A changed generation serializes the complete snapshot, including reused records. A failed enumeration, malformed UTF-8, inaccessible changed note, or size limit aborts the refresh. The previous generation stays available.

## Storage and recovery

Blood 0.0.30 returns ENOSYS for descriptor-relative rename on Windows. The store therefore alternates `vault-engine.a` and `vault-engine.b`. Each file contains an ASCII VE1 header with a CRC32 of the UTF-8 JSON payload. Version 1 stores generation, root identity, ignore rules, directory count and ordered records with path, identity, timestamps, byte count, text and word and character counts. The writer validates the inactive file, truncates it, writes through its descriptor and flushes. Readers select the highest valid generation. An unreadable slot produces a warning and can cause a fallback to an older snapshot. If both slots are invalid, use a fresh empty store to rebuild. A failed initial build can also require a new store. The lock file remains on disk and the OS releases the lock on close or process exit.

The checksum detects accidental damage. The store must be trusted and private. It holds plaintext copies of note bodies and can retain deleted content for a generation. Store it outside synced folders and repositories, with appropriate access controls. The checksum provides no authentication. The safety checks assume ordinary local volumes and trusted store ownership. Concurrent adversarial filesystem changes, cloud placeholders and power loss remain unverified.

## Limits

A single note is capped at 32 MiB. The total source bytes and each serialized generation are capped at 256 MiB. JSON overhead can reach the limit earlier. The process can hold both generations, a lookup table and a new snapshot in memory. Queries decode the snapshots and search cached text linearly. Refresh still enumerates all entries. Metadata changes are a heuristic for invalidation, so a filesystem that preserves all tracked attributes across a content change can produce stale data. A refresh does not provide a point-in-time view of a changing tree.

See [measurements](../bench/index.md) and [synthetic tests](../tests/index.ps1).

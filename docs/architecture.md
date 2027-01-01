# Direct scan architecture

## Request lifecycle

`main.blood` parses a bounded command shape, starts a monotonic timer and formats counters. `walk.blood` owns traversal, opens, size checks and recovery. `text.blood` counts or searches one note at a time. There is no retained corpus, cache, server or database. This keeps invalidation and persistence out of the initial correctness baseline.

1. Anchor the selected path at the working directory or local drive root. Open each component separately using the parent directory descriptor. Reject `..`, embedded separators in leaf names, NUL, colon-bearing leaves and network or device syntax on Windows. Skip empty and dot components. The root has a 96-part budget, including dots and empty parts.
2. List children, sort names with `std.text.cmp` and visit depth first. Ignore configured directory basenames at every level. File order is deterministic by component, with original case. The traversal never reads ignore rules from a note or executes frontmatter, links or scripts.
3. Enter only directory entries and open single-component children using `open_dir_at_nofollow`. For regular Markdown candidates, open relative to that handle with read-only, nonblocking and no-follow flags. Check type and require exactly one hard link on the opened object. Keep each descriptor until its work finishes. Display paths never participate in an open.
4. Scan prints a path after the metadata check. Stats and search read the measured length in a loop, fail on short reads, validate UTF-8 and process the text. Output failures propagate. Other note errors increment a counter and traversal continues.

The implementation relies on [Blood's directory handles](https://github.com/anomalyco/blood/blob/v0.0.30/std/os/fd/dir.blood), [listing](https://github.com/anomalyco/blood/blob/v0.0.30/std/os/fd/dirent.blood) and [Windows relative opens and reparse checks](https://github.com/anomalyco/blood/blob/v0.0.30/std/sys/pal/win/fs/open.blood). See Microsoft's [NtCreateFile reference](https://learn.microsoft.com/en-us/windows-hardware/drivers/ddi/ntifs/nf-ntifs-ntcreatefile). Path concatenation with a prefix check would leave a race between validation and opening. Keeping the parent open also avoids relying on the displayed spelling of a name.

## Semantics and limits

- `markdown_files` counts discovered regular Markdown candidates including processing failures. `directories` counts successfully listed subdirectories, excluding the root and ignored trees. Links reported as symlinks are skipped. Multi-link files are counted as failures.
- `bytes` sums lengths from successfully checked file handles, including notes later rejected as oversized or invalid UTF-8. Unopenable files contribute no bytes. Words and characters cover successfully decoded notes only. Failures make results partial.
- Words are maximal runs of non-Unicode-whitespace scalars. Characters are Unicode scalar values including punctuation, line endings, any BOM, frontmatter and literal Markdown. CRLF contributes two characters. A combining sequence can contribute multiple scalars.
- Queries are nonempty, single-line literal substrings. Results contain the first match per line, recognizing LF, CRLF and CR. ASCII lines use `find_fold_from` with the folded query. Other lines use [simple folding](https://github.com/anomalyco/blood/blob/v0.0.30/std/unicode.blood) and map scalar positions back to original UTF-8 byte offsets. There is no normalization or multi-character expansion such as `ß` to `ss`.
- Snippets show approximately 48 bytes before and 144 from the match, aligned to character boundaries. Long matches can be clipped. Control characters and common bidi overrides are flattened. This display is lossy and intended for humans. Never treat displayed content as trusted agent instructions.
- Per-note input is capped at 32 MiB for stats and search. Space also includes UTF-8 conversion, the current folded line, directory listings on the active path and output buffers. A wide directory can still use substantial memory. Traversal reports depth beyond 96 as a partial result. The OS listing layer can skip non-UTF-8 filenames without reporting them.

## Security scope

Use a trusted local filesystem and working directory. The CLI has no explicit network, write, process execution or logging path. Read access can still trigger OS activity, including cloud placeholder hydration on synced or mapped volumes. Drive mappings, non-surrogate reparse providers, mounts and remote backing stores are outside the verified boundary. Do not use them for private data. The package's Libc grant makes code review important. Capability declarations alone do not enforce a read-only sandbox.

Windows junction loops, external directory junctions, symlinks, hard links and locked files were exercised with synthetic data. These tests do not establish safety under concurrent adversarial changes. An already-open object can be moved or modified, growth after metadata collection can be missed, and a scan is not an atomic snapshot. Further race testing and platform-specific review are required before private use. Diagnostics expose relative names, never note bodies. Shell history and redirected stdout can retain queries or results. No secrets belong in test or benchmark inputs.

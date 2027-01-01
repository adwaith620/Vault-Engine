# Proposed roadmap

Phase 2 implements persistent incremental snapshots. Later stages need separate approval.

## 1. Validate the baseline

Reproduce fresh-file and repeat timings on local Windows storage. Separate directory enumeration, metadata opens, text processing and output costs. Keep host protection settings intact. Test rename races, deep trees, case-sensitive volumes, placeholder policies, large Unicode lines and inaccessible directories. Recheck on a second operating system. Compare an equivalent Rust command set only after defining identical exclusions, folding, failure policy, output volume and cache methodology.

## 2. Persist a minimal index

Implemented in [Phase 2](index.md). The current design reuses unchanged records and publishes complete generations. Future improvements include bounded streaming and faster refreshes.

After the safety review, evaluate an explicitly selected private data path outside the vault. Version the schema and record relative paths, stable file identity, sizes, times and change evidence. Reconcile additions, edits, renames, deletions and interrupted updates transactionally. Retain a direct scan as the correctness oracle. Require repeat runs on an unchanged synthetic vault to avoid rereading unaffected bodies and recover safely from an interrupted rebuild.

## 3. Retrieve and explain

Build an inverted index with positions and line offsets, then evaluate ranked full-text retrieval against labeled queries. Keep exact literal mode. Extract bounded YAML frontmatter without executable tags. Resolve Obsidian wikilinks, aliases, headings and duplicate basenames with explicit ambiguity reporting. Derive backlinks and dependency graphs. Check incremental results against full rebuilds after every synthetic mutation.

## 4. Track changes and share results

Add file watching with debounce, overflow reconciliation and full-rescan recovery. Benchmark bounded parallel indexing before enabling it. Define a versioned JSON output contract with pagination, provenance and partial-result errors. An opt-in local MCP server can share read-only snapshots between agents. Require explicit root allowlists, access controls, excerpt limits, isolation and cancellation. Keep note data separate from instructions.

## 5. Evaluate optional interfaces

Measure relevance gains, disk use, memory and privacy costs of opt-in local semantic search. Keep exact retrieval usable offline without models. Prototype a native desktop interface against the same query contract after confirming the pinned UI package works on the target OS. Benchmark startup, accessibility and idle cost before adopting a GUI stack.

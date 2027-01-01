# Vault Engine

A read-only CLI for discovering Markdown, counting text and finding matching lines in a local vault. The CLI reads the filesystem on each invocation. There is no index, background process, network client or note editor.

**Status** — Feasibility prototype. Verified on Windows 11 x64 with [Blood 0.0.30](https://github.com/anomalyco/blood/releases/tag/v0.0.30). Use synthetic fixtures while evaluating the pre-alpha toolchain and containment policy.

## Try it

From the repository root in PowerShell 7, use the local build or follow [compiler setup](docs/setup.md).

```powershell
.\bin\vault-engine.exe --help
.\bin\vault-engine.exe --version
.\bin\vault-engine.exe scan tests/fixtures/vault
.\bin\vault-engine.exe stats tests/fixtures/vault
.\bin\vault-engine.exe search tests/fixtures/vault "CAFÉ" --ignore Beta
```

The last command prints two original lines to stdout.

```text
Alpha/same.md:2:title: Café
Alpha/深い/λ🙂.MD:2:Café needle
```

## Command contract

| Command | Standard output |
| --- | --- |
| `scan ROOT` | One metadata-verified, single-link Markdown path per line, relative to ROOT |
| `stats ROOT` | Discovered files, listed subdirectories, words, Unicode scalar values, bytes, failures and elapsed microseconds |
| `search ROOT QUERY` | `path:line:snippet` once per matching line, one-based, in sorted depth-first order |

- Use a relative path under the current directory or a local absolute drive path. Quote paths and queries containing spaces. Parent components, UNC and device paths are rejected. Use an ordinary local directory on a trusted volume.
- Append `--ignore NAME` as often as needed. This adds case-insensitive directory basenames to `.git`, `.obsidian` and `.trash`. Only the `.md` extension qualifies, in any ASCII case.
- Scan and search send counters and elapsed microseconds to stderr. Failures identify relative paths without note contents. Search output contains private text by design. Keep it local.
- Exit `0` includes no matches, `1` means partial coverage, and `2` indicates invalid invocation, an unusable root or output failure.
- Stats and search accept UTF-8 notes up to 32 MiB each. Traversal stops after 96 subdirectory levels. Search uses simple Unicode case folding and treats queries as literal text. See [semantics and boundaries](docs/architecture.md).

## Verify

```powershell
blood check
blood lint
blood test --engine native
blood build -o bin/vault-engine.exe
.\tests\cli.ps1
.\bench\measure.ps1
```

On Windows, run `./tests/races.ps1` with symlink creation enabled to exercise concurrent replacements. A file can appear in scan even when a data lock prevents reading its body.

Use `./bench/measure.ps1 -Separate` to give each command a newly generated tree. Search and stats read up to four adjacent notes concurrently and emit results in traversal order.

The scripts create unique synthetic folders under the system temporary directory by default. Use `-Scratch` with an existing local scratch directory to choose a different location. They leave generated data there for inspection. The CLI tests create links, including a junction loop on Windows. Avoid recursive tools that follow links.

[Setup and compiler findings](docs/setup.md) · [Architecture](docs/architecture.md) · [Phase 1 baseline](bench/results.md) · [Phase 1.5 measurements](bench/phase15.md) · [Windows first-read investigation](bench/first-read.md) · [Roadmap](docs/roadmap.md) · [MIT license](LICENSE)

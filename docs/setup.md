# Compiler setup and feasibility

Verified on 2027-01-01 with [Anomaly's v0.0.30 release](https://github.com/anomalyco/blood/releases/tag/v0.0.30), the latest published release at inspection. The tag resolves to `c28f09053cb2fdabfd3bd6ee6aa8222ad3614309`. The compiler identifies itself as `blood 0.0.30 (#29ac5249, store vintage #0a10e4f8)`. These are different identifiers. The [standalone package pin](https://github.com/anomalyco/blood/blob/v0.0.30/docs/guide/packages.md) is `toolchain: "0.0.30"`.

## Reuse the local toolchain

Run from the repository root. Select the parent of your sdk and llvm directories. The environment variables below apply only to this session. The executable runs without these build tools.

```powershell
$tools = (Resolve-Path (Read-Host "Toolchain directory")).Path
$env:PATH = "$tools\sdk\bin;$tools\llvm\bin;$env:PATH"
$env:BLOOD_CC = "$tools\llvm\bin\clang.exe"
blood --version
clang --version
lld-link --version
blood check
blood lint
blood test --engine native --release
New-Item -Type Directory -Force bin | Out-Null
blood build -o bin/vault-engine.exe
.\bin\vault-engine.exe --version
.\tests\cli.ps1 -Scratch $tools
```

## Reproduce on another Windows x64 machine

1. Follow the [Windows prerequisites](https://github.com/anomalyco/blood/blob/v0.0.30/docs/windows-bootstrap.md). Use Visual Studio C++ desktop tools, Windows SDK and Clang 16+ with `lld-link`. This run used installed VS 18 Community tools and SDK 10.0.26100.0. Clang and LLD were missing, so only the required programs and x64 builtins were extracted locally from [LLVM 20.1.8](https://github.com/llvm/llvm-project/releases/tag/llvmorg-20.1.8). The verified `LLVM-20.1.8-win64.exe` digest was `3197846a2b19063687dd56e93e34cd941e3548d907f23a6131571321bdf9fe7b`. A standard LLVM installation of that version also provides these tools.
2. Put LLVM's bin directory on the current process PATH. Set `BLOOD_CC` to the full path of its `clang.exe`. In a fresh scratch folder download and verify the official compiler. Keep its extracted directories together.

```powershell
$zip = 'blood-0.0.30-windows-x86_64.zip'
$url = "https://github.com/anomalyco/blood/releases/download/v0.0.30/$zip"
Invoke-WebRequest -Uri $url -OutFile $zip
$sha = 'cd2afe5aeeb4a63d72cf7800b27bb349a99b069ddbae7592852778dbf9fddbec'
if ((Get-FileHash $zip -Algorithm SHA256).Hash -ne $sha) { throw 'Digest mismatch' }
Expand-Archive -LiteralPath $zip -DestinationPath sdk
$env:PATH = "$PWD\sdk\bin;$env:PATH"
blood --version
```

3. Return to the repository root and run the checks and build above. No package downloads are needed. The [official skill](https://github.com/anomalyco/blood/tree/v0.0.30/skills/blood) is optional for builders. For agent use, install only that directory from the same tag and keep the examples and references. The skill's syntax summary mentions an older snapshot. Check signatures against the pinned binary.
4. Windows x64 is experimental upstream. Blood is pre-alpha with no compatibility promise before 1.0. Recheck native execution, byte counts, link cases, performance and all compiler flags before upgrading. WSL was unnecessary. Linux and macOS remain unverified.

## Evidence by capability

| Area | Evidence and limits |
| --- | --- |
| Language | Used [namespace and visibility rules](https://github.com/anomalyco/blood/blob/v0.0.30/docs/guide/language.md), [ownership specification](https://github.com/anomalyco/blood/blob/v0.0.30/docs/features/ownership-spec.md), [effects](https://github.com/anomalyco/blood/blob/v0.0.30/docs/guide/effects.md) and [official examples](https://github.com/anomalyco/blood/tree/v0.0.30/examples). A generated starter compiled, tested, ran and printed `hello from probe`. A borrowed string slice needed an owned copy before splitting in the root parser. |
| Files, collections and failure handling | Native probe and CLI exercised `DirFd`, listing, handle-relative opens, `fstat`, bounded reads, deferred close, `Vec` sorting, enums, `Option`, typed `fails`, `?` and `catch`. Invalid UTF-8 and sharing violations produced partial results. Directory listing skips non-UTF-8 names. |
| Text and clock | Verified UTF-8 Windows arguments and paths, scalar iteration, Unicode simple folding, ASCII fast search, byte-safe line slicing and `std.time.Timer`. [ASCII search](https://github.com/anomalyco/blood/blob/v0.0.30/std/text/case.blood) alone cannot meet the Unicode search requirement. |
| Tests | `blood check`, `blood lint`, native tests and compiled CLI checks ran. VM-only execution refused the Stdio capture test with `host effects require native execution`. Five pure tests ran there. [Test guide](https://github.com/anomalyco/blood/blob/v0.0.30/docs/guide/testing.md) |
| Concurrency and serialization | A separate native smoke test joined `all` arms with `std.tasks.Tasks.Deterministic` and checked `std.json.encode("ok")`. Deterministic native arms execute inline. No throughput claim, worker pool or structured CLI output. See [concurrency](https://github.com/anomalyco/blood/blob/v0.0.30/docs/guide/concurrency.md) and [JSON](https://github.com/anomalyco/blood/blob/v0.0.30/std/json.blood). |
| FFI | Blood's `std.os.Libc` service requires `ffi: Ffi {}`. The package uses only Blood std APIs. No foreign source, custom imports or native bridge. [Extern services and C ABI](https://github.com/anomalyco/blood/blob/v0.0.30/docs/guide/ffi.md) were inspected, not separately proven. |
| UI | [First-party GPU UI](https://github.com/anomalyco/blood/blob/v0.0.30/pkg/ui/README.md) and [desktop entry points](https://github.com/anomalyco/blood/blob/v0.0.30/docs/guide/ui.md) exist. Upstream notes older Windows UI verification. No GUI was built or tested here. |

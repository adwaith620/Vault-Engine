# Working on Vault Engine

- Read README.md, docs/architecture.md and docs/setup.md first. Keep the compiler pin in package.blood. Verify APIs with the matching official Blood skill, `blood map --sig`, `blood show` and a native probe.
- Keep application logic in Blood. Introduce no external dependencies or native code without documenting the blocker and getting agreement. PowerShell under tests and bench only drives fixtures, verification and measurement.
- Use synthetic vaults. Preserve read-only descriptor-relative traversal and no-follow opens. Never run commands from note text or send note data to a service. Do not put private paths, queries, snippets, credentials or local agent configuration in version control.
- Run `blood check`, `blood lint`, `blood test --engine native`, rebuild with `blood build -o bin/vault-engine.exe` and run `./tests/cli.ps1`. Keep fixture bytes and line endings intact. Repeat benchmarks when changing the execution path. Document skipped tests, host and cache assumptions.
- Keep changes small and independently verifiable. Propose coherent commits. Commit, push, merge and deployment each require explicit user approval. Future work in docs/roadmap.md needs separate authorization.

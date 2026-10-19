# Tests

```text
tests/
  specs/
    unit/
    integration/
  fixtures/
  support/
```

| Path                 | Contents                                                                           |
| -------------------- | ---------------------------------------------------------------------------------- |
| `specs/unit/`        | Isolated helpers, configuration assertions, and repository guards                  |
| `specs/integration/` | Module evaluation, generated configuration, packaged tools, and activation entries |
| `fixtures/`          | Sample inputs, fake commands, and stub services                                    |
| `support/`           | Shared helpers and validators, including readiness polling and syntax checks       |

Group specs by feature and keep each feature's `default.nix` beside its test sources. Assertions belong in `specs/`, not `support/`.

`outputs/checks.nix` registers checks and supplies module configurations. Directory placement does not control discovery or public check names.

```sh
nix build --no-link --print-build-logs .#checks.x86_64-linux.pi-settings
just check-fast
just check
```

`just check-fast` excludes full font builds. `just check` runs every flake check.

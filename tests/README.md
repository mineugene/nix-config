# Tests

```text
tests/
  utility/
    harness/
  unit/
    specs/<feature>/
  integration/
    specs/<feature>/
    doubles/<feature>/
    fixtures/<feature>/
```

| Path                    | Contents                                                                           |
| ----------------------- | ---------------------------------------------------------------------------------- |
| `unit/specs/`           | Isolated helpers, configuration assertions, and repository guards                  |
| `integration/specs/`    | Module evaluation, generated configuration, packaged tools, and activation entries |
| `integration/doubles/`  | Fake commands, stub services, and stand-in components                              |
| `integration/fixtures/` | Sample inputs and feature-specific test data                                       |
| `utility/`              | Shared helpers and validators, including readiness polling and syntax checks       |
| `utility/harness/`      | Reusable PTY, process, and tmux test harness helpers                               |

Group specs by feature and keep each feature's `default.nix` beside its test sources. Feature assets live under the matching `doubles/<feature>/` or `fixtures/<feature>/` directory. Assertions belong in `specs/`; `utility/` holds reusable plumbing, including `utility/harness/` for PTY and process orchestration.

`outputs/checks.nix` registers checks and supplies module configurations. Runtime feature checks use minimal Home Manager fixtures for the modules they exercise; only `home-public-modules` composes the shared profile. Directory placement does not control discovery or public check names.

Use POSIX shell checks for small argument and output assertions. Use `pytest` for stateful runtime scenarios that need fixtures, parametrization, or structured assertions.

```sh
nix build --no-link --print-build-logs .#checks.x86_64-linux.pi-settings
just check-fast
just check
```

`just check-fast` excludes full font builds. `just check` runs every flake check.

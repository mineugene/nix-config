#!/bin/sh
set -eu

nix flake metadata
nix run .#gitleaks -- git --redact

# Evaluating every check needs about 6 GiB, and the runner has 8 GiB without
# swap. Evaluation must exit before builds start.
nix flake check --no-build
drvs=$(nix eval --raw .#checks.x86_64-linux --apply \
    'checks: toString (map (check: check.drvPath + "^*") (builtins.attrValues checks))')
# shellcheck disable=SC2086 # Store paths contain no whitespace or glob matches.
nix build --no-link --print-build-logs $drvs

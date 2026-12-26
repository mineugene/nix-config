#!/bin/sh
set -eu

nix flake metadata
nix run .#gitleaks -- git --redact

# Evaluating every check needs about 6 GiB, and the runner has 8 GiB without
# swap. Evaluation must exit before builds start.
nix flake check --no-build --option allow-import-from-derivation false
drvs=$(nix eval --raw .#checks.x86_64-linux --apply \
    'checks: toString (map (check: check.drvPath + "^*") (builtins.attrValues checks))')
# Build one derivation at a time; the runner has 8 GiB without swap.
# shellcheck disable=SC2086 # Store paths contain no whitespace or glob matches.
nix build --max-jobs 1 --no-link --print-build-logs $drvs

#!/bin/sh
set -eu

nix flake metadata
nix run .#gitleaks -- git --redact
nix flake check --print-build-logs

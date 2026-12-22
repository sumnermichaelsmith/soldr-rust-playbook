#!/usr/bin/env bash
# The local loop for a soldr-wired Rust repository.
# Run from the repository root. Nothing here needs Forge CI credentials.
set -euo pipefail

command -v soldr >/dev/null 2>&1 || uv tool install --upgrade soldr

# Manifests must agree before we spend a compile (fast, stdlib only).
if [ -f ci/check_manifest.py ]; then
  python3 ci/check_manifest.py
fi

soldr cargo build --workspace          # == soldr build --workspace
soldr cargo test --workspace           # == soldr test --workspace
soldr lint rust --check                # fmt + clippy (+ dylint when declared)
soldr ci-test                          # the prescribed CI validation DAG
soldr status                           # cache hits/misses and toolchain

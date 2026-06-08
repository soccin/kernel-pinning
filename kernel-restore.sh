#!/usr/bin/env bash
# Check out each kernel at the commit recorded in KERNEL.lock.
#
# Canonical source: ~/code/kernel-pinning  (copied into each project's bin/)
set -euo pipefail

[ -f KERNEL.lock ] || { echo "no KERNEL.lock in $(pwd)"; exit 1; }

grep -v '^#' KERNEL.lock | while read -r k sha _rest; do
  [ -d "$k/.git" ] || { echo "missing kernel: $k"; continue; }
  echo "restoring $k -> $sha"
  git -C "$k" checkout "$sha"
done

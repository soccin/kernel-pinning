#!/usr/bin/env bash
# Install Kernel Pinning into the project in the CURRENT directory.
#
# Usage:
#   cd ~/some/project
#   ~/code/kernel-pinning/install.sh KERNEL [KERNEL ...]
#
# Example:
#   ~/code/kernel-pinning/install.sh HaloXi
#
# What it does (idempotent):
#   1. Verifies CWD is a git repo.
#   2. git rm --cached each kernel (drop any accidental gitlink) and
#      adds "KERNEL/" to .gitignore.
#   3. Seeds KERNEL.lock with each kernel's current HEAD.
#   4. Installs the post-commit hook into .git/hooks.
#   5. Copies kernel-restore.sh into bin/.
#
# Records only. Never pulls/updates kernel content.
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

[ -d .git ] || { echo "error: not a git repo (run from project root)"; exit 1; }
[ "$#" -ge 1 ] || { echo "usage: install.sh KERNEL [KERNEL ...]"; exit 1; }

# 1+2. Untrack each kernel and ignore it.
touch .gitignore
for k in "$@"; do
  [ -d "$k/.git" ] || { echo "warning: $k is not a git repo; skipping"; continue; }
  git rm --cached -rf "$k" >/dev/null 2>&1 || true
  grep -qxF "$k/" .gitignore || printf '%s/\n' "$k" >> .gitignore
done

# 3. Seed KERNEL.lock.
{
  echo "# kernel   commit    branch              date"
  for k in "$@"; do
    [ -d "$k/.git" ] || continue
    sha=$(git -C "$k" rev-parse --short HEAD)
    br=$(git -C "$k" rev-parse --abbrev-ref HEAD)
    printf "%-10s %-9s %-19s %s\n" "$k" "$sha" "$br" "$(date +%F)"
  done
} > KERNEL.lock

# 4. Install hook.
cp "$SRC/post-commit" .git/hooks/post-commit
chmod +x .git/hooks/post-commit

# 5. Drop restore script.
mkdir -p bin
cp "$SRC/kernel-restore.sh" bin/kernel-restore.sh
chmod +x bin/kernel-restore.sh

echo "Kernel Pinning installed."
echo "  pinned: $*"
echo "  files:  KERNEL.lock, bin/kernel-restore.sh, .git/hooks/post-commit"
echo "  next:   commit KERNEL.lock + bin/ when ready (hook lives in .git, not tracked)"

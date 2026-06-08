# Kernel Pinning

**The pattern for reusing a core analysis kernel across many projects, lightweight, no packaging.**

You keep your shared/core code ("kernel", e.g. `HaloXi`) as its own normal git
repo. A project that uses a kernel does NOT contain or track the kernel's code.
Instead the project tracks ONE small file recording *which commit of the kernel
it used*. That's the whole idea: **two independent repos + a pin file**.

This gives you:
- Reproducibility (you can always recreate the exact kernel state that made a result)
- Free, in-place development of the kernel (it's just a normal repo)
- Zero packaging, zero submodules, zero subtree sync hell

---

## The two unbreakable rules

1. **Automate the bookkeeping. NEVER automate the version bump.**
   A hook *records* the kernel commit. It must never `pull`/`update`/change the
   kernel's content. The pin changes only when YOU deliberately move it.

2. **Develop in the kernel repo; use a pinned commit in the project.**
   When using teaches you what to develop (it always does): make the change in
   the kernel repo, commit it, then the project's pin moves forward when you
   choose. For a messy "I need to hack the kernel to make THIS project work"
   phase, use a kernel BRANCH and pin the project to that branch's commit.

## Two hard rules learned from the draft-commit skill

- **Use `post-commit`, NOT `pre-commit`.** This pattern is compatible with the
  `draft-commit` skill *only* with a `post-commit` hook. A `pre-commit` hook
  would inject `KERNEL.lock` into a commit you already reviewed/edited, and
  would fire inside the skill's `git commit -F`, risking an abort right after
  you hand-edit the message. `post-commit` runs after the commit succeeds,
  never alters the reviewed commit, and cannot abort it.

- **The hook must ONLY `git add KERNEL.lock` — never `git add -A` or `git add .`.**
  A blanket add would sweep in `draft-commit`'s `commit_message_*.md` temp file
  (it lives in the working dir, not /tmp). Stage the lock file by name, nothing
  else.

- **Keep every script bash 3.2-safe.** macOS ships bash 3.2 (2007), and
  `#!/usr/bin/env bash` resolves to it. The original hook used `mapfile` (a bash
  4.0 feature) and failed `command not found` on *every* commit. Avoid bash 4+
  features: `mapfile`/`readarray`, associative arrays (`declare -A`), and
  case-conversion expansions (`${var,,}`, `${var^^}`). Use a plain
  `for x in $list` word-split loop instead of `mapfile`.

---

## Setup (do this once per project)

Assumes layout:
```
Proj_X/            <- project repo
  HaloXi/          <- kernel: its own independent git repo, nested on disk
  KERNEL.lock      <- tracked pin file (project repo tracks this)
  .git/hooks/post-commit
```

### 1. Stop the project from tracking the kernel's code

```
git rm --cached -f HaloXi        # remove gitlink if it got added
```
Add to project `.gitignore`:
```
HaloXi/
```

### 2. Create the pin file `KERNEL.lock`

Plain text, human-readable. One line per kernel:
```
# kernel   commit    branch              date
HaloXi     a1b2c3d   feat/projb-norm     2026-06-08
```

### 3. Install the project `post-commit` hook

`.git/hooks/post-commit` (make it executable: `chmod +x`):

```bash
#!/usr/bin/env bash
# Kernel Pinning: stamp each kernel's current HEAD into KERNEL.lock.
# RECORDS ONLY. Never pulls or changes kernel content.
set -euo pipefail
LOCK="KERNEL.lock"
KERNELS=(HaloXi)        # list every kernel dir this project uses

{
  echo "# kernel   commit    branch              date"
  for k in "${KERNELS[@]}"; do
    [ -d "$k/.git" ] || continue
    sha=$(git -C "$k" rev-parse --short HEAD)
    br=$(git -C "$k" rev-parse --abbrev-ref HEAD)
    printf "%-10s %-9s %-19s %s\n" "$k" "$sha" "$br" "$(date +%F)"
  done
} > "$LOCK"

# Re-stage if the lock changed (amend-free: it lands in the NEXT commit).
git add "$LOCK" 2>/dev/null || true
```

Note: the hook writes the pin AFTER the commit, so the updated `KERNEL.lock`
rides along in your *next* commit. That's intentional and safe. If you want it
in the *same* commit, use a `pre-commit` hook instead and `git add` before exit.

### 4. Restore script `bin/kernel-restore.sh` (recreate a pinned state)

```bash
#!/usr/bin/env bash
# Check out each kernel at the commit recorded in KERNEL.lock.
set -euo pipefail
grep -v '^#' KERNEL.lock | while read -r k sha _rest; do
  [ -d "$k/.git" ] || { echo "missing kernel: $k"; continue; }
  echo "restoring $k -> $sha"
  git -C "$k" checkout "$sha"
done
```

---

## Daily use

- **Just using the kernel:** do nothing. Commit your project normally; the hook
  stamps the pin automatically.
- **Kernel needs a change:** `cd HaloXi`, edit, commit there. Back in the
  project, your next commit records the new kernel commit. Done.
- **Experimental kernel hacking for one project:** branch the kernel
  (`git -C HaloXi switch -c feat/projx-hack`), work, and the pin records that
  branch's commit. Promote to kernel `main` later, or fold into a
  project-local override if it's project-specific.
- **Reproduce an old state:** `bash bin/kernel-restore.sh` (after checking out
  the old project commit whose `KERNEL.lock` you want).

---

## Retrofitting old projects (you'll do this many times)

For each existing project that nests a kernel:
1. `git -C <project> rm --cached -f <kernel>`
2. add `<kernel>/` to `.gitignore`
3. add `KERNEL.lock`, the `post-commit` hook, `bin/kernel-restore.sh`
4. one commit to capture the current pin

---

## Appendix: Tier 2 (if hand-rolled ever feels too DIY)

If you outgrow the pin-file-and-hook approach, off-the-shelf tools do the same
"pin a version without packaging" idea with a real lockfile:

- **vendir** (carvel.dev): `vendir.yml` declares "pull kernel from repo@ref into
  path"; `vendir.lock.yml` records the resolved commit. `vendir sync` to update.
- **peru**: declare imports in `peru.yaml`, `peru sync` vendors pinned copies.
- **git subtree (pull half only):** `subtree pull --squash` to vendor; promote
  hacks back by hand. The "subtree is hell" reputation is about *continuous
  two-way* sync, which this pattern avoids.

These vendor files INTO the project (clone-trivial for others). The Tier 0
pattern keeps repos separate (lighter for solo dev). Same core idea: record the
version, never auto-bump it.

---

## Why not the alternatives (so future-you doesn't relitigate)

- **Submodules:** pain lands on everyone who clones (`--recursive`, init/update);
  rigid pointer model fights in-place kernel hacking.
- **Subtree (full two-way):** stateless clunky commands, mixed history, slow
  push, synthetic-ancestor conflicts. Maintainer pays silently.
- **R packages / renv:** correct for *distributed shared libraries*, massive
  yak-shaving for a personal kernel only you run. Use only if a kernel becomes a
  real library other people install.

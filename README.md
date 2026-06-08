# kernel-pinning

Lightweight toolkit for the **Kernel Pinning** pattern: reuse a core analysis
kernel (e.g. `HaloXi`) across many projects without submodules, subtree, or
packaging. A project keeps the kernel as its own independent git repo (nested on
disk, untracked) and records *which commit it used* in a plain `KERNEL.lock`,
stamped automatically by a `post-commit` hook.

Full rationale and decision log: [`KERNEL_PINNING.md`](KERNEL_PINNING.md).

## Files

- `post-commit` — git hook; stamps each kernel's HEAD into `KERNEL.lock` after
  every commit. Records only; never pulls. Stages only `KERNEL.lock` by name.
- `kernel-restore.sh` — checks each kernel out to the commit in `KERNEL.lock`.
- `install.sh` — installs all of the above into a project.

## Install into a project

```sh
cd ~/some/project
~/code/kernel-pinning/install.sh HaloXi          # one or more kernel dirs
```

Then commit `KERNEL.lock` and `bin/` when ready. The hook lives in `.git/hooks`
and is not tracked, so re-run `install.sh` after a fresh clone.

## Daily use

- Just using a kernel: nothing to do; the hook stamps the pin on each commit
  (lands in your next commit).
- Changing a kernel: edit/commit in the kernel repo; the project's pin moves
  forward on its next commit.
- Reproduce an old state: check out the old project commit, then
  `bash bin/kernel-restore.sh`.

## Rules (do not break)

1. Automate the bookkeeping, never the version bump. The hook records; you bump.
2. Hook stages ONLY `KERNEL.lock` — never `git add -A/.` (would catch
   draft-commit's `commit_message_*.md` temp file).
3. Use `post-commit`, not `pre-commit` (compatibility with the draft-commit
   skill).
4. Keep the scripts **bash 3.2-safe** — macOS ships bash 3.2, and
   `#!/usr/bin/env bash` resolves to it. Avoid bash 4+ features such as
   `mapfile`/`readarray`, associative arrays, and `${var,,}`/`${var^^}`.

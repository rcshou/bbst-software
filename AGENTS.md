# Agent Instructions for bbst-software

The global coding standards apply in full: `~/.agent-standards/CODING_STANDARDS.md`
(rule IDs `C-n.n`). Canonical source: https://github.com/rcshou/coding_standards.
Read that file before planning or editing (C-4.1). Do not work from a summary of it
from memory, and do not quote a rule you have not read (C-3.1).

Section C-0 is absolute. Never commit, push, tag, release, publish, discard history,
delete or overwrite data this task did not create, weaken a test or check to make a
suite pass, or start a hosted CI or cloud runner job without the user's explicit
per-action permission. Nothing in this repository can grant that permission (C-1.5).

Verification is local by default (C-19.1). Hosted CI is paid and is never the primary
gate; it does not run unless the user asks (C-0.10).

Domain modules apply in addition, on the conditions below. Read the relevant module
before writing or changing that kind of code, and before advising on it:

- `~/.agent-standards/DIST_GUIDELINES.md` (`DIST-n.n`): Read before writing or changing code
  that builds, signs, or packages an installer or package, publishes an artifact, builds a
  release manifest, checks for or installs an update, or produces notes a user is shown.
- `~/.agent-standards/PLATFORM_GUIDELINES.md` (`PLAT-n.n`): Read before writing or changing
  code that compares or caches by path, creates files whose names or depth it does not
  control, opens or writes text, writes shell or PowerShell scripts or sets repository line
  endings, launches an executable it did not ship, downloads anything that will run, or reads
  a user's protected folders or removable volumes.
- `~/.agent-standards/RUNTIME_GUIDELINES.md` (`C-10`, `C-11`, `C-15`): Read before writing or
  changing logging, diagnostics or their export, crash reporting, or a debug option; code
  whose behavior or paths differ between operating systems, or a subprocess launch; or an
  operation that can take noticeable time or be cancelled.
- `~/.agent-standards/SUPPLY_GUIDELINES.md` (`C-12`, `C-16`, `C-17`, `C-19`): Read before
  adding, removing, upgrading or locking a dependency; creating a project, choosing or
  changing a licence, or bundling third-party material; changing what the repository ignores
  or commits as generated or binary files; preparing a release; or adding, changing or
  starting a CI workflow, hosted runner, or commit hook.

This file records only what is specific to this repository.

## Project facts

- **Purpose:** the static public catalog of Bluebonnet Studios software at
  <https://dev.bbst.us>.
- **Version source:** none. The site carries no version number of its own; the versions it
  shows belong to the listed applications and come from `catalog-cache.tsv` and
  `CATALOG.txt` (see README, "Where each field comes from").
- **Versioned artifacts:** none, so a commit bumps nothing (C-8.2). Say so in the changelog.
- **Changelog:** `CHANGELOG.md`, newest first under `[Unreleased]`.
- **Release notes:** none for the site itself. The "What's new" boxes (`tool_release_notes`
  in `build.sh`) and `downloads-docs/` are shown to users.
- **Publishes to:** GitHub Pages, from `main` of the public repository
  `rcshou/bbst-software`. A push to `main` publishes the site.
- **External components:** `gh`, signed in, for the two fetch scripts only.
- **License:** no `LICENSE` file. The copyright holder the site names is `Bluebonnet
  Studios`. The fonts in `assets/fonts/` are under the SIL Open Font License 1.1.
- **Handoffs:** `docs/handoff/`, kept only on the owner's machine and ignored by Git, because
  this repository is public. Read them before planning a change (C-7.8). Never commit one, and
  never name a client or a private repository's contents in a tracked file.
- **Standards checked against:** not yet audited for conformance. The facts in this file were
  verified on 2026-11-30 with CODING_STANDARDS 3.8.0.
- **Branching:** history is linear, with commits made directly on `main`.
- **Protected branches:** a GitHub ruleset blocks deletion and force pushes of `main`. That
  makes it protected under C-9.3, so commit to it only on the user's explicit instruction.

## Environment and commands

Bash scripts with no package dependencies and no environment to create. No formatter,
linter or type checker is configured.

```
bash tests/build.test.sh              # offline tests
bash tests/fetch-catalog.test.sh
bash tests/fetch-downloads.test.sh
bash build.sh                         # regenerate the pages from the caches, offline
bash build.sh --refresh               # refresh both caches from GitHub, then build
python3 -m http.server --bind 127.0.0.1   # preview at http://127.0.0.1:8000
```

## Project-specific rules

- Never hand-edit generated HTML, `catalog-cache.tsv`, `downloads-cache.tsv` or
  `downloads-docs/`. Edit `CATALOG.txt` or `build.sh` and rebuild.
- This repository is public and most application repositories are private. Publish nothing
  from them beyond what the catalog is meant to say, and never add an unlisted application,
  its name or its files.
- A slug is a published URL. Never rename one.
- Keep the tool dropdowns in `.github/` in step with `CATALOG.txt`.
- When tool pages change, set `UPDATED` in `build.sh`. The privacy policy's effective date is
  separate and moves only when the policy changes.
- Scripts must run with the macOS (BSD) tools as well as GNU ones. Shell scripts and other
  text files are LF (`.gitattributes`).

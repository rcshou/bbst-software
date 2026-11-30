# Open items check and follow-up

**Date:** 2026-11-30
**Scope:** `bbst-software`, plus three listed application repositories where noted.

## Purpose

Re-checks the open items of `2026-08-31_catalog_content_and_release_metadata.md` and
`2026-09-16_downloads_and_lightroom_split.md`, then records the owner's decisions on them and
the work that followed. Supersedes their task status where stated below.

## Current state, and how it was verified

- `main` was first fast-forwarded to `78a4965`. Before any change, all three test suites
  passed, an offline build reproduced every committed page, and `dev.bbst.us` served HTML
  and `styles.css` byte-identical to that commit.
- After the changes: `tests/build.test.sh` 15 passed, `tests/fetch-catalog.test.sh` 18
  passed, `tests/fetch-downloads.test.sh` all passed, on macOS. Both fetches ran against
  GitHub.
- The home page was rendered in headless Chrome in light and dark at 1280px wide, before and
  after the WebP change, with no visible difference; the server log showed the WebP files
  being requested.

## What changed in this pass

- `CATALOG.txt` ninth column accepts `@path` to a version file. OCR Bench now lists 0.4.506
  and Cassandra Risking 0.8.15 from their default branches.
- `fetch-catalog.sh` reports "Proprietary" for an unidentified licence file that says so;
  Cassandra now shows it.
- Cassandra page copy checked against its README, user guide and the 0.7 and 0.8 release
  notes, and corrected: no evidence-native workflow for new work, the prospect roll-up, DHI
  applying to charge and trap, and local storage.
- WebP copies of the home crown (about 270 KB instead of about 830 KB), PNG fallback.
- `AGENTS.md` filled in; repeated `CHANGELOG.md` headings merged.
- Local branch `catalog-content-rewrite` (merged) deleted. The local
  `LR_Location_caption` clone fast-forwarded to `1c43e53`.
- Outside this repository: `md_reader_tauri` now carries the official Apache-2.0 text,
  committed and pushed (see Closed), and a `README.md` was added, uncommitted, to the
  owner's `geocrawler_ps` working copy.

## Open items

1. **Geocrawler README:** written to the owner's `geocrawler_ps` working copy on the network
   share, **uncommitted**. That copy was 3 commits behind its remote, and the draft was
   checked against both; its commands were not run (they need Windows).
2. **Markdown Renderer** has no CI cost today because Actions is disabled there, but its
   `.github/workflows/ci.yml` triggers on every push to `main`, against C-19.4.
3. **Check Capture Year vs Folder** lists macOS only: the owner has not yet tested it on
   Windows.
4. **VCF Duplicates** lists Windows and says it has not been run there; confirmed still so.
5. **SEG-Y Coordinate Security** has no release or tag; 0.16.1 stays in the cache, by
   decision, to be revisited when its version changes.
6. **Cassandra Risking:** the page was corrected where wrong but not extended for newer
   features. Its catalog summary is still "Risking app".
7. **Standards conformance** of this repository has not been audited (`AGENTS.md`).
8. **Markdown Renderer build on this Mac:** the `md_reader` conda environment lacks PyYAML,
   and `scripts/build-backend.mjs` empties its output folders before it checks for a usable
   Python. A smoke check run during this pass therefore emptied `src-tauri/backend-dist`
   (ignored build output, earlier contents unknown). Fix the environment, then run
   `npm run build:backend`.

## Closed

- Markdown Renderer licence (08-31 item E): the official Apache-2.0 text was committed and
  pushed as `0e6277e` (version 1.9.7, not tagged or released, so the site still lists
  1.9.6). GitHub now identifies the repository as Apache-2.0.
- Location Caption Lua checks (09-16): run from a fresh clone at `1c43e53`, 185 passed, 0
  failed. Nothing about behaviour inside Lightroom was tested.
- Geocrawler licence (08-31 item E): its terms match the official Apache-2.0 text word for
  word; a notice header precedes them.
- Privacy page and server logs: the owner confirms bbst.us keeps no access logs.
- Home page crown size (08-31 item G).
- Cassandra README, Project2Excel releases, the content-rewrite merge and the unpushed
  Location Caption work (08-31 items D, A, I and next step 7).
- Tailpiece question (08-31 item G): `README.md` and `build.sh` both call the wide art a
  tailpiece. No decision record was found.

## Unverified

- Rendering on a physical phone, and the new `<picture>` markup in Safari, Firefox or Edge.
- OCR Bench and VCF Duplicates page and privacy copy against the running apps.
- Cassandra's page against the running application, and its privacy entry ("fully offline")
  beyond a search of the source for network imports.

## Decisions made

By the owner, 2026-11-30: list Cassandra's current version without a release, read from the
repository; show "Proprietary", read from its licence file; record version files in the
existing ninth column; restore the standard Apache text for Markdown Renderer; convert the
header images to WebP; commit and push this repository's changes, the Markdown Renderer
licence and this note. `assets/bluebonnet_art.png`
stays, by the earlier decision.

## Next steps

1. Owner: review and commit the Geocrawler README.
2. Owner: report the Windows test of Check Capture Year vs Folder.

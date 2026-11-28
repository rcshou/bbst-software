# Downloads, the Lightroom split, and six new catalog entries

**Date:** 2026-09-16
**Scope:** `bbst-software`. Supersedes the task status of
`2026-08-31_catalog_content_and_release_metadata.md` only where stated below; its open items
A, C, D, E, G, H and I are untouched by this pass and still stand.

## Purpose

Records a pass that did three things on top of the 2026-08-31 catalog redesign: brought over
the downloads feature built on a separate local line of work, replaced the archived
`LIghtroom_plugins` entries with the repositories it was split into, and listed six more apps.

## Current state, and how it was verified

- `CATALOG.txt` lists 16 apps in four categories. `bash build.sh --refresh` ran against the
  live GitHub API and the public `rcshou/bbst-downloads` repository; the build writes 25 pages.
- All 25 pages parse with balanced tags (Python `html.parser`), and every internal `href`,
  `src` and fragment resolves to an existing file and id.
- Two consecutive builds are byte-identical (compared by SHA-256).
- `tests/fetch-catalog.test.sh` (6 checks) and `tests/fetch-downloads.test.sh` pass. The
  catalog test fails against the previous `fetch-catalog.sh`, on the prefixed-tag case.
- Rendering was checked in headless Edge on Windows 11 at 1440px: home, Lightroom category,
  Find Similar Photos, PDF Processor, downloads and privacy.

## What changed in this pass

- Downloads: `fetch-downloads.sh` (now reads slugs and status from `CATALOG.txt` and versions
  from the three-column cache), `downloads.html`, `download-<slug>.html`, the Downloads nav
  link, Download buttons, `downloads-cache.tsv`, `downloads-docs/`, the lettered home crown.
- Catalog: the four split Lightroom repositories, Face Assistant, PDF Processor for
  Embeddings and vCard Cleaner, with page copy, licensing sections and privacy entries.
  APK Finder is `released`. `similars-and-statistics.html` is deleted, by decision.
- Fixes: prefixed release tags in `fetch-catalog.sh`; the silent `set -e` exit in `build.sh`.

## Later the same day

A second pass, on the owner's decisions, closed several items here and in item G of the
2026-08-31 handoff:

- **Narrow screens — resolved** (open item 1 below, and item G's 320px reflow). At 640px and
  below the navigation takes its own row. Measured in Edge over HTTP on 16 pages at 320px,
  390px and 1280px: no horizontal overflow, and the theme toggle keeps 30×30px. The 390px
  clipping noted under Unverified was a capture artifact; the same measurement at 390px
  showed no overflow before the change either.
- **Versions — resolved** (open item 3) with an optional ninth `CATALOG.txt` column, used
  only when nothing can be fetched and marked "no published release" on the tool page.
  vCard Cleaner has no version anywhere and still shows "—".
- **Item G, CSP — done**: a `<meta>` policy on every page, no inline script or style.
- **Item G, Google Fonts — done**: fonts self-hosted in `assets/fonts/`.
- **Item G, section labels — done**: they are `<h2>` headings.
- **Item G, still open**: `assets/bluebonnet_art.png` (kept, by decision), the tailpiece
  question, and the home-page crown's size.
- The local branches `backup/2026-09-16-local-catalog`, `catalog-split`, `site-rebuild` and
  `pre-rewrite-backup-20260830` were deleted at the owner's request; their commits remain
  only in the local reflog until it expires.
- Tests: `tests/build.test.sh` added. All three suites pass.

## Since this pass

Catalog refreshes only, recorded in `CHANGELOG.md`: the release box heading now reads
"What's new" instead of naming a version, PDF Classifier lists 1.2.3 (still `private`), and
APK Finder's public download moved from 0.21.5 to 0.22.0 and then 0.24.1. On 2026-10-17 the
three test suites passed and an offline `bash build.sh` produced no diff.

On 2026-11-28 Excel2Project was added as `private`, and Project2Excel (1.1.17) and
Geocrawler (2.20.12) refreshed. Later that day Excel2Project 0.9.28 and Project2Excel 1.1.20
were refreshed, and Excel2Project gained macOS: its releases now carry a Mac disk image, whose
own handoff records that Gatekeeper on a clean Mac was not checked.

The same day, on the owner's decisions, Scientific OCR Bench (`ocr-bench`) replaced PDF
Processor for Embeddings (`pdf-processor`) and VCF Duplicates (`vcf-duplicates`) replaced
vCard Cleaner (`vcard-cleaner`). Both are `dev`, and the two old pages were deleted. This
supersedes the `dev` statuses recorded for the old entries in open item 2. Points to revisit:

- OCR Bench has no release, so its version (0.4.494) is the hand-kept ninth column of
  `CATALOG.txt` and will go stale. Take it from `ocr_bench/version.py` when refreshing.
- VCF Duplicates lists "Windows · macOS" by the owner's choice; its 0.6.3 release notes say
  it has never been run on Windows, and the page says so. Revisit once it is tested there.
- Both pages and privacy entries were written from the source, without running either app.
- Resolved: Location Caption now lists MIT and 0.3.3. In its repository the holder became
  Bluebonnet Studios and the third-party data notice moved from `LICENSE` to `NOTICE`
  (commit `1c43e53`, pushed). Its Lua unit suite was not run, because the vendored
  interpreter is macOS only: run `bash tools/run_checks.sh` there on a Mac.
- Privacy page: "Information the publisher receives: None" has not been checked against what
  the web server at bbst.us logs for the Bakmil web app.

## Open items

1. ~~**Narrow screens.**~~ Resolved later the same day; see above.
2. ~~**Status of the new entries is an editorial call**~~ Confirmed by the owner on
   2026-09-17: the three split plugins `private`, Face Assistant `beta`, PDF Processor and
   vCard Cleaner `dev` stand as listed.
3. ~~**Versions for PDF Processor, vCard Cleaner and Bakmil Metro show "—"**~~ Resolved
   later the same day for the first two; vCard Cleaner has no version to show.
4. **Check Capture Year vs Folder is written for Windows too**, but has only been tested on a
   Mac, so the catalog lists macOS only. Add Windows to its platform once it is tested there.
   Owner action: the owner is testing it on Windows (2026-09-17). This is the only open
   item left in this handoff.

## Unverified

- Real phone rendering on a device. Layout was measured in Edge at phone widths, not on a
  phone.
- ~~Dark theme appearance.~~ Reviewed by the owner on 2026-09-17: good.
- ~~macOS rendering of the site.~~ Reviewed by the owner on 2026-09-17: good.

## Decisions

- The downloads feature was ported onto the 2026-08-31 redesign rather than merged, because
  the two lines disagreed on how the catalog is stored. The superseded local commit was never
  pushed, and its backup branch was later deleted at the owner's request.
- APK Finder stays under Web & Mobile; the separate Android category of the local line was
  dropped.
- Licensing restrictions on bundled or separately downloaded components are published on the
  tool pages rather than holding the tools back.
- Single-plugin Lightroom repositories use the `subpath` column so their version comes from
  `Info.lua`; none publishes release tags.

## Next steps

1. Owner: test Check Capture Year vs Folder on Windows (open item 4), then add Windows to
   its platform in `CATALOG.txt` if it passes.
2. The remaining parts of item G of the 2026-08-31 handoff.

# Changelog

All notable changes to the public catalog site are recorded here.

## [Unreleased]

### Removed
- **Handoff documents** are no longer in this public repository or its history. They are
  internal work records and now stay on the owner's machine, ignored by Git. No version of
  this site changes (none exists).

### Fixed
- **Russian pages on narrow phones:** at 360px and below, the top menu stays on one row and the
  home page's "Закрытые выпуски" label is no longer cut off. English pages are unchanged. No
  version of this site changes (none exists).
- **`fetch-catalog.sh` on Windows:** the proprietary-licence check used `grep -iF`, which
  aborts in the GNU grep 3.0 shipped with Git for Windows, so a closed-source application
  showed "Not stated" instead of "Proprietary" and its test failed. It now uses `grep -qi`
  with the same phrase. No version changes (none exists).

### Added
- **The whole site in Russian:** the home, category, tool, download, About and privacy pages
  join the APK Finder pages, each with the EN | RU switch. Russian text is in the new
  `build-ru.sh`; the page templates are shared, so versions and tables cannot differ. The
  Russian privacy policy translates the English one, keeps its effective date and says that
  the English text applies if the two differ. The Russian
  APK Finder product page now uses the standard tool layout with its approved text. English
  text is unchanged. No version of this site changes (none exists).
- **Bing Webmaster Tools:** the ownership file Bing issued, `BingSiteAuth.xml`, is at the site
  root. No version of this site changes (none exists).
- **Yandex Webmaster:** the ownership file Yandex issued, `yandex_d1e2dc3f44ebd5b4.html`, is at
  the site root, and like Google's is not in the sitemap. No version of this site changes
  (none exists).
- **Google Search Console:** the ownership file Google issued, `google12f7084edf7d5a95.html`, is
  at the site root so the sitemap can be submitted. It is not a page of the site, so the
  sitemap does not list it. No version of this site changes (none exists).
- **Search discoverability:** every page now names its own address with a canonical link and
  Open Graph tags, and the build writes `sitemap.xml` (every page, no per-page dates) and
  `robots.txt` (allows everything, names the sitemap) from one `SITE_URL`, which a test
  checks against `CNAME`. Tool page titles now say what the tool does, for example
  "Project2Excel — Convert Microsoft Project .mpp files to Excel", from `tool_title_phrase`
  in `build.sh`; each restates the page's own description. JSON-LD structured data was
  left out: it needs an inline script block, which the site's policy forbids. No version of this site changes (none exists).

### Changed
- **Russian wording:** edited the Russian home, category, product, download, About and privacy pages
  for natural and consistent terminology, including geology, OCR, APK installation and availability
  labels. The Russian privacy text retains the English policy as authoritative and its existing
  effective date. English content and release data are unchanged. No version of this site changes
  (none exists).
- **Language switch:** translated pages have an EN | RU switch in the top bar, in place of a
  text link in the page heading. It follows one list, `TRANSLATED_PAGES` in `build.sh`, so
  other pages gain it as they are translated. No version of this site changes (none exists).
- **Russian APK Finder pages:** localized the product overview and installation
  guide with reciprocal language links, self-referencing canonicals and sitemap
  entries. The official download and release documents retain their existing URLs.
  No site or application version changed.
- **APK Finder installation and compatibility guidance:** added a quick start,
  FAQ, documented test status and a dedicated linked car-head-unit installation and
  troubleshooting article, included in the generated sitemap and preview.
  The guide and the Russian pages describe 0.25.0: split packages install directly, checksums
  are always compared, and opening Updates can send APKPure some installed apps' package names.
  Both Russian titles fit the 70-character limit. No site or application version changed.
- **APK Finder search copy:** its page and download page now target Android car head units
  without Google Play Services, with a prominent download link when a build is published and
  SoftwareApplication microdata, which needs no script. Every page also names a social
  preview image. No site or application version changed.
- The 2026-11-30 handoff records the Markdown Renderer 2.x work: two items closed, and
  open items for macOS, its stale README lines and the privacy section's basis.
  Maintenance only; no version changed.
- **APK Finder 0.25.0:** the catalog and download page moved from 0.24.1. The privacy policy
  (effective 31 December 2026) now says that all three app repositories are on at first install,
  that opening Updates sends APKPure the package names of apps the other two do not cover, and
  that the app asks GitHub about its own updates only on request. The tool page no longer says
  that nothing is transmitted or that every file is verified against a published hash; neither
  held for APKPure. It also covers app updates, self-update and split-APK installs.
- **Catalog refreshed with it:** Project2Excel 1.1.25 → 1.1.37, Excel2Project 0.9.36 → 0.9.53,
  PDF Classifier 1.2.3 → 1.2.16, Scientific OCR Bench 0.4.529 → 0.4.607, Geocrawler 2.20.29 →
  2.20.39. Only version numbers moved; page text was not re-checked against these releases.
  No version of this site changes (none exists).
- **Catalog refreshed:** Scientific OCR Bench 0.4.526 → 0.4.529, read from the repository's
  version file (it has no release). The page text was checked against the four commits since
  0.4.526: they add formula-scoring tools, tests and design notes for the project's own
  benchmark and move no existing figure, and the page makes no claim about them, so only the
  version number changed. No version of this site changes (none exists).
- **Markdown Renderer page checked against 2.1.2** (2.1.1 was never released): the page no
  longer says the app has formatting buttons, which 2.1.2 removed, and describes the Source
  and Split views and the Save button instead. The "What's new" box gains a line for the
  2.1.2 interface changes. "Updated" date set to 10 December 2026. No version of this site
  changes (none exists).
- **Catalog refreshed again:** Project2Excel 1.1.21 → 1.1.25, Excel2Project 0.9.30 → 0.9.36,
  Markdown Renderer 2.1.0 → 2.1.2, Scientific OCR Bench 0.4.524 → 0.4.526; "Updated" date set
  to 9 December 2026. Only version numbers moved; page text was not re-checked against these
  releases. No version of this site changes (none exists).
- **Catalog refreshed:** Project2Excel 1.1.20 → 1.1.21, Excel2Project 0.9.28 → 0.9.30,
  Markdown Renderer 1.9.6 → 2.1.0, Scientific OCR Bench 0.4.508 → 0.4.524, Geocrawler
  2.20.23 → 2.20.29; "Updated" date set to 8 December 2026. No version of this site changes
  (none exists).
- **Markdown Renderer page rewritten for 2.x**, checked against the 2.1.0 source, user
  guide and release notes: tabs, the folder sidebar, diagrams, Word and PDF export, and
  cleanup that changes only faulty lines replace the table render modes, the re-layout pass
  and the "native menu" notes that 2.0 removed or superseded. Platform now Windows only:
  no 2.x release has a macOS build, and each says macOS is untested.
- **Privacy policy:** Markdown Renderer is no longer listed as fully offline. Since 2.0 it
  downloads the Mermaid diagram library from `cdn.jsdelivr.net` once, after asking; it now
  has its own section, eight applications are counted as contacting a network, and the
  policy's effective date moves to 8 December 2026.
- **Catalog refreshed:** Scientific OCR Bench 0.4.506 → 0.4.508, Geocrawler 2.20.12 →
  2.20.23, Cassandra Risking 0.8.15 → 0.8.23; "Updated" date set to 2 December 2026. No
  version of this site changes (none exists).

### Added
- **A ninth `CATALOG.txt` column may name a version file** (`@path`), read from the
  project's default branch on each fetch, winning over releases and tags and marked "no
  published release". Scientific OCR Bench and Cassandra Risking use it, because their
  releases lag or do not exist.
- **WebP copies of the home-page crown**, about a third of the size, with the PNGs as the
  fallback.
- `AGENTS.md` records this repository's facts, commands and rules in place of the unfilled
  template, and a handoff records the 2026-11-30 open-items check.
- **Excel2Project 0.9.22 is listed** as a private release, with a tool page, release box,
  privacy entry and entries in the issue and discussion forms.
- **A Content-Security-Policy on every page**, as a `<meta>` tag since GitHub Pages cannot
  send headers. Styles, fonts, images and scripts may come only from the site itself, and no
  inline script or style is allowed; the pre-paint theme snippet moved from an inline block
  into `theme-init.js` for that reason. Verified in Edge over HTTP on all 16 checked pages:
  no violations, and the stored theme still applied before paint.
- **An optional ninth `CATALOG.txt` column, `version`,** for a project that publishes neither
  a release nor a tag. It is used only when nothing can be fetched, and the tool page marks it
  "no published release". PDF Processor for Embeddings (1.57.20, from its `app_version.py`)
  and Bakmil Metro Schedule (0.6.1, from its changelog) use it; vCard Cleaner has no version
  anywhere and still shows "—". `fetch-catalog.sh` warns when a project with an authored
  version starts publishing one, so the column can be cleared.
- `tests/build.test.sh`: offline tests for the version fallback and for the page-head
  contract (CSP on every page, no third-party font, no inline script, section labels as
  headings). Six of its ten checks fail against the previous `build.sh`.
- **Downloads.** `downloads.html` lists the newest public release of each catalogued tool
  that has one, every file with its size, SHA-256 and a direct download, and each tool gets a
  `download-<slug>.html` with its files, release notes, README and user guide. Builds for the
  public live in the public repository `rcshou/bbst-downloads`, tagged `<slug>-v<version>`,
  because the application repositories are private and GitHub answers 404 to visitors.
  `fetch-downloads.sh` reads that repository into `downloads-cache.tsv` and `downloads-docs/`,
  and refuses to replace them when the repository is private, a release lacks its files,
  README, user guide or notes, a URL points elsewhere, or a file cannot be downloaded
  anonymously. `build.sh --refresh` runs it. A Downloads link joins the top navigation, and a
  tool with a published build gets a Download button pointing at its page. Offline tests:
  `tests/fetch-downloads.test.sh`.
- **APK Finder 0.21.5 is the first public download**, and APK Finder is now listed as
  released. Its privacy section (verified against the v0.21.4 source on 2026-09-15) names the
  repositories it contacts, which are on by default, and that APKPure searches send search
  terms to apkpure.com.
- **Six apps join the catalog:** PDF Processor for Embeddings (`pdf-processor`) and vCard
  Cleaner (`vcard-cleaner`) under Business, and Find Similar Photos (`find-similar-photos`),
  Photo Statistics (`photo-statistics`), Check Capture Year vs Folder (`capture-year-check`)
  and Face Assistant (`face-assistant`) under Lightroom. Each page was written from the
  repository's source, and each states its platform limits and, where they apply, the
  licensing terms of bundled components or separately downloaded models: the GPL x265 codec
  in Find Similar Photos and Photo Statistics, the Chandra OCR 2 model licence, and Face
  Assistant's optional non-commercial backend.
- The privacy policy covers the new apps. PDF Processor for Embeddings is the sixth that
  contacts a network (setup downloads, and page images sent to the OCR server you configure),
  and Face Assistant's locally stored face embeddings are described as biometric data. The
  effective date moves to 16 September 2026.
- The home page crown is the lettered "Bluebonnet Studios" arch, in a light and a dark copy
  that follow the theme.
- `tests/fetch-catalog.test.sh`, offline tests for how `fetch-catalog.sh` derives versions.
- **APK Finder** joins the catalog — a Google-independent Android app for finding, checking
  and installing APKs on devices with no Play Services, built for Chinese-market car head
  units and equally at home on degoogled phones and custom ROMs. It has no published release
  yet, so it is listed as a private release and shows no version until one is tagged.
- **A subtitle on every tool page**, under the name, saying what the tool does for a reader
  who has only ever seen its name. Names and slugs stay pinned; the subtitle carries the
  explanation.
- **A latest-release box** beside the At a glance panel on the five tools whose projects keep
  user-facing release notes, written in the reader's terms rather than the maintainer's. The
  two boxes travel with the panel as one sticky unit.
- `check_copy` now warns when a category has no `cat_pitch` or `cat_head`. Category copy is
  keyed by the escaped category name, so renaming a category to one containing `&` silently
  produced a blank panel and an empty page heading until this check existed.
- **`privacy.html`** — a privacy policy covering every listed application and this site,
  published because the Microsoft Store listing for Project2Excel needs one at a public URL.
  It carries a per-application table of network use rather than a blanket claim, since four
  of the ten applications do contact a network: PDF Classifier and Geocrawler check for
  updates, SEG-Y Coordinate Security can draw opt-in map tiles, and Location Caption
  Assistant sends photo coordinates to OpenStreetMap. The Project2Excel section is anchored
  at `#project2excel` and is adapted from that project's own `docs/PRIVACY.md`.
  Every claim was verified against the application sources on 2026-08-30.
- The site's own third-party requests are disclosed: Google Fonts, GitHub Pages hosting, and
  the `bbst-theme` value kept in the reader's browser storage.
- Privacy is linked from the footer of every page.
- **Page art**: one ornament on each of the seventeen pages, drawn from the four Arts and
  Crafts bluebonnet illustrations in `assets/`. Placed by shape — the wide arch crowns the
  home page head, the wide garland closes About and two category pages as a tailpiece, and
  the two tall stems run down the aside column of the ten tool pages.
- All ornaments are decorative: empty `alt`, `aria-hidden="true"`, lazy-loaded except the
  above-the-fold crown, and hidden below 1000px where the aside column disappears. All four
  assets are RGBA, so one file serves both themes.
- `make-demo.sh` now inlines the ornaments as data URIs on four CSS classes, so the packed
  single-file preview shows the art that relative paths cannot resolve at one URL.
- **Contact routes**: `dev@bbst.us` for release requests and anything private, GitHub
  Discussions Q&A for questions answered in the open, GitHub Issues for catalog corrections
  and defects. All three appear in the access section on the home page; email and Discussions
  also sit in the footer of every page.
- Each tool page carries an "Ask about <tool>" link that opens a discussion with the title
  prefilled, plus the email address, in its at-a-glance panel.
- `.github/ISSUE_TEMPLATE/config.yml` disables blank issues and routes questions to
  Discussions and release requests to email; `catalog-correction.yml` and `tool-defect.yml`
  are issue forms; `DISCUSSION_TEMPLATE/q-a.yml` is the question form. Tool dropdowns list
  the ten published tools and were cross-checked against the catalog data.
- **Repainted in the real bluebonnet palette**, taken from photographs of the flower rather
  than approximated: royal-cobalt petals as the accent, the pale banner spot and unopened
  buds as the light ground, the near-black blue of the deepest petals as ink, vivid grass
  green, yellow-green bud, and the magenta a banner spot turns after pollination.
- Status colours now follow the flower's life cycle: grass for available, bud yellow for
  not yet open, pollinated magenta for private release, no colour for not started. Private
  release previously shared the neutral grey of "In development" and was hard to tell apart.
- The brand mark gained its banner spot — a cobalt petal with a pale centre on a grass stem.
- Every foreground/background pair in both themes was checked against WCAG AA contrast.
  The check missed `--dimmer`, which sat at 2.96:1 in the light theme; see the correction
  under Fixed above. With that token raised, the narrowest pair is 4.75:1.
- **Light theme**, and a theme toggle in the top bar. Both themes are defined at token level
  only, so no component carries a colour literal.
- Theme handling in `theme.js`, with a small inline snippet in each page head that applies
  the stored choice before first paint. No stored value means "follow the operating system",
  which is the default; a blocked `localStorage` degrades to per-view only.
- **Ten tool pages**, one per application, each with a long-form description, an
  "instead of" section explaining what the tool is an alternative to, and an at-a-glance
  panel carrying version, status, platform, licence, copyright holder and category.
- **`about.html`** — how the tools are built, the shared update mechanism, licensing, and
  where the studio name comes from.
- `build.sh`, which generates all seventeen pages from one shared shell and the catalog
  data, so the roster, rail counts and category pages cannot drift apart.
- `make-demo.sh`, which packs the whole site into one navigable HTML file for preview, with
  per-page id namespacing and a small in-page router so every link works.

### Changed
- **Cassandra Risking now lists 0.8.15** (was 0.4.3) **and a Proprietary licence** (was
  "Not stated"). Its page no longer offers an evidence-native workflow, which the
  application now keeps only for old scenarios, and its descriptions of the prospect
  roll-up, the DHI update and local storage match the current user guide.
- **Scientific OCR Bench now lists 0.4.506** (was the hand-typed 0.4.494).
- The tool pages' "Updated" date is 2026-11-30, and repeated headings in this section are
  merged. The site has no versioned artifact, so no version changed.
- The 2026-11-30 handoff records the Markdown Renderer licence as restored and where the
  Geocrawler README now is. Maintenance only; no version changed.
- **Scientific OCR Bench replaces PDF Processor for Embeddings**, and **VCF Duplicates
  replaces vCard Cleaner**, both listed as in development, with new page copy, privacy
  entries and form entries. VCF Duplicates lists Windows and macOS, and its page says it has
  not been run on Windows.
- **`pdf-processor.html` and `vcard-cleaner.html` are deleted**, by decision; links to them
  no longer resolve. The new pages are `ocr-bench.html` and `vcf-duplicates.html`.
- **Project2Excel now lists 1.1.17** (was 1.0.12). Its page copy was corrected for the
  Resources sheet layout, the installer's per-user or all-users question and the Mac
  requirements, and links to Excel2Project.
- **Excel2Project now lists 0.9.28 and macOS as well as Windows**, since its releases carry
  a Mac disk image; the page gives the Mac requirements and first-run approval, and says
  building straight into Microsoft Project is Windows only. **Project2Excel now lists
  1.1.20**, and Scientific OCR Bench's hand-kept version is 0.4.494.
- **Every Lightroom plug-in's name now ends "for Lightroom"**, on the pages, in the privacy
  policy and in the issue and discussion forms. Page addresses and the menu commands quoted
  inside Lightroom are unchanged.
- **Location Caption Assistant's landmark example is now the Eiffel Tower and Paris**, a
  widely known one.
- **Geocrawler now lists 2.20.12** (was 2.20.9), with its "What's new" box rewritten.
- **Location Caption Assistant now lists 0.3.3 and the MIT licence** (was 0.3.2, "Not
  stated"), after its repository's licence file was corrected.
- The privacy policy's effective date and the tool pages' "Updated" date are 2026-11-28; the
  latter had stayed at 2026-09-16 through later refreshes. No versioned artifact changed.
- **The release box no longer names a version.** Its heading was `New in <version>`,
  where the version came from GitHub while the notes beneath it are authored here by
  hand - so the two drift apart silently the moment a release ships without this file
  being updated. PDF Classifier's 1.0.6 notes had ended up under a "New in 1.2.3"
  heading that way. The heading now reads "What's new" on every tool page, which
  claims less and therefore cannot go stale.
- **PDF Classifier now lists 1.2.3** (was 1.0.9), with release notes rewritten for its
  newest changes: the setting for how long per-scan logs are kept, and the fixed log
  view. One release is announced rather than everything since 1.0.9.
  **It stays a private release** - `private` in `CATALOG.txt`, distributed on request,
  nothing published to the downloads repository and no download link on the page.
- **APK Finder 0.22.0 replaces 0.21.5 as the public download** (released 2026-09-23), with
  its new file, checksum, release notes, README and user guide; the catalog lists 0.22.0.
- **APK Finder 0.24.1 replaces 0.22.0 as the public download** (released 2026-09-25): the
  catalog and downloads caches, the download page, and the tool page, README, user guide and
  release notes were refreshed to match.
- **Geocrawler now lists 2.20.9** (was 2.19.6; released 2026-10-16), with its "What's new" box
  rewritten for that release: safer duplicate deletion, dry-run on by default, the kept copy
  shown per group, and fewer wrongly reported duplicates. One release is announced; 2.20.8's
  installer fix is not listed. It stays `private`, so there is no download page.
- **Handoff `2026-09-16_downloads_and_lightroom_split.md` brought up to date** with the
  owner's 2026-09-17 decisions: the statuses of the new entries are confirmed, the dark-theme
  and macOS reviews are recorded, and the Windows test of Check Capture Year vs Folder is
  noted as the one open item.
- **Fonts are self-hosted** in `assets/fonts/` (Newsreader, Archivo, JetBrains Mono, all SIL
  Open Font License 1.1, licence texts alongside), so a page load no longer contacts Google.
  The privacy page no longer names Google Fonts; `make-demo.sh` inlines the fonts into the
  preview file.
- **Section labels are real `<h2>` headings**, so they appear in the document outline for
  screen-reader users. They look the same.
- **The Lightroom entries follow the split of the archived `rcshou/LIghtroom_plugins`** into
  `lr-similar-photos`, `lr-photo-stats`, `lr-datefix` and `lr-missphotos`. Restore Missing
  Photos keeps its slug and now reads its version (1.23.3) from the new repository, and its
  release box describes that version. The combined plugin's page,
  `similars-and-statistics.html`, is deleted rather than redirected, so links to it now fail.
- Business and Lightroom category introductions, home-page pitches and the About page
  describe the larger catalog. About no longer says every network feature is off until
  enabled (APK Finder's F-Droid source is on by default), and says update checks are shared
  by the applications that have them rather than by all.
- The issue and discussion tool dropdowns list all sixteen published tools.
- `make-demo.sh` includes the downloads pages.
- **The home page names the four categories instead of listing every tool.** The roster moved
  to the category pages; the home page carries a panel per category with its pitch, count and
  tool names. A flat roster of eleven was already long, and it does not get better.
- **Every tool page was rewritten as a full product page** — what it is for, what it actually
  does, and what it deliberately does not do — written from each project's own README, user
  guide and release notes rather than from its repository description.
- **`Web Apps` is now `Web & Mobile`**, holding the Bakmil PWA and APK Finder. The page stays
  `web-apps.html`, so no published link breaks.
- The home page's tool, category and private-release counts are derived rather than hardcoded.
- **The catalog is authored again, and only versions and licences are fetched.** An audit
  found the previous arrangement was circular: `setup-repo-metadata.sh` pushed each
  repository's description to GitHub, and `fetch-catalog.sh` read the same string back as
  though GitHub were upstream of it. Name, category, platform, status and summary now live
  in `CATALOG.txt`, which became tab-separated with eight columns. `fetch-catalog.sh` keeps
  only the two facts that genuinely change without anyone editing this repository — the
  latest release tag and the declared licence — and `catalog-cache.tsv` shrank to three
  columns. `build.sh` joins the two on the slug. The site rebuilt byte-identical across all
  seventeen pages, so this changed how the catalog is maintained and nothing it says.
- Retiring the round-trip also retires the contracts that only existed to serve it: the
  `"Name — summary"` em-dash description format, the `bbst-*` category, platform and status
  topics on ten remote repositories, and the derivation of status from release state.
- **Page ornaments downsampled**, taking the asset set from 6.4 MB to 1.7 MB with no
  visible change: each is now stored at twice its displayed width rather than up to
  2152px. The home page's above-the-fold crown drops from 2.1 MB to 763 KB. The pixel
  dimensions each page reserves were updated to match, so nothing shifts as it loads.
  Originals remain in git history at commit `5162067`.
- **Catalog rebuilt to the owner's list of ten apps.** Added Bakmil Metro Schedule, Location
  Caption Assistant, and the two Lightroom plugins held inside `LIghtroom_plugins`. Entries
  that are not on the published list were removed.
- **The OCR category is retired and Web Apps replaces it.** Nothing on the list is an OCR
  tool; PDF Classifier stays in Business, where it already sat. `ocr-tools.html` is deleted
  and `web-apps.html` takes its place in the rail.
- Deleted the tool pages whose apps are not on the published list, along with their page
  copy in `build.sh`. Nothing in this repository names an unpublished application.
- `CATALOG.txt` gained a third field, a subpath, so one repository can supply several apps.
  For those entries name and version come from the plugin's `Info.lua` and the summary from
  its `README.md`.
- **The catalog is no longer hand-maintained metadata.** `CATALOG.txt` now holds one line
  per app — `owner/repo` plus a pinned URL slug — and nothing that goes stale. Display name,
  summary, category, platform, version, status and licence are read from the repository on
  GitHub by `fetch-catalog.sh` into `catalog-cache.tsv`, which `build.sh` reads. A version
  bump or a reworded summary now reaches the site by re-running the fetch.
- The slug stays pinned in `CATALOG.txt` rather than derived, because it becomes
  `<slug>.html` and a reworded description must never rename a published page.
- `tool_license` now reads the catalog rather than duplicating a case statement.
- Added `setup-repo-metadata.sh`, a one-time script that sets each repository's description
  and topics on GitHub, so the catalog can be populated from the repositories themselves.
- **Softened the visual treatment from technical to editorial, with the layout untouched.**
  Newsreader (serif) now carries headings, ledes, section labels and the studio name;
  Archivo runs the interface; JetBrains Mono is reserved for tabular data and appears in
  six rules rather than throughout. Letter-spaced uppercase mono labels — the main source of
  the instrument-panel rigidity — are gone in favour of serif italic in sentence case.
- Chips and buttons are now pills in sentence case; panels, cards and the aside carry a 7px
  radius; hairlines are a step lighter, shadows softer and wider, transitions slower.
- Grid, rail width, table columns, section spacing and every breakpoint are unchanged.
- Catalog expanded from 8 placeholder entries to **12 real tools** across the four
  categories, with descriptions, versions, platforms and licences taken from each
  application's own repository rather than invented.
- Category pages now link each tool to its own page and show licence in the fact strip.
- On a tool page the rail highlights its category with a class rather than
  `aria-current="page"` — the category page is related, not the page being viewed.

### Fixed
- **A repository whose licence file declares it proprietary kept the previous cached
  licence**, because GitHub reports it only as unidentified. `fetch-catalog.sh` now reads the
  file and records "Proprietary".
- **The Geocrawler page said it deletes nothing.** It can delete duplicate and temporary
  files; the page now says so, with the safeguards its 2.20.12 user guide describes.
- **The privacy policy counted six applications that contact a network** while its table
  showed seven. It now says seven and has a section for Bakmil Metro Schedule.
- **Cassandra Risking's summary** no longer calls it "New".
- **The APK Finder page claimed it says what you would lose.** It says whether features may
  stop working and names the Google services found with their likely effect, not what will
  fail; the page now says that. It also no longer says requested permissions are checked for
  compatibility.
- **An app sharing a repository could be listed with the other app's version.**
  `fetch-catalog.sh` took the repository's "latest" release and stripped whatever product
  prefix it had. A row now reads the highest release tagged with its own slug, and never takes
  a "latest" release named for another catalogued app. Three new checks in
  `tests/fetch-catalog.test.sh`, two of which fail against the previous script.
- **Neither `bash build.sh --refresh` nor the catalog tests could run on macOS.**
  `fetch-downloads.sh` called `sed -i -E`: GNU sed reads a bare `-i` as "no backup", but BSD
  sed always takes the suffix from the next argument, so it swallowed `-E`, ran without
  extended regular expressions, and every capture group failed with `\1 not defined in the
  RE`. The downloads fetch then failed and the build refused to publish from a stale cache —
  correctly — which left the whole site unbuildable on a Mac. Both calls now write to a
  sibling file and rename, which behaves the same on either sed. Separately, the `gh` stub in
  `tests/fetch-catalog.test.sh` used GNU-only `base64 -w0`, so the "plugin version from
  Info.lua" check failed on macOS; it now folds the newlines out instead. All three suites
  pass on macOS: catalog 10, build 10, downloads all.
- **Location Caption Assistant was stuck at 0.1.10.** Its `CATALOG.txt` row had no `subpath`,
  so `fetch-catalog.sh` looked for a release or tag, found neither, and kept the last cached
  value. With `LocationCaptionAssistant.lrplugin` in the column its version comes from the
  plug-in's own `Info.lua`, the way the other Lightroom entries work, and the page now reads
  0.3.1. The other Lightroom pages changed only because each carries the category roster.
- **The header overflowed at 320px** (WCAG 1.4.10, reflow), and the theme toggle was squeezed
  to 17px wide at phone widths, below the 24px minimum target size. At 640px and below the
  navigation now takes its own full-width row under the brand and the toggle, and the toggle
  keeps 30×30px. Measured in Edge on 16 pages at 320px, 390px and 1280px: no horizontal
  overflow at any of them.
- **Project2Excel showed its version as `project2excel-v1.0.12`.** `fetch-catalog.sh`
  removed only a bare leading `v` from a release tag; it now also removes a `<product>-v`
  prefix, where a digit follows.
- **`build.sh` would stop silently** whenever the last catalogued tool had no public download:
  the loop collecting downloads ended on a false test, and `set -e` exited on the failed
  substitution. It went unnoticed while the last tool happened to have one.
- **The site no longer describes itself as desktop-only.** The home page led with "Desktop
  tools that do one job properly", and the About page claimed "every application in this
  catalog is a native desktop program — ... two as Lightroom plugins". Neither was true: of
  eleven applications, six are desktop, three are Lightroom Classic plugins, one is a web app
  and one is an Android app. The headline is now "One job each, wherever the work happens",
  and About states the actual split — five PySide6 applications and one Tauri, plus three
  plugins, a web app and an Android app. The framework attributions were verified by code
  search rather than assumed.
- **A version tagged without a GitHub Release is no longer invisible.** `fetch-catalog.sh`
  read only `releases/latest`, which returns 404 for a bare tag, so APK Finder — a production
  application tagged `v0.20.3` — was published with no version at all, and Markdown Renderer
  showed the right version only because the cache happened to hold it. The fetch now falls
  back to the highest version-shaped tag and says so. Prefixed tags such as
  `twoplugins-v1.8.1` are ignored, since they version one app inside a shared repository.
- **Catalog values are HTML-escaped** as they enter the build. Previously every field was
  interpolated raw, so a description containing `&` or `<` produced invalid markup, and
  markup in a name or summary was emitted intact into `<title>`, `<h1>` and the roster —
  verified by rebuilding with a deliberately malformed catalog row.
- **A pipe character in a summary no longer truncates it.** The build re-packed the
  tab-separated cache into pipe-delimited records, so a summary reading "Import | export"
  published as "Import", silently. The build now reads tab-separated throughout.
- `build.sh` refuses a slug containing anything but lowercase letters, digits and hyphens,
  since a slug becomes both a filename and a URL.
- **`--dimmer` now clears WCAG AA in both themes.** It was `#868CA4` on the light ground —
  2.96:1, below even the large-text floor — and `#6D7699` on dark panels at 3.87:1, while
  carrying the 11–13px metadata labels: the rail counts, the mobile roster's column labels,
  and the aside's Version, Status, Platform, Category and License rows. Now `#646A82` and
  `#828BAD`, measuring 4.75:1 and 5.14:1. The README's claim that every pair cleared AA was
  wrong until this change.
- **`make-demo.sh` runs on macOS.** `base64 -w0 <file>` is GNU syntax that BSD base64
  rejects, so the script aborted at the first ornament, exited 64, and left a stylesheet-only
  file containing no pages at all.
- `make-demo.sh` derives its page list from `CATALOG.txt` instead of a hardcoded list that
  had fallen a page behind, and its badge counts the pages it packed rather than asserting
  a number. It packed 16 of 17 pages, omitted `privacy.html`, and claimed 18.
- The build's success line names `privacy.html` and reports the file count. Omitting it is
  how the README came to describe a sixteen-page site that has seventeen pages.

### Removed
- `setup-repo-metadata.sh`. Its purpose was to write the descriptions and topics that
  `fetch-catalog.sh` read; nothing reads them now. Recoverable from git history if the
  topics turn out to be worth maintaining for GitHub discoverability.

### Notes
- Catalog metadata is read from each application's own repository. Where a repository has not
  yet declared a description, topics or a release, the catalog shows the conservative value:
  no version, "Not stated" for an undeclared licence, and "In development" for an application
  with no published release.
- Statuses reflect what is actually available rather than how finished the work is. "Private
  release" means built, versioned and in use, distributed on request rather than published.
- Location Caption Assistant is listed as Beta because its own documentation states the
  Lightroom-facing code has not yet been exercised inside Lightroom. Its page says so plainly.

## [0.1.0]
- Scaffold initial GitHub Pages catalog site for Bluebonnet Studios software projects.

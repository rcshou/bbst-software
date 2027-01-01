# bbst-software

Bluebonnet Studios software development site — the public GitHub Pages catalog at
[dev.bbst.us](https://dev.bbst.us).

## What this repository is

A static catalog of Bluebonnet Studios software. It describes each tool and publishes its
release metadata; it does not host binaries. Actual builds stay in private repositories and
are distributed through their own channels. Builds released to the public are published to
a separate public repository, `rcshou/bbst-downloads`, and listed on `downloads.html` — see
[Downloads](#downloads).

## Structure

| File | Purpose |
| --- | --- |
| `index.html` | Category panels and the access and status legend — the full roster lives on the category pages |
| `about.html` | How the tools are built, releases, licensing |
| `privacy.html` | Privacy policy, published for the Microsoft Store listing |
| `business-tools.html`, `web-apps.html`, `lightroom-plugins.html`, `geoscience-tools.html` | Category pages, each carrying its category's roster |
| `<slug>.html` | One page per app listed in `CATALOG.txt` |
| `downloads.html` | Published builds, with each file's SHA-256 |
| `download-<slug>.html` | One download page per tool with a published release |
| `apk-finder-install-guide.html` | Practical installation guide, generated when APK Finder is listed |
| `styles.css` | Single stylesheet shared by every page |
| `theme-init.js` | Applies the stored theme before first paint, from each page's head |
| `theme.js` | Theme toggle wiring |
| `CATALOG.txt` | The catalog: what is listed, and what the site says about it. Authored |
| `fetch-catalog.sh` | Refreshes versions and licences from GitHub |
| `catalog-cache.tsv` | Fetched versions and licences, generated |
| `fetch-downloads.sh` | Pulls public releases from `rcshou/bbst-downloads` into the downloads cache |
| `downloads-cache.tsv` | Fetched download files, generated |
| `downloads-docs/` | Each listed release's notes, README and user guide, rendered to HTML, generated |
| `build.sh` | Generates every page from the catalog, the cache and the downloads cache |
| `sitemap.xml`, `robots.txt` | Generated public URL inventory and crawler sitemap reference |
| `tests/` | Offline tests for both fetch scripts and the build |
| `CNAME` | Custom domain for GitHub Pages |
| `.github/ISSUE_TEMPLATE/` | Issue routing config and two issue forms |
| `.github/DISCUSSION_TEMPLATE/` | Q&A discussion form |
| `assets/` | Page ornaments, one per page, and the self-hosted fonts in `assets/fonts/` |
| `make-demo.sh` | Packs the site into one navigable preview file |
| `docs/handoff/` | Work-state records: what is open, unverified, or waiting on a decision |

## The catalog: what gets listed

`CATALOG.txt` is the catalog. It decides what the site lists **and what the site says about
it** — one tab-separated line per app:

```
slug   repo   subpath   name   category   platform   status   summary   [version]
```

Everything in it is authored and reviewed. Only two facts about an app change upstream
without anyone editing this repository — its **latest release version** and its **declared
licence** — and those are the only two things `fetch-catalog.sh` pulls from GitHub, into
`catalog-cache.tsv`. `build.sh` joins the two on the slug.

```bash
bash fetch-catalog.sh    # refresh versions and licences from GitHub
bash fetch-downloads.sh  # refresh the public downloads
bash build.sh            # regenerate the site
bash build.sh --refresh  # all three
```

### Where each field comes from

| Field | Source |
| --- | --- |
| Display name, subtitle, category, platform, status, summary | `CATALOG.txt` and `tool_subtitle` in `build.sh` |
| Lede, body copy, meta description, release box | `tool_lede`, `tool_prose`, `tool_meta_desc`, `tool_release_notes` in `build.sh`, keyed by slug |
| Version | where the ninth column of `CATALOG.txt` is `@path`, the `__version__` in that file on the repository's default branch, marked "no published release" on the tool page. Otherwise the highest published release tagged `<slug>-v<version>`, if the repository has one; otherwise the latest GitHub release (never one named for another catalogued app), with a leading `v` or a `<product>-v` prefix removed; failing that, the highest version-shaped git tag; failing that, the last cached value. A Lightroom plugin row takes it from `Info.lua` instead. When nothing can be fetched, a number typed in the ninth column is used, and the tool page marks it "no published release" |
| Licence | `license.spdx_id` on GitHub. Where GitHub cannot identify the file (`NOASSERTION`), "Proprietary" if it says "All rights reserved" and that the software is proprietary, otherwise the last cached value; a repo with no LICENSE shows "Not stated" |

One repository can publish two apps — Project2Excel and Excel2Project share one — so each
tags its releases with its own slug, and a row reads only its own.

A tag pushed without a GitHub Release still identifies a version, and the releases API
returns 404 for it — so `fetch-catalog.sh` falls back to the repository's tags and takes the
highest bare `v1.2.3` tag, warning as it does so. Prefixed tags such as `twoplugins-v1.8.1`
are ignored: they version one app inside a shared repository, not the repository itself.

The optional **ninth column** covers a project whose releases cannot supply the version.
`@path/to/version.py` names the project's own version file: it is read on every fetch and wins
over releases and tags, which is what a project whose releases lag its version needs. If the
file cannot be read, the last cached version is kept and the fetch warns.

A plain number there is a hand-kept version for a project that publishes neither a release nor
a tag. It is a value that can go stale, so it is used only when nothing was fetched, and
`fetch-catalog.sh` warns once a release or tag appears so the column can be cleared. Take it
from the project's own version source, not from memory.

Status is set deliberately rather than inferred. GitHub has no way to express "built and
versioned, handed out on request", which is what most of this catalog is, so nothing can
derive it — and a status that silently flipped because a draft release was published would
be worse than one that is simply stated.

The **slug is pinned in `CATALOG.txt`** rather than derived, because it becomes `<slug>.html`
and every existing link depends on it. A reworded name must never rename a page. `build.sh`
refuses a slug containing anything but lowercase letters, digits and hyphens.

Catalog values are HTML-escaped once, as they enter the build, so an ampersand or an angle
bracket in a name or summary reaches the page as text rather than as markup.

### Lightroom plugins

The `subpath` column names a Lightroom plugin's `.lrplugin` folder:

```
find-similar-photos      rcshou/lr-similar-photos   SimilarPhotos.lrplugin   …
restore-missing-photos   rcshou/lr-missphotos       MissPhotos.lrplugin      …
```

A subpath entry takes its version from that folder's `Info.lua` (`major`, `minor`,
`revision`) rather than from a repository release tag: plugins are versioned there, and a
repository holding several could not version them with one tag. Everything else comes from
`CATALOG.txt` like any other row.

`catalog-cache.tsv` is the fetched result — three columns, `slug`, `version`, `license` —
committed so the site can be rebuilt offline and so a diff shows exactly what moved upstream
when a release lands. Do not edit it by hand.

## Editing the site

**Do not hand-edit the generated HTML.** Every page is produced by `build.sh`, so
the roster, the rail counts, the category pages and the tool pages cannot drift apart.

To **add an app**: add one tab-separated line to `CATALOG.txt`, write its `tool_lede`,
`tool_meta_desc` and `tool_prose` in `build.sh`, then `bash build.sh --refresh`.

To **change a name, summary, platform, category or status**: edit that field in
`CATALOG.txt` and run `bash build.sh`. These are the site's own words about a tool, so they
are decided here and nowhere else.

To **pick up a new release**: `bash build.sh --refresh`. The version and licence come from
GitHub, and the public downloads from `rcshou/bbst-downloads`; nothing else in the row is
touched. Check the `catalog-cache.tsv` diff before
committing — it is small by design, so a surprise in it is worth reading.

To **stop listing an app**: remove its line from `CATALOG.txt` and note why in the section
at the bottom of that file. Its `<slug>.html` is left behind; delete it deliberately, since
removing a published page breaks any link to it.

Counts, navigation and cross-links follow the catalog automatically.

### Search discovery

Every generated page has an absolute canonical URL and matching Open Graph title,
description and URL. The home canonical is `https://dev.bbst.us/`; all existing
`.html` paths stay unchanged. The build uses the same URL function for its generated
`sitemap.xml`, including only the fixed public pages, catalogued categories and tools,
current public download pages, and generated installation guides for listed tools. It does not crawl the working directory or list
cached documentation, unlisted apps, orphan pages or private repository URLs.
`robots.txt` points to the sitemap. Do not edit either generated file by hand.

APK Finder uses a search-oriented product and download title, and its product page
includes Schema.org SoftwareApplication microdata. Its prominent download link
is shown only if a public build exists. Version metadata is emitted only when the
catalog and the published download agree. No price or rating is inferred, and the
strict content security policy is unchanged. Social previews use the existing studio wordmark.
App-specific preview images require genuine approved screenshots. Search indexing and enhanced search
appearance depend on search engines and are not guaranteed.

The APK Finder product page also contains a quick-start guide, FAQ and a
release-specific compatibility record. Its linked installation article covers head
unit requirements, Android permission prompts, search, inspection, installation
and troubleshooting. It is generated and included in the sitemap and single-file
preview only when APK Finder appears in the catalog; download links appear only
when a public build is available. Test records explicitly distinguish published
release evidence from untested devices. Update those records against genuine
test evidence rather than inferring brand or model compatibility.

Russian equivalents are generated at `apk-finder-ru.html` and
`apk-finder-install-guide-ru.html` only while APK Finder is catalogued.
Both English/Russian pairs use their own canonical, reciprocal `hreflang`
links (en, ru and x-default pointing to English), and visible language links.
The sitemap and single-file preview include both translations. Maintain the
Russian product and guide copy alongside their English equivalents in
`build.sh`; match test status and limitations, and do not imply the app itself
has a Russian interface. All languages use the same cache-derived official
download page and original release documents, with no automatic redirect.

After approved deployment, the sitemap can be submitted through Google Search
Console, Bing Webmaster Tools and Yandex Webmaster. Never add private repository
data to public metadata.

## Downloads

The application repositories are private, and GitHub answers 404 to anyone not signed in
with access to them, so their release files cannot be linked from this site. A build meant
for the public is published a second time, to the public repository `rcshou/bbst-downloads`,
and `downloads.html` lists it. Nothing else is offered for download.

### Publishing a build

1. In `rcshou/bbst-downloads`, create a release **as a draft**, tagged `<slug>-v<version>`
   with the slug exactly as pinned in `CATALOG.txt` — `project2excel-v1.0.2`,
   `restore-missing-photos-v1.22.0`. Every app shares the repository, so the tag prefix is
   the only thing that says which product a file belongs to.
2. Upload the files, plus **`README.md`** and **`USER_GUIDE.md`**, both written for the
   people downloading rather than for developers. Write the **release notes** in the release
   description, not the engineering changelog. All three are required.
3. Publish the release. Drafts are ignored, so no visitor sees a release before its files.
4. `bash build.sh --refresh`, review the diff of `downloads-cache.tsv` and `downloads-docs/`,
   and commit.

A tool appears on the downloads page once it has a published release there, and gets its
own `download-<slug>.html` with the files, checksums, release notes, README and user guide.
Its **Download** buttons on the roster and its tool page point at that page. The site never
links to the GitHub release page, which always adds source-code archives and shows the tag.
The two documents are Markdown rendered by GitHub's renderer at fetch time; links in them
must be absolute or `#anchors`, and images are not supported. A stable release is preferred
over a newer prerelease; a tool with only prereleases lists its newest, marked as one.

### What the fetch checks

`fetch-downloads.sh` writes `downloads-cache.tsv` and refuses to replace it — leaving the
previous one in place — when:

- the downloads repository does not exist, cannot be reached, or is **private**;
- a tool's newest published release has no files, no `README.md`, no `USER_GUIDE.md`, or
  empty release notes;
- a document contains an image or a relative link, or cannot be downloaded anonymously;
- a file's download URL points outside the downloads repository, or its version or size
  is malformed;
- any file **cannot be fetched anonymously**. Each is requested without credentials, the way
  a visitor would, because GitHub listing a file is not proof anyone can download it.

It warns, without failing, about a tag that names no catalogued slug (it is left out), a
download whose version differs from the catalog's, a tool catalogued as `private` or `dev`
that now has a public download (update its status in `CATALOG.txt`), and a file with no SHA-256 from
GitHub (the page shows "Not provided").

The repository can be overridden with `DOWNLOADS_REPO=owner/name`. Tests run offline:

```bash
bash tests/fetch-downloads.test.sh
bash tests/fetch-catalog.test.sh
bash tests/build.test.sh
```

## Design

The site uses the "Instrument Panel" direction: a technical shell, a persistent category
rail, and the catalog rendered as a dense roster table rather than a card grid, so the list
stays readable as it grows.

The **home page names the four categories rather than listing every tool.** Each panel
carries the category's pitch, its count and its tool names, and links to the category page
where that roster lives. Category copy is `cat_pitch` (the panel line) and `cat_head` (the
category page's heading, intro and meta description), both in `build.sh` and both keyed by
the category name **as it appears after HTML escaping** — so the key for `Web & Mobile` is
`Web &amp; Mobile`. A pattern that spells the unescaped name matches nothing and yields a
blank panel and an empty heading; `check_copy` warns when that happens.

Each tool page carries a **subtitle** (`tool_subtitle`) under its name, and where the
project keeps user-facing release notes, a **release box** (`tool_release_notes`) beside
the At a glance panel. Both are optional — a tool without them simply renders neither.

The palette is taken from *Lupinus texensis* itself:

| Token | Colour | Taken from |
| --- | --- | --- |
| `--blue` | `#1E3FB8` / `#6E8CFF` | the royal-cobalt petal — the single accent |
| `--bg`, `--panel` | `#F3F2E7`, `#FCFBF4` | the pale banner spot and unopened buds |
| `--ink` | `#10163A` | the near-black blue in the deepest petals |
| `--grass` | `#2A6E22` / `#6FCC4E` | the grass it grows in — available, positive |
| `--bud` | `#7A5C00` / `#DFC24A` | the yellow-green raceme tip that has not opened |
| `--banner` | `#B0246E` / `#F06BA8` | the magenta a banner spot turns after pollination |

The status colours follow the flower's own life cycle: grass for what is available, bud
yellow for what has not opened, pollinated magenta for what is handed out on request, and
no colour at all for what has not started.

Both themes are defined purely as tokens at the top of `styles.css`; no component below the
token blocks references a colour literal, so a palette change is a token edit.

| Face | Role |
| --- | --- |
| Newsreader (serif) | headings, ledes, section labels, the studio name — the voice |
| Archivo (sans) | interface text, navigation, table headers, chips, buttons |
| JetBrains Mono | data that lines up in a column: versions, platforms, counts |

Mono is notation, not decoration. It appears in exactly six rules, all of them
tabular values. Section labels and small headings are set in serif italic rather than
letter-spaced uppercase mono, which is what previously gave the site its instrument-panel
rigidity. Chips and buttons are pills in sentence case; panels, cards and the aside carry a
7px radius; hairlines are a step lighter and transitions a step slower.

The layout is unchanged: same grid, same rail width, same table columns, same spacing scale.

Every foreground/background pair was measured against WCAG AA on 2026-08-31 and clears it
on both themes for normal text. The narrowest margin is `--dimmer`, which carries the small
metadata labels: 4.75:1 on the light ground, 5.14:1 on the dark panel. `--dimmer` previously
sat at 2.96:1 in the light theme, below even the large-text floor, and the claim that the
palette cleared AA was wrong until it was corrected.

The theme follows the operating system until the reader presses the toggle, after which the
choice is remembered in `localStorage` under `bbst-theme`.

The **fonts are self-hosted** in `assets/fonts/`, with their licences and provenance in that
folder's README, so a page load contacts no third party.

Every page carries a **Content-Security-Policy** in a `<meta>` tag (GitHub Pages cannot send
headers): the stylesheet, fonts, images and scripts must all come from the site itself, and
no inline script or style is allowed. That is why the pre-paint theme snippet is
`theme-init.js` rather than an inline `<script>`. The policy is `CSP` near the top of
`build.sh`; anything new that loads from elsewhere, or any inline `style=`, has to be
allowed there first, or the browser blocks it.

On **narrow screens** (640px and below) the navigation moves to a full-width row under the
brand and the theme toggle, so nothing is pushed past the edge of a 320px screen (WCAG 1.4.10).
Section labels are real `<h2>` headings, so they appear in the page outline.

## Status vocabulary

| Status | Meaning |
| --- | --- |
| Released | Generally available; version number published here, and a download where one is on the downloads page |
| Beta | Feature-complete and usable, still collecting reports |
| Private release | Built, versioned and in use; distributed on request rather than published |
| In development | Being built; described so the catalog is honest, nothing to hand out yet |

## Licensing note

Tool pages state each application's licence, as declared by its repository. Copyright is
Bluebonnet Studios throughout. Tools whose repositories carry no LICENSE file currently show
"Not stated" rather than an assumed licence; the fetch picks up a LICENSE once one is added.
Where a bundled component or a separately downloaded model carries terms that restrict use or
redistribution — GPL codecs in two Lightroom plugins, the OCR model licences, a
non-commercial face-recognition backend — the tool page says so in a Licensing section.

## Page art

One ornament per page, six assets in `assets/`. Each is placed by its
shape rather than dropped in uniformly:

| Asset | Shape | Placement | Pages |
| --- | --- | --- | --- |
| `bluebonnet-header-wordmark-light.png`, `-dark.png` (and `.webp` twins) | wide arch lettered “Bluebonnet Studios” | crowns the page head | home only |
| `bluebonnet-header.png` | wide arch, opens downward | tailpiece closing the page | Business, Web & Mobile, Lightroom |
| `bluebonnet-footer.png` | wide symmetric garland | tailpiece closing the page | About, Privacy, Downloads, download pages, Geoscience |
| `bluebonnet-side-left.png` | tall stem | runs down the aside column | tool pages named in `art_file` |
| `bluebonnet-side-right.png` | tall stem | runs down the aside column | every other tool page |

All are RGBA, so they sit on either theme's ground. The plain ornaments need no per-theme
variant. The home-page crown does, because its lettering is a fixed colour: `build.sh` emits
both copies, and the `--art-on-light` / `--art-on-dark` tokens in `styles.css` display one,
following the system theme and the theme toggle alike. Every
ornament is decorative: empty `alt`, `aria-hidden="true"`, and carrying nothing the text
does not already say. All but the home-page crown are lazy-loaded, and the tall stems are
hidden below 1000px, where the aside stacks under the prose and the margin they live in
no longer exists.

Assignment lives in `art_file` in `build.sh`. To change which ornament a page gets, edit
that case statement and rerun the build.

### Page art assets

The home-page crown is also served as WebP, with the PNG as the fallback. The two `.webp`
files are generated from the two lettered PNGs and committed because GitHub Pages serves
the repository as it is. After changing either PNG, regenerate them with `cwebp` (1.6.0 was
used):

```bash
for v in light dark; do
  cwebp -q 90 -alpha_q 100 -m 6 -sharp_yuv assets/bluebonnet-header-wordmark-$v.png \
    -o assets/bluebonnet-header-wordmark-$v.webp
done
```

The ornaments are stored at twice their displayed width — 1280px for the crown,
860px for the tailpiece, 380px for the column stems — which covers high-DPI displays
without carrying bytes nobody sees. They were downsampled from the originals on
2026-08-30, taking the set from 6.4 MB to 1.7 MB. The originals remain in git history
at commit `5162067`.

Regenerating requires Pillow in a local environment, which `.gitignore` excludes:

```bash
py -3 -m venv .venv
.venv/Scripts/python.exe -m pip install "Pillow==11.3.0"
```

If a stem or the crown is ever replaced, update the pixel dimensions in `art_file`
in `build.sh` to match, so the space each page reserves still matches the file and
nothing shifts as it loads.

## Contact and Q&A

Three routes, each for a different kind of message:

| Route | For | Where |
| --- | --- | --- |
| GitHub Discussions, Q&A | How a tool works, whether it fits, what it does not do | `/discussions/new?category=q-a` |
| GitHub Issues | Catalog corrections and defects in a build you have | `/issues/new/choose` |
| Email | Private release requests, anything that should not be public | dev@bbst.us |

Questions are answered in the open so the answer stays searchable. Each tool page carries an
"Ask about *tool*" link that opens a discussion with the title prefilled.

### Repository setup required

**Discussions must be enabled** for the Q&A links to resolve: repository *Settings →
General → Features → Discussions*. The links target the `q-a` category slug, which GitHub
creates by default; if the category is renamed, update `REPO` usage in `build.sh`.

Templates in `.github/` shape what arrives:

| File | Effect |
| --- | --- |
| `ISSUE_TEMPLATE/config.yml` | Disables blank issues; points questions at Discussions and release requests at email |
| `ISSUE_TEMPLATE/catalog-correction.yml` | Form for wrong metadata, broken links, rendering and accessibility problems |
| `ISSUE_TEMPLATE/tool-defect.yml` | Form for a defect in a build, with tool, version, OS, expected/actual and diagnostics |
| `DISCUSSION_TEMPLATE/q-a.yml` | Question form with a tool dropdown and a "what are you trying to do" field |

`DISCUSSION_TEMPLATE/q-a.yml` takes effect only once Discussions is enabled and only for the
category whose slug matches the filename. The tool dropdowns list the published tools —
keep them in step with `CATALOG.txt` when the catalog changes, and never add an application
that is not published: this repository is public and the application repositories are not.

## Release workflow

- Create releases in private repos for the binaries themselves.
- Publish release metadata here: version, platform, status, and release notes.
- When a release ships, run `bash build.sh --refresh` and commit the `catalog-cache.tsv`
  diff alongside the regenerated pages.
- For a build meant for the public, publish it to `rcshou/bbst-downloads` as described in
  [Publishing a build](#publishing-a-build) before refreshing.

Automating the refresh in CI is possible but not free: most of the listed repositories are
private, so a workflow would need a token that can read them, stored as a secret in this
public repository. Running the fetch locally avoids that trade entirely, which is why it is
a command rather than an Action.

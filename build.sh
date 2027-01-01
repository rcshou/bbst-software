#!/usr/bin/env bash
# Generates every page of the Bluebonnet Studios catalog from one shared shell.
# Run from the repository root:  bash build.sh
set -euo pipefail

UPDATED="2027-01-01"

# Contact and Q&A routes. Discussions must be enabled on the repository for the
# Q&A links to resolve; see README.
REPO="https://github.com/rcshou/bbst-software"
# The public address of the site, with no trailing slash. It must match CNAME
# (tests/build.test.sh checks); canonical links, the sitemap and robots.txt are
# built from it.
SITE_URL="https://dev.bbst.us"
CONTACT_EMAIL="dev@bbst.us"

# GitHub Pages cannot send response headers, so the policy travels in a meta
# tag. Everything the site loads is its own: stylesheet, fonts, images, and two
# scripts. No inline script or style is allowed, which is why the pre-paint
# theme snippet is a file (theme-init.js) rather than a <script> block.
# frame-ancestors is ignored in a meta tag, so it is not listed.
CSP="default-src 'none'; script-src 'self'; style-src 'self'; font-src 'self'; img-src 'self'; base-uri 'none'; form-action 'none'"

# Percent-encode spaces so a prefilled discussion title survives the URL.
urlenc () { printf "%s" "$1" | sed "s/ /%20/g"; }

# Escape the four characters that would otherwise be read as markup. Applied
# once, where catalog data enters TOOLS, so every consumer below is safe without
# having to remember. Deliberate HTML — tool_prose, the page shells — is authored
# in this file and is never routed through here.
esc () { printf '%s' "$1" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g; s/"/\&quot;/g'; }

# --- catalog data ------------------------------------------------------------
# Two sources, joined on the slug:
#
#   CATALOG.txt        authored — slug, repo, subpath, name, category,
#                      platform, status, summary. Reviewed, and the only place
#                      the site's own words about a tool are decided.
#   catalog-cache.tsv  fetched — slug, version, license. The two facts that
#                      change upstream without anyone editing this repository.
#
#   bash build.sh             build from the cache as it stands
#   bash build.sh --refresh   refresh versions and licences first, then build
CATALOG_FILE="${CATALOG_FILE:-CATALOG.txt}"
CACHE_FILE="${CACHE_FILE:-catalog-cache.tsv}"
DOWNLOADS_CACHE="${DOWNLOADS_CACHE:-downloads-cache.tsv}"

if [ "${1:-}" = "--refresh" ]; then
  bash fetch-catalog.sh || { echo "build: fetch failed; not building from a stale cache" >&2; exit 1; }
  bash fetch-downloads.sh || { echo "build: downloads fetch failed; not building from a stale cache" >&2; exit 1; }
fi

[ -f "$CATALOG_FILE" ] || { echo "build: $CATALOG_FILE not found" >&2; exit 1; }
if [ ! -f "$CACHE_FILE" ]; then
  echo "build: $CACHE_FILE not found — run 'bash fetch-catalog.sh' first" >&2
  exit 1
fi
if [ ! -f "$DOWNLOADS_CACHE" ]; then
  echo "build: $DOWNLOADS_CACHE not found — run 'bash fetch-downloads.sh' first" >&2
  exit 1
fi

# Join the two files into the tab-separated internal form:
#   name  slug  category  version  platform  status  summary  license  vsource
#
# vsource says where the version came from: "fetched" (a release, a tag or a
# plugin's Info.lua, via the cache), "source" (the version file that
# CATALOG.txt's ninth column names as "@path", via the cache), "authored" (a
# version typed into that column, used only when nothing was fetched) or "none".
# Tab throughout, so a character that can appear in a summary can never be
# mistaken for a field separator. awk splits on every tab, so an empty column is
# preserved rather than collapsed — which is why the join happens here and not in
# a `read` loop, where tab's IFS-whitespace behaviour would shift the fields.
#
# Every column is required, so an empty one is an error rather than something to
# paper over: the loops below read this back with IFS, and a blank field there
# would silently misalign the row.
TOOLS="$(
  awk -F'\t' -v OFS='\t' '
    { sub(/\r$/, "") }
    FNR==NR { if ($0 !~ /^#/ && NF>=3) { ver[$1]=$2; lic[$1]=$3 } ; next }
    /^#/ || $0 ~ /^[[:space:]]*$/ { next }
    NF<8 { printf("build: %s line %d has %d columns, expected 8\n", FILENAME, FNR, NF) > "/dev/stderr"; bad=1; next }
    {
      slug=$1
      for (i=4; i<=8; i++)
        if ($i == "") { printf("build: [%s] column %d is empty\n", slug, i) > "/dev/stderr"; bad=1 }
      v = (slug in ver ? ver[slug] : ""); src = "fetched"
      if ($9 ~ /^@/) { src = "source" }
      else if (v == "" || v == "—") { v = $9; src = "authored" }
      if (v == "") { v = "—"; src = "none" }
      print $4, slug, $5, v, $6, $7, $8,
            (slug in lic && lic[slug] != "" ? lic[slug] : "Not stated"), src
    }
    END { if (bad) exit 1 }
  ' "$CACHE_FILE" "$CATALOG_FILE"
)" || { echo "build: $CATALOG_FILE is not usable" >&2; exit 1; }
[ -n "$TOOLS" ] || { echo "build: $CATALOG_FILE has no usable rows" >&2; exit 1; }

# Escape every field once, here, rather than at each of the two dozen points
# where one reaches the page.
TOOLS="$(
  printf '%s\n' "$TOOLS" | while IFS=$'\t' read -r name slug cat ver plat stat desc lic vsrc; do
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
      "$(esc "$name")" "$slug" "$(esc "$cat")" "$(esc "$ver")" \
      "$(esc "$plat")" "$stat" "$(esc "$desc")" "$(esc "$lic")" "$vsrc"
  done
)"

# A slug becomes a filename and a URL, so it must stay a plain identifier no
# matter what lands in CATALOG.txt.
printf '%s\n' "$TOOLS" | while IFS=$'\t' read -r _ slug _rest; do
  case "$slug" in
    *[!a-z0-9-]*|'') echo "build: invalid slug '$slug' — use lowercase letters, digits and hyphens" >&2; exit 1 ;;
  esac
done || exit 1

# key | page | display label. The page filename is pinned for the same reason a
# slug is: renaming a category must never break a published link.
CATEGORIES='Business|business-tools.html|Business Tools
Web & Mobile|web-apps.html|Web & Mobile
Lightroom|lightroom-plugins.html|Lightroom Plugins
Geoscience|geoscience-tools.html|Geoscience Tools'
# Escape these the same way TOOLS is escaped, so category lookups compare like
# with like. Without this, a category containing "&" would never match its own
# rows — the catalog value arrives escaped and this table would not be.
CATEGORIES="$(
  printf '%s\n' "$CATEGORIES" | while IFS='|' read -r k p l; do
    printf '%s|%s|%s\n' "$(esc "$k")" "$p" "$(esc "$l")"
  done
)"
tool_field () {  # slug field-index
  printf '%s\n' "$TOOLS" | awk -F'\t' -v s="$1" -v n="$2" '$2==s{print $n; exit}'
}
count_in () {  # category
  printf '%s\n' "$TOOLS" | awk -F'\t' -v c="$1" '$3==c' | wc -l | tr -d ' '
}
total_tools () { printf '%s\n' "$TOOLS" | wc -l | tr -d ' '; }
cat_page () { printf '%s\n' "$CATEGORIES" | awk -F'|' -v c="$1" '$1==c{print $2; exit}'; }
cat_label () { printf '%s\n' "$CATEGORIES" | awk -F'|' -v c="$1" '$1==c{print $3; exit}'; }

# Downloads stay tab-separated: a checksum can be empty, and read would collapse
# the adjacent tabs and shift every field after it. Empty when nothing is published.
DOWNLOADS="$(awk -F'\t' '!/^#/ && NF>=10' "$DOWNLOADS_CACHE")"
has_download () { printf '%s\n' "$DOWNLOADS" | awk -F'\t' -v s="$1" '$1==s{f=1} END{exit !f}'; }
download_field () {  # slug | field-index, from the tool's first file row
  printf '%s\n' "$DOWNLOADS" | awk -F'\t' -v s="$1" -v n="$2" '$1==s{print $n; exit}'
}
# Release notes, README and user guide, rendered by fetch-downloads.sh from
# Markdown through GitHub's sanitising renderer. The fetch refuses a release
# without all three, so a missing file here means the cache and the documents
# came from different fetches.
DOWNLOADS_DOCS="${DOWNLOADS_DOCS:-downloads-docs}"
download_doc () {  # slug | notes|readme|guide
  local f="$DOWNLOADS_DOCS/$1/$2.html"
  [ -f "$f" ] || { echo "build: $f not found — run 'bash fetch-downloads.sh'" >&2; exit 1; }
  cat "$f"
}

# --- shared shell ------------------------------------------------------------
# The address a page is meant to be found at. The home page is the site root;
# GitHub Pages serves it there and at /index.html, and search engines are told
# which one to keep.
page_url () {  # file
  if [ "$1" = "index.html" ]; then printf '%s/' "$SITE_URL"; else printf '%s/%s' "$SITE_URL" "$1"; fi
}
# Pages that exist in both languages, by English name without .html. The Russian
# page is always <name>-ru.html. Listing a name here gives both pages the language
# switch and the hreflang links; the drive section must also write the Russian page
# and sitemap () must list it.
TRANSLATED_PAGES="apk-finder apk-finder-install-guide"

translated_base () {  # file -> English name, or nothing when the page has no translation
  local base="${1%.html}"
  base="${base%-ru}"
  case " $TRANSLATED_PAGES " in *" $base "*) printf '%s' "$base" ;; esac
}
language_metadata () {  # file
  local base
  base="$(translated_base "$1")"
  [ -n "$base" ] || return 0
  printf '\n  <link rel="alternate" hreflang="en" href="%s" />' "$(page_url "$base.html")"
  printf '\n  <link rel="alternate" hreflang="ru" href="%s" />' "$(page_url "$base-ru.html")"
  printf '\n  <link rel="alternate" hreflang="x-default" href="%s" />' "$(page_url "$base.html")"
}
# Plain links, so the switch works without scripts. A page with no translation gets
# none, rather than a switch that leads to some other page.
language_switch () {  # file | current language
  local base label="Language" en="" ru=""
  base="$(translated_base "$1")"
  [ -n "$base" ] || return 0
  if [ "$2" = ru ]; then label="Язык"; ru=' aria-current="true"'; else en=' aria-current="true"'; fi
  printf '\n        <nav class="lang-switch" aria-label="%s">' "$label"
  printf '\n          <a href="%s.html" hreflang="en" lang="en" aria-label="EN, English" title="English"%s>EN</a>' "$base" "$en"
  printf '\n          <a href="%s-ru.html" hreflang="ru" lang="ru" aria-label="RU, Русский" title="Русский"%s>RU</a>' "$base" "$ru"
  printf '\n        </nav>'
}

page_open () {  # title | description | nav-current | generated HTML filename | language (en by default)
  local title="$1" desc="$2" navcur="$3" url
  url="$(page_url "$4")"
  local lang="${5:-en}" skip="Skip to content" primary="Primary" catalog="Catalog"
  local downloads="Downloads" about="About" access="Access" theme="Switch color theme"
  local image_alt="Bluebonnet Studios wordmark and bluebonnet flowers"
  if [ "$lang" = ru ]; then
    skip="Перейти к содержанию"; primary="Основная навигация"; catalog="Каталог"
    downloads="Загрузки"; about="О студии"; access="Доступ"; theme="Переключить цветовую тему"
    image_alt="Логотип Bluebonnet Studios и цветы люпина"
  fi
  local catmark="" aboutmark="" dlmark=""
  [ "$navcur" = "catalog" ] && catmark=' aria-current="page"'
  [ "$navcur" = "about" ] && aboutmark=' aria-current="page"'
  [ "$navcur" = "downloads" ] && dlmark=' aria-current="page"'
cat <<HTML
<!DOCTYPE html>
<html lang="$lang">
<head>
  <meta charset="UTF-8" />
  <meta http-equiv="Content-Security-Policy" content="$CSP" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>$title</title>
  <meta name="description" content="$desc" />
  <link rel="canonical" href="$url" />$(language_metadata "$4")
  <meta property="og:type" content="website" />
  <meta property="og:site_name" content="Bluebonnet Studios" />
  <meta property="og:title" content="$title" />
  <meta property="og:description" content="$desc" />
  <meta property="og:url" content="$url" />
  <meta property="og:image" content="${SITE_URL}/assets/bluebonnet-header-wordmark-light.png" />
  <meta property="og:image:alt" content="$image_alt" />
  <link rel="icon" href="favicon.svg" type="image/svg+xml" />
  <link rel="stylesheet" href="styles.css" />
  <script src="theme-init.js"></script>
</head>
<body>
  <a class="skip" href="#main">$skip</a>

  <header class="topbar">
    <div class="topbar-inner">
      <a class="brand" href="index.html">
        <svg class="mark" width="14" height="16" viewBox="0 0 14 16" aria-hidden="true" focusable="false">
          <rect class="stem" x="6.3" y="7" width="1.4" height="9" rx="0.7" />
          <circle class="petal" cx="7" cy="3.6" r="3.6" />
          <circle class="spot" cx="7" cy="2.6" r="1.15" />
        </svg>
        Bluebonnet Studios
      </a>
      <div class="topbar-right">
        <nav class="mainnav" aria-label="$primary">
          <a href="index.html"$catmark>$catalog</a>
          <a href="downloads.html"$dlmark>$downloads</a>
          <a href="about.html"$aboutmark>$about</a>
          <a href="index.html#access">$access</a>
        </nav>$(language_switch "$4" "$lang")
        <button class="theme-toggle" type="button" aria-label="$theme">
          <svg viewBox="0 0 16 16" aria-hidden="true" focusable="false">
            <circle cx="8" cy="8" r="6.5" fill="none" stroke="currentColor" stroke-width="1.4" />
            <path d="M8 1.5A6.5 6.5 0 0 1 8 14.5Z" fill="currentColor" />
          </svg>
        </button>
      </div>
    </div>
  </header>
HTML
}

page_close () {  # language (en by default)
  local updated="Catalog updated" access="Access" privacy="Privacy"
  if [ "${1:-en}" = ru ]; then
    updated="Каталог обновлён"; access="Доступ"; privacy="Конфиденциальность"
  fi
cat <<HTML
  <footer class="site-foot">
    <div class="site-foot-inner">
      <span>Bluebonnet Studios</span>
      <span>$updated $UPDATED &middot; <a href="index.html#access">$access</a> &middot; <a href="privacy.html">$privacy</a> &middot; <a href="mailto:$CONTACT_EMAIL">$CONTACT_EMAIL</a></span>
    </div>
  </footer>
  <script src="theme.js"></script>
</body>
</html>
HTML
}

rail () {  # current-page-file | active-slug
  local cur="${1:-}" mode="${2:-current}"
  printf '    <nav class="rail" aria-label="Categories">\n'
  printf '      <h2>Categories</h2>\n'
  rail_link "index.html" "All tools" "$(total_tools)" "$cur" "$mode"
  printf '%s\n' "$CATEGORIES" | while IFS='|' read -r c page label; do
    rail_link "$page" "$c" "$(count_in "$c")" "$cur" "$mode"
  done
  printf '      <p class="rail-note">Published builds are listed under Downloads. Everything else is distributed on request.</p>\n'
  printf '    </nav>\n'
}

rail_link () {  # href | label | count | current-file | mode
  local mark=""
  if [ "$1" = "$4" ]; then
    # "related" marks the category a tool belongs to: highlighted, but not
    # the page the reader is actually on, so aria-current would be a lie.
    if [ "${5:-current}" = "related" ]; then mark=' class="is-active"'
    else mark=' aria-current="page"'; fi
  fi
  printf '      <a href="%s"%s>%s <em>%s</em></a>\n' "$1" "$mark" "$2" "$3"
}


# --- page art ---------------------------------------------------------------
# One ornament per page, placed by its shape: the wide arch crowns the home
# page, the wide garland closes a page as a tailpiece, and the two tall stems
# run down the aside column of a tool page. All are decorative, so they carry
# an empty alt and are hidden from assistive technology.
art_file () {  # page key -> path|width|height
  case "$1" in
    index)                      printf 'assets/bluebonnet-header-wordmark-light.png|1280|435' ;;
    about|privacy|downloads|download-*|geoscience-tools)
                                printf 'assets/bluebonnet-footer.png|860|391' ;;
    business-tools|lightroom-plugins|web-apps)
                                printf 'assets/bluebonnet-header.png|1280|435' ;;
    project2excel|ocr-bench|markdown-renderer|bakmil-metro|photo-statistics|restore-missing-photos|geocrawler|cassandra-risking)
                                printf 'assets/bluebonnet-side-left.png|380|824' ;;
    *)                          printf 'assets/bluebonnet-side-right.png|380|950' ;;
  esac
}

art () {  # page key | kind (crown | tail | column)
  local spec file w h
  spec="$(art_file "$1")"
  file="${spec%%|*}"; spec="${spec#*|}"; w="${spec%%|*}"; h="${spec#*|}"
  local lazy=' loading="lazy"'
  [ "$2" = "crown" ] && lazy=''
  case "$file" in
    *-light.png)
      # Art with lettering in it cannot follow the theme's colours, so it ships
      # a light and a dark copy and the stylesheet's theme tokens pick one.
      # Both are lazy so the browser can skip the hidden copy: display:none
      # gives it no box to scroll into view, while the one shown sits at the
      # top of the page and loads straight away. Each copy also has a WebP
      # twin beside it, a third of the size, with the PNG as the fallback.
      local dark="${file%-light.png}-dark.png"
      printf '      <div class="art art-%s"><picture><source srcset="%s" type="image/webp" /><img class="art-on-light" src="%s" width="%s" height="%s" alt="" aria-hidden="true" decoding="async" loading="lazy" /></picture><picture><source srcset="%s" type="image/webp" /><img class="art-on-dark" src="%s" width="%s" height="%s" alt="" aria-hidden="true" decoding="async" loading="lazy" /></picture></div>\n' \
        "$2" "${file%.png}.webp" "$file" "$w" "$h" "${dark%.png}.webp" "$dark" "$w" "$h" ;;
    *)
      printf '      <div class="art art-%s"><img src="%s" width="%s" height="%s" alt="" aria-hidden="true" decoding="async"%s /></div>\n' \
        "$2" "$file" "$w" "$h" "$lazy" ;;
  esac
}

# --- status vocabulary -------------------------------------------------------
status_chip () {
  case "$1" in
    released) printf '<span class="chip is-released">Released</span>' ;;
    beta)     printf '<span class="chip is-beta">Beta</span>' ;;
    private)  printf '<span class="chip is-private">Private release</span>' ;;
    *)        printf '<span class="chip is-dev">In development</span>' ;;
  esac
}
status_action () {  # status | access-href | slug
  # A published file is a fact the status topic may not have caught up with,
  # so it wins; fetch-downloads.sh warns about the mismatch. A web app is opened,
  # not downloaded. "Download" appears only where there is something to download.
  if [ -n "${3:-}" ] && has_download "$3"; then
    printf '<a class="btn" href="download-%s.html">Download</a>' "$3"; return
  fi
  local url
  url="$(tool_url "${3:-}")"
  if [ -n "$url" ]; then
    printf '<a class="btn" href="%s">Open app</a>' "$url"; return
  fi
  case "$1" in
    released|beta|private) printf '<a class="btn" href="%s">Request</a>' "$2" ;;
    *)                     printf '<span class="btn" aria-disabled="true">Unreleased</span>' ;;
  esac
}

# Where a tool that runs in the browser is served. Kept here, beside the page
# copy, because nothing on GitHub records it: the app is uploaded to its host by
# hand. Check the address still loads when changing it.
tool_url () {
  case "$1" in
    bakmil-metro) printf 'https://bbst.us/testweb/' ;;
  esac
}

# --- roster table ------------------------------------------------------------
roster () {  # access-href | category-filter (empty = all)
  local access="$1" filter="${2:-}"
  local catth="" cattd=""
  # a filtered page already names its category in the section label
  [ -z "$filter" ] && catth='<th scope="col">Category</th>'
  printf '      <div class="tablewrap">\n        <table class="roster">\n          <thead>\n            <tr>\n'
  printf '              <th scope="col">Tool</th>\n'
  [ -n "$catth" ] && printf '              %s\n' "$catth"
  printf '              <th scope="col">Version</th>\n'
  printf '              <th scope="col">Platform</th>\n'
  printf '              <th scope="col">Status</th>\n'
  printf '              <th scope="col"><span class="visually-hidden">Availability</span></th>\n'
  printf '            </tr>\n          </thead>\n          <tbody>\n'
  printf '%s\n' "$TOOLS" | while IFS=$'\t' read -r name slug cat ver plat stat desc lic vsrc; do
    [ -n "$name" ] || continue
    if [ -n "$filter" ] && [ "$cat" != "$filter" ]; then continue; fi
    cattd=""
    [ -z "$filter" ] && cattd="              <td class=\"num\" data-label=\"Category\">$cat</td>"
    printf '            <tr>\n'
    printf '              <td class="tool"><a href="%s.html">%s</a><small>%s</small></td>\n' "$slug" "$name" "$desc"
    [ -n "$cattd" ] && printf '%s\n' "$cattd"
    printf '              <td class="num" data-label="Version">%s</td>\n' "$ver"
    printf '              <td class="num" data-label="Platform">%s</td>\n' "$plat"
    printf '              <td data-label="Status">%s</td>\n' "$(status_chip "$stat")"
    printf '              <td class="act" data-label="Get">%s</td>\n' "$(status_action "$stat" "$access" "$slug")"
    printf '            </tr>\n'
  done
  printf '          </tbody>\n        </table>\n      </div>\n'
}

access_section () {
cat <<HTML
      <section id="access">
        <h2 class="section-label">Access and releases</h2>
        <div class="access-box">
          <p>Bluebonnet Studios builds and releases from private repositories. This catalog is the
             public record: it publishes each tool&rsquo;s version, platform and availability. Builds
             released to the public are on the <a href="downloads.html">downloads page</a>; everything
             else ships through its own channels. <strong>Nothing here is a
             subscription, and nothing here phones home.</strong></p>
          <p>Questions are answered in the open. Ask on GitHub Discussions and the answer stays
             searchable for whoever asks the same thing next; email is there for release requests
             and anything that should not be public.</p>
          <div class="routes">
            <div>
              <h3>Ask a question</h3>
              <p>Public Q&amp;A on GitHub Discussions — how a tool works, whether it fits, what it
                 does not do. Answers get marked, so the thread stays useful.</p>
              <a class="btn" href="$REPO/discussions/new?category=q-a">Start a discussion</a>
            </div>
            <div>
              <h3>Report a problem</h3>
              <p>Something in this catalog wrong, a broken link, or a defect in a tool you have a
                 build of. Issue forms will route it.</p>
              <a class="btn" href="$REPO/issues/new/choose">Open an issue</a>
            </div>
            <div>
              <h3>Request a release</h3>
              <p>For a private release, or to hear when a tool reaches general availability. Use
                 email if the request itself should stay private.</p>
              <a class="btn" href="mailto:$CONTACT_EMAIL">$CONTACT_EMAIL</a>
            </div>
          </div>
          <dl class="legend">
            <div>
              <dt><span class="chip is-released">Released</span></dt>
              <dd>Generally available. A version number and a download are published here.</dd>
            </div>
            <div>
              <dt><span class="chip is-beta">Beta</span></dt>
              <dd>Feature-complete and usable, still collecting reports before general release.</dd>
            </div>
            <div>
              <dt><span class="chip is-private">Private release</span></dt>
              <dd>Built, versioned and in daily use. Distributed on request rather than published.</dd>
            </div>
            <div>
              <dt><span class="chip is-dev">In development</span></dt>
              <dd>Being built. Described here so you know it exists, with nothing to hand out yet.</dd>
            </div>
          </dl>
        </div>
      </section>
HTML
}

# --- licensing ---------------------------------------------------------------
# Read from catalog-cache.tsv, which records what each repository's LICENSE file
# declares: an SPDX identifier, or "Proprietary" for a file that says so. "Not
# stated" means no licence could be read, not that the tool is unlicensed.
tool_license () { tool_field "$1" 8; }
tool_copyright () {
  printf 'Bluebonnet Studios'
}

# --- tool page ---------------------------------------------------------------
tool_page () {  # slug
  local slug="$1"
  local name cat ver plat stat desc
  name="$(tool_field "$slug" 1)"; cat="$(tool_field "$slug" 3)"
  ver="$(tool_field "$slug" 4)"; plat="$(tool_field "$slug" 5)"
  stat="$(tool_field "$slug" 6)"; desc="$(tool_field "$slug" 7)"
  local cpage cl
  cpage="$(cat_page "$cat")"; cl="$(cat_label "$cat")"

  local phrase title="$name — Bluebonnet Studios" app_scope="" name_prop="" desc_prop="" cta=""
  phrase="$(tool_title_phrase "$slug")"
  if [ -n "$phrase" ]; then title="$name — $phrase"; fi
  if [ "$slug" = "apk-finder" ]; then
    app_scope=' itemscope itemtype="https://schema.org/SoftwareApplication"'
    name_prop=' itemprop="name"'
    desc_prop=' itemprop="description"'
    if has_download "$slug"; then
      cta='<p class="hero-download"><a class="btn" itemprop="downloadUrl" href="download-apk-finder.html#files">Download APK Finder</a></p>'
    fi
  fi
  page_open "$title" "$(tool_meta_desc "$slug")" "" "$slug.html"
cat <<HTML
  <div class="page-head"$app_scope>
    <div class="page-head-inner">
      <div>
        <p class="eyebrow"><a href="$cpage">$cl</a></p>
        <h1$name_prop>$name</h1>
$(sub="$(tool_subtitle "$slug")"; [ -n "$sub" ] && printf '        <p class="subtitle">%s</p>' "$sub")
        <div class="head-meta">
          $(status_chip "$stat")
          <span class="ver">Version $ver &middot; $plat</span>
        </div>
        <p$desc_prop>$(tool_lede "$slug")</p>
$(if [ "$slug" = "apk-finder" ]; then
    printf '        <meta itemprop="operatingSystem" content="Android 8.0 or later" />\n'
    printf '        <meta itemprop="applicationCategory" content="UtilitiesApplication" />\n'
    printf '        <link itemprop="url" href="%s" />\n' "$(page_url "$slug.html")"
    printf '        <span itemprop="publisher" itemscope itemtype="https://schema.org/Organization"><meta itemprop="name" content="Bluebonnet Studios" /></span>\n'
    if has_download "$slug" && [ "$ver" = "$(esc "$(download_field "$slug" 2)")" ] && [ "$ver" != "—" ]; then
      printf '        <meta itemprop="softwareVersion" content="%s" />\n' "$ver"
    fi
    if [ -n "$cta" ]; then printf '        %s\n' "$cta"; fi
  fi)
      </div>
    </div>
  </div>

  <div class="layout">
HTML
  rail "$cpage" "related"
cat <<HTML
    <main class="content" id="main">
      <div class="tool-body">
        <div class="prose">
HTML
  tool_prose "$slug"
cat <<HTML
        </div>

        <div class="tool-side">
        <div class="aside-dock">
        <div class="aside-stack">
        <aside class="aside">
          <h2>At a glance</h2>
          <dl>
            <div><dt>Version</dt><dd>$ver$(version_note "$slug")</dd></div>
            <div><dt>Status</dt><dd>$(status_word "$stat")</dd></div>
            <div><dt>Platform</dt><dd>$plat</dd></div>
            <div><dt>Category</dt><dd><a href="$cpage">$cat</a></dd></div>
            <div><dt>License</dt><dd>$(tool_license "$slug")</dd></div>
            <div><dt>Copyright</dt><dd>$(tool_copyright "$slug")</dd></div>
            <div><dt>Updated</dt><dd>$UPDATED</dd></div>
          </dl>
          <div class="aside-act">
            $(status_action "$stat" "index.html#access" "$slug")
            <p>$(access_note "$stat" "$slug")</p>
            <p class="aside-ask"><a href="$REPO/discussions/new?category=q-a&amp;title=$(urlenc "Question about $name")">Ask about $name</a> on GitHub Discussions, or email <a href="mailto:$CONTACT_EMAIL">$CONTACT_EMAIL</a>.</p>
          </div>
        </aside>
$(tool_release "$slug" "$ver")
        </div>
        </div>
$(art "$slug" column)
        </div>
      </div>

      <section>
        <h2 class="section-label">More in $cl</h2>
HTML
  roster "index.html#access" "$cat"
cat <<HTML
      </section>
    </main>
  </div>
HTML
  page_close
}

# A version typed into CATALOG.txt or read from a project's version file, rather
# than from a published release, says so where the details are read, so it does
# not look like a release number.
version_note () {  # slug
  case "$(tool_field "$1" 9)" in
    authored|source) printf '<small class="ver-note">no published release</small>' ;;
  esac
}

status_word () {
  case "$1" in
    released) printf 'Released' ;;
    beta) printf 'Beta' ;;
    private) printf 'Private release' ;;
    *) printf 'In development' ;;
  esac
}
access_note () {  # status | slug
  if [ -n "${2:-}" ] && has_download "$2"; then
    printf 'Published build. Its download page lists every file with its SHA-256 checksum, the release notes, the README and the user guide.'; return
  fi
  if [ -n "$(tool_url "${2:-}")" ]; then
    printf 'Runs in your browser. Nothing to download or install.'; return
  fi
  case "$1" in
    released|beta) printf 'No public download yet; distributed on request.' ;;
    private) printf 'Built and versioned, distributed on request rather than published.' ;;
    *) printf 'Still being built. Nothing to download yet.' ;;
  esac
}

# --- per-tool copy -----------------------------------------------------------
# Long-form, public-facing copy, keyed by slug. Written for someone deciding
# whether a tool solves their problem — not a README, and not derived from one
# mechanically. Each page states what the tool is for, what it actually does,
# and what it deliberately does not do.

# A subtitle says what the tool does in plain words, for a reader who has only
# ever seen its name. Names and slugs are pinned; this carries the explanation.
tool_subtitle () {
  case "$1" in
    project2excel)            printf 'Read a Microsoft Project schedule without Microsoft Project' ;;
    excel2project)            printf 'A spreadsheet plan, back in Microsoft Project' ;;
    pdf-classifier)           printf 'Know which pages need OCR before you pay for it' ;;
    markdown-renderer)        printf 'See what your Markdown will look like everywhere else' ;;
    bakmil-metro)             printf 'When the next Bakmil shuttle leaves' ;;
    apk-finder)               printf 'Find and install Android apps on Chinese car head units without Google Play' ;;
    ocr-bench)                printf 'Scientific PDFs into text you can check' ;;
    vcf-duplicates)           printf 'The same person, saved three times' ;;
    find-similar-photos)      printf 'The photographs you already have twice' ;;
    photo-statistics)         printf 'What your selection actually holds' ;;
    capture-year-check)       printf 'When the folder and the capture date disagree' ;;
    face-assistant)           printf 'Name the people in your photographs, on your own Mac' ;;
    restore-missing-photos)   printf 'Put the files Lightroom lost back where the catalog expects them' ;;
    location-caption)         printf 'The Eiffel Tower, not just Paris' ;;
    geocrawler)               printf 'Find out what is actually in your data repository' ;;
    segy-coordinate-security) printf 'Share seismic data without giving away where it was shot' ;;
    cassandra-risking)        printf 'Chance of success, with the evidence still attached' ;;
  esac
}

# The latest release, in the reader's terms. Written from each project's own
# user-facing release notes where it keeps them, not from its engineering
# changelog: the point is what a person would notice, not what the diff touched.
# The heading names no version on purpose. These notes are authored here, by
# hand, while the version beside them is fetched from GitHub - so the two drift
# apart silently the moment a release ships without this file being updated.
# That is exactly what happened to PDF Classifier, whose 1.0.6 notes sat under a
# "New in 1.2.3" heading. A heading that claims less cannot be wrong.
# A tool with no release notes for the version on show simply has no box.
tool_release () {  # slug | version (unused: see the note below)
  local body; body="$(tool_release_notes "$1")"
  [ -n "$body" ] || return 0
  printf '        <aside class="release-box" aria-labelledby="rel-%s">\n' "$1"
  printf '          <p class="release-kicker" id="rel-%s">What&rsquo;s new</p>\n' "$1"
  printf '%s\n' "$body"
  printf '        </aside>\n'
}

tool_release_notes () {
  case "$1" in
    pdf-classifier) cat <<'HTML'
          <ul>
            <li><b>You choose how long per-scan logs are kept</b> &mdash; the last ten runs by default, or a number of days. Only the logs are tidied away; your results and reports are never touched.</li>
            <li><b>The log view works properly.</b> <b>Clear</b> now clears and stays cleared, and the list no longer jumps back to the top while you are reading it. It opens at the newest entries and keeps up with them.</li>
          </ul>
HTML
    ;;
    geocrawler) cat <<'HTML'
          <ul>
            <li><b>The built-in User Guide is up to date.</b> It now describes the DLIS / LIS tab, the <b>View &gt; Show Debug Console</b> panel, the Logging level preference and the DLIS sheet in exported workbooks.</li>
            <li><b>Newer components.</b> The bundled Qt user-interface library and other components were updated.</li>
          </ul>
HTML
    ;;
    excel2project) cat <<'HTML'
          <ul>
            <li><b>Dependency lags arrive correctly.</b> Every lag used to reach Project ten times too short, and percentage lags such as <code>2SS+50%</code> were misread. Resource rates and cost per use are now written correctly too.</li>
            <li><b>Problems are listed, not passed on.</b> Values Project would reject are corrected and reported, as are dependency loops, text in a date cell and formulas with no saved result.</li>
            <li><b>Safer files.</b> The app asks before replacing an output file, and an interrupted conversion no longer leaves half a file behind.</li>
            <li><b>Marked charts end on the right day.</b> A task marked with a lower-case &ldquo;x&rdquo; used to end a day early.</li>
          </ul>
HTML
    ;;
    restore-missing-photos) cat <<'HTML'
          <ul>
            <li><b>Virtual copies are handled once.</b> Selected virtual copies that share one file are processed together, so nothing is restored twice and the totals are right.</li>
            <li><b>Windows network paths are recognised consistently</b>, including network paths written with forward slashes.</li>
            <li><b>A failed copy names every file it affected</b>, with a clear next step when an incomplete destination blocks a retry.</li>
            <li><b>Reports never replace an existing file silently</b>, and folders skipped by the depth safety limit are listed.</li>
          </ul>
HTML
    ;;
    markdown-renderer) cat <<'HTML'
          <ul>
            <li><b>A clearer window.</b> Dialogs open over a dimmed background, Theme and Zoom are in the <b>Options</b> menu, the findings panel is called <b>Issues</b>, and a document that cannot be opened says what went wrong and offers <b>Try Again</b> and <b>Open Log Folder</b>. Edit mode is now <b>Source</b>, without formatting buttons.</li>
            <li><b>Tabs.</b> Each document opens in its own tab and keeps its place, history, check results and unsaved fixes.</li>
            <li><b>A folder sidebar.</b> <b>File &gt; Open Folder</b> lists a folder&rsquo;s Markdown and text files to open. It only browses.</li>
            <li><b>Cleanup changes only the lines that need it</b>, and exporting as Markdown keeps your text exactly as it is.</li>
            <li><b>Diagrams.</b> Mermaid diagrams are drawn once you let the app download Mermaid, which it asks about the first time a document has one.</li>
            <li><b>Word and PDF export.</b> Formulas in a Word export open as Word equations, and <b>File &gt; Export as PDF</b> writes the PDF directly.</li>
            <li><b>Spell checking</b> in the source view.</li>
          </ul>
HTML
    ;;
  esac
}

tool_meta_desc () {
  case "$1" in
    project2excel) printf 'Convert Microsoft Project .mpp files into editable Excel workbooks — drawn Gantt chart, task data, resources, assignments and relations — on a machine that has never had Project installed.' ;;
    pdf-classifier) printf 'Classify PDFs by the real quality of their text layer and get a per-page OCR routing decision, before spending anything on OCR.' ;;
    excel2project) printf 'Convert project plans kept in Excel — Project2Excel exports, drawn or colour-shaded Gantt charts, marked grids — into files Microsoft Project can open.' ;;
    markdown-renderer) printf 'A desktop Markdown viewer and checker with KaTeX maths, diagrams, a full portability check, cleanup that changes only faulty lines, and HTML, Word and PDF export.' ;;
    bakmil-metro) printf 'Next-departure times for the Bakmil to Nərimanov metro shuttle in Baku, in a web app that opens instantly and needs no account.' ;;
    apk-finder) printf 'Find, check and install Android apps on Chinese car infotainment systems without Google Play Services. Search multiple APK sources and check device compatibility.' ;;
    find-similar-photos) printf 'A Lightroom Classic plugin that groups visually similar photographs in a selection into collections, comparing colour histograms checked against coarse image structure.' ;;
    photo-statistics) printf 'A Lightroom Classic plugin that counts the file types in a selection and can flag HEIC files that no longer open as valid HEIC containers.' ;;
    capture-year-check) printf 'A Lightroom Classic plugin that checks capture dates against the year or decade folders photographs are filed in, and collects every mismatch for review without changing a date.' ;;
    face-assistant) printf 'An offline face-recognition plugin for Lightroom Classic on Apple Silicon Macs that learns people from faces you confirm and applies your existing person keywords only when you say so.' ;;
    ocr-bench) printf 'Read scientific PDFs in English, Russian and Azerbaijani with a choice of OCR engines, check and correct the result, and export structured text.' ;;
    vcf-duplicates) printf 'Find and merge duplicate contacts in .vcf files, clear out export clutter by rule, and leave the cards you did not touch as they were.' ;;
    restore-missing-photos) printf 'A Lightroom Classic plugin that finds files matching photos the catalog reports as missing and puts them back where the catalog expects them.' ;;
    location-caption) printf 'A Lightroom Classic plugin that suggests the actual landmark a GPS-tagged photo was taken at, from OpenStreetMap data, and writes nothing until you approve it.' ;;
    geocrawler) printf 'Audit a subsurface data repository: catalog SEG-Y and LAS files, read their headers, detect coordinate systems, find duplicates, and export the result to Excel.' ;;
    segy-coordinate-security) printf 'Audit, sanitize and independently verify SEG-Y files before sharing them, replacing map coordinates with one consistent local grid while preserving line geometry.' ;;
    cassandra-risking) printf 'Geological chance-of-success risking for exploration prospects, keeping the evidence and reviewer context attached to every number.' ;;
  esac
}

# What the tool does, in the words someone with the problem would type. It follows
# the name in the page title, which is what a search result shows as its
# headline. Each phrase restates something tool_meta_desc already says; keep it
# short, because a title past about 60 characters is cut off in results. A tool
# without one keeps the plain "Name — Bluebonnet Studios" title.
tool_title_phrase () {  # slug
  case "$1" in
    project2excel) printf 'Convert Microsoft Project .mpp files to Excel' ;;
    excel2project) printf 'Excel plan to Microsoft Project file' ;;
    pdf-classifier) printf 'Find which PDF pages need OCR' ;;
    markdown-renderer) printf 'Markdown viewer and portability checker' ;;
    ocr-bench) printf 'OCR for scientific PDFs' ;;
    vcf-duplicates) printf 'Merge duplicate contacts in .vcf files' ;;
    bakmil-metro) printf 'Next Bakmil metro shuttle in Baku' ;;
    find-similar-photos) printf 'Group similar photos' ;;
    photo-statistics) printf 'Flag broken HEIC files' ;;
    capture-year-check) printf 'Find misfiled photos' ;;
    restore-missing-photos) printf 'Find lost files' ;;
    face-assistant) printf 'Offline face recognition for Mac' ;;
    location-caption) printf 'GPS landmark captions' ;;
    geocrawler) printf 'Catalog SEG-Y and LAS files' ;;
    segy-coordinate-security) printf 'Replace SEG-Y coordinates' ;;
    apk-finder) printf 'Android Apps for Chinese Cars Without Google Play' ;;
    cassandra-risking) printf 'Chance-of-success risking for prospects' ;;
  esac
}

tool_lede () {
  case "$1" in
    project2excel) printf 'Opens a Microsoft Project <code>.mpp</code> file and writes a real Excel workbook — a drawn Gantt chart, the task data behind it, resources, assignments and relationships — on a machine that has never had Project installed.' ;;
    pdf-classifier) printf 'Looks at what is actually in a PDF&rsquo;s text layer, page by page, and tells you which pages need OCR and which do not. It performs no OCR itself, and it has no opinion about which OCR engine you use next.' ;;
    markdown-renderer) printf 'A Markdown viewer that renders what you will actually publish — real tables, KaTeX maths, GFM alerts — and then tells you which parts of your document are likely to break somewhere else.' ;;
    excel2project) printf 'Reads a project plan kept in Excel — a Project2Excel export, a drawn or colour-shaded Gantt chart, or a grid marked with X — and writes a file Microsoft Project can open, without needing Project or Excel installed to do it.' ;;
    bakmil-metro) printf 'Tells you when the next shuttle leaves, and nothing else. No account, no install, no tracking — open it at the platform and the answer is already on screen.' ;;
    apk-finder) printf 'APK Finder is an Android app finder and compatibility checker for Chinese-market car infotainment systems, degoogled phones and custom ROMs. Search F-Droid, IzzyOnDroid and APKPure, check whether an app is likely to work without Google services, and install it when your device permits.' ;;
    find-similar-photos) printf 'Finds the photographs you already have twice — the burst frames, the re-export at a different size, the re-edit — by comparing what the images look like rather than the bytes they contain, and gathers each group into a collection.' ;;
    photo-statistics) printf 'Tells you what a selection actually holds — how many RAW files, how many HEIC, how many in formats the rest of your workflow cannot read — and can check the HEIC files among them for ones that no longer open as HEIC at all.' ;;
    capture-year-check) printf 'If your photographs live in folders named by year, the folder is a second opinion on when each one was taken. This compares the two and gathers every disagreement into collections, without changing a single capture date.' ;;
    face-assistant) printf 'Finds faces in the photographs you select, learns who people are only from the faces you confirm, and applies the person keywords you already use — on your own Mac, with no cloud service, and nothing written until you press apply.' ;;
    ocr-bench) printf 'Reads scientific PDFs in English, Russian and Azerbaijani with the engine you choose — the text layer, MinerU, Surya 2 or Chandra 2 — checks what came out, lets you correct it, and exports structured text for a retrieval library.' ;;
    vcf-duplicates) printf 'Opens a <code>.vcf</code> contact file, finds the cards that belong to the same person, merges them field by field after showing you the result, and clears out the clutter that exports leave behind.' ;;
    restore-missing-photos) printf 'Lightroom marks a photo as missing when the file moves out from under it. This searches the folders you point it at for files matching those photos and puts them back at the paths the catalog still expects.' ;;
    location-caption) printf 'City names are rarely the answer. This reads a photograph&rsquo;s GPS position, asks OpenStreetMap what is actually there, and proposes the specific landmark — the Eiffel Tower, not just Paris — for you to approve before anything is written.' ;;
    geocrawler) printf 'Crawls a folder tree of subsurface data and tells you what is in it: which files are seismic, which are well logs, what their headers claim, which are duplicates, and which claims should not be trusted.' ;;
    segy-coordinate-security) printf 'Prepares SEG-Y data for a vendor or a data room by removing direct georeferencing while preserving line geometry, then verifies the result independently — and is careful about what it does and does not promise.' ;;
    cassandra-risking) printf 'Calculates geological chance of success and keeps a snapshot of the evidence each number was based on, so a risking decision can still be explained — and defended — months later.' ;;
  esac
}

tool_prose () {
case "$1" in
project2excel) cat <<'HTML'
<h2>What it is for</h2>
<p>A Microsoft Project schedule is usually read by far more people than ever author one. The planner has Project; the engineers, the commercial team, the client and the subcontractors mostly do not, and buying each of them a licence to look at a Gantt chart is not a serious proposal. What those readers actually want is the schedule in the tool they already use all day.</p>
<p>Project2Excel opens an <code>.mpp</code> file and writes a real Excel workbook — not a screenshot of a chart, and not a flat CSV dump that loses the hierarchy. The result is something a reader can filter, sort, comment on and paste into a report, on a machine that has never had Project installed.</p>

<h2>What it produces</h2>
<p>One workbook, with the schedule split across the sheets you would otherwise build by hand:</p>
<ul>
  <li><strong>Gantt View</strong> — task hierarchy, durations, dates, progress and resources, with calendar-aware shading for nonworking days, milestone markers, critical-task highlighting, and thin FS/SS/FF/SF dependency connectors drawn behind the bars.</li>
  <li><strong>Task Data</strong> — the filterable source data, with real task IDs, readable dependency notation, and baseline, actual, constraint and calendar fields.</li>
  <li><strong>Resources</strong> — the project&rsquo;s resources laid out like Microsoft Project&rsquo;s Resource Sheet, with units, rates and base calendars.</li>
  <li><strong>Assignments</strong> — task-to-resource assignments with resolved names, units, work and cost.</li>
  <li><strong>Relations</strong> — one row per relationship, with endpoint IDs and names, type, lag and lag units.</li>
</ul>
<p>The Gantt is drawn with Excel&rsquo;s own primitives rather than pasted as a picture, so it stays legible when someone widens a column or changes the timescale.</p>

<h2>How it reads the file</h2>
<p>The <code>.mpp</code> format is not documented for outside use, so the conversion is done by MPXJ, a mature open-source Java library that reads Project files directly. That means a Java runtime is involved — but a trimmed one ships inside the application, along with the reader itself. There is no system-wide Java to install, no <code>JAVA_HOME</code> to set, and no version conflict with anything else on the machine.</p>

<h2>Two ways to run it</h2>
<p>A desktop application for Windows and macOS covers the ordinary case: pick a file, choose a timescale, write the workbook. A command-line interface covers the rest — batch conversion, scheduled jobs, or a pipeline step — with switches for output path, timescale and overwrite behaviour.</p>

<h2>Installing it</h2>
<p>The Windows installer asks whether to install for you only, which needs no administrator rights and matters on a locked-down corporate machine, or for all users. On macOS the app is dragged out of its disk image in the usual way; it needs an Apple silicon Mac with macOS 15 or later. Neither build is signed by a commercial certificate or notarized, so Windows or macOS asks you to approve it the first time. The macOS build is checked at package time to confirm nothing in it links outside the bundle or the system frameworks.</p>

<h2>What it does not do</h2>
<div class="compare">
  <p class="compare-label">Instead of</p>
  <p><strong>Being a Project editor.</strong> The conversion runs one way. Nothing you change in the workbook travels back to the <code>.mpp</code>, and the tool never modifies the file it read. Turning a workbook into a new Project file is the job of a separate tool, <a href="excel2project.html">Excel2Project</a>.</p>
  <p><strong>Uploading your schedule to convert it.</strong> Everything happens on your machine, with a bundled reader and a bundled runtime. Project plans carry budgets, staffing and delivery dates; none of that needs to leave the desktop to become a spreadsheet.</p>
</div>
HTML
;;
excel2project) cat <<'HTML'
<h2>What it is for</h2>
<p>Plenty of schedules live in Excel: an export someone has edited, a Gantt chart drawn with shapes, a grid of shaded cells. Sooner or later the plan has to go into Microsoft Project, and retyping it is slow and error-prone.</p>
<p>Excel2Project reads the workbook and writes a Project XML file that Project opens directly. Conversion needs neither Excel nor Project on the machine.</p>

<h2>Five ways of reading a plan</h2>
<ul>
  <li><strong>A <a href="project2excel.html">Project2Excel</a> export</strong> — read from its data sheets, and the only layout that carries task dependencies.</li>
  <li><strong>A drawn Gantt chart</strong> — bars made of rectangles or arrows over a month, quarter or week grid, with diamonds as milestones.</li>
  <li><strong>A colour-shaded chart</strong> — you pick which colour means &ldquo;scheduled&rdquo;, from the colours actually found in the sheet.</li>
  <li><strong>A marked grid</strong> — an <code>X</code> in each cell a task is active, under real dates, read to the day.</li>
  <li><strong>Manual mapping</strong> — for any other layout, point at the task, resource and date columns on a preview of the sheet, and save the mapping as a template.</li>
</ul>
<p>Only modern Excel files are read (<code>.xlsx</code>, <code>.xlsm</code>, <code>.xltx</code>, <code>.xltm</code>). Legacy <code>.xls</code> and password-protected workbooks have to be re-saved first.</p>

<h2>What it writes</h2>
<p>Project XML is the default, and the only output that keeps dependencies. A CSV laid out for Project&rsquo;s Import Wizard is the alternative, and on a Windows machine with Microsoft Project the plan can be built straight into it.</p>

<h2>What a spreadsheet cannot tell it</h2>
<ul>
  <li><strong>No working calendar.</strong> Tasks arrive manually scheduled, so Project keeps the recovered dates instead of recalculating them.</li>
  <li><strong>No dependencies from a drawn chart.</strong> A grid has nowhere to record that one task follows another.</li>
  <li><strong>Only the precision of the grid.</strong> A monthly, quarterly or weekly chart cannot give day-accurate dates.</li>
</ul>
<p>Rows it could not date and values it had to correct are listed after conversion. Read that list before trusting the result.</p>

<h2>Installing it</h2>
<p>The Windows download is a zip: unzip it and run the program, with nothing to install. It is not code-signed, so Windows SmartScreen warns on the first run.</p>
<p>The Mac download is a disk image for Apple silicon running macOS 15 or later; Intel Macs are not supported. It is not notarized, so macOS refuses it the first time: allow it under <strong>System Settings &rsaquo; Privacy &amp; Security</strong> with <strong>Open Anyway</strong>, once for each version installed.</p>

<h2>What it does not do</h2>
<div class="compare">
  <p class="compare-label">Instead of</p>
  <p><strong>Guessing silently.</strong> Column and layout detection is heuristic. Where it reads a sheet wrongly, switch to manual mapping and say what each column means.</p>
  <p><strong>Uploading your plan.</strong> Everything happens on your machine, with no network requests.</p>
</div>
HTML
;;
markdown-renderer) cat <<'HTML'
<h2>What it is for</h2>
<p>Markdown is portable in theory and inconsistent in practice. A document that looks right in one editor loses its tables in a wiki, drops its footnotes on a static site, or renders its maths as literal dollar signs somewhere else. The usual way to discover this is to publish and find out.</p>
<p>Markdown Renderer is a viewer that shows the document accurately, and then goes a step further: it examines the source and reports what is likely to break elsewhere, and why. The aim is not just to display the output, but to explain the difference between what you wrote and what another renderer will make of it.</p>

<h2>Reading a document</h2>
<p>Full Markdown rendering through markdown-it, with KaTeX for inline and display maths, highlighted code, GFM alerts and admonitions, and Mermaid diagrams. Parser profiles — Strict, GFM, Document — change how the document is actually parsed, not merely how the app complains about it.</p>
<p>Each document opens in its own tab, which keeps its reading place, its Back and Forward history and its check results. A link to another Markdown file opens it in the app, at the linked heading. A sidebar table of contents highlights the section you are reading, Find highlights matches and steps through them, zoom runs from 50 to 200% and persists between sessions, and local images resolve properly. When another editor saves the file, the preview reloads and keeps your place. <strong>File &gt; Open Folder</strong> adds a sidebar listing a folder&rsquo;s Markdown and text files; it only browses.</p>

<h2>The full check</h2>
<p>Some checks run every time a document opens: missing images, broken relative links, unclosed blocks and missing reference definitions are listed with their line straight away. The full check goes further, into the things that make Markdown travel badly:</p>
<ul>
  <li><strong>Flavor and portability</strong> — superscripts, footnotes, task lists, strikethrough, definition lists, admonitions, custom heading IDs, TeX-style maths delimiters.</li>
  <li><strong>Structure</strong> — multiple H1s, repeated heading text, skipped heading levels, heading markers missing their space.</li>
  <li><strong>Lists</strong> — suspicious indentation, mixed markers, missing spaces, and Unicode bullets that look like lists but are not.</li>
  <li><strong>Links and footnotes</strong> — missing, duplicate and unused definitions; malformed inline link and image syntax.</li>
  <li><strong>Code and malformed source</strong> — unclosed fences, and the other cases where one broken block quietly swallows the rest of the file.</li>
  <li><strong>Tables</strong> — raw HTML tables and suspicious pipe-table structure.</li>
  <li><strong>Raw HTML</strong> — risky tags, and inline attributes that many hosts strip.</li>
  <li><strong>Encoding and copied text</strong> — invisible Unicode characters and the wrapping patterns that PDF, OCR, email and chat-copy workflows leave behind.</li>
</ul>

<h2>Cleanup that does not overwrite anything</h2>
<p>Cleanup changes only the lines that need one of the fixes you select — heading and list markers missing their space, fake Unicode bullets, invisible spacing and control characters, trailing spaces, repeated blank lines and a few consistency fixes. It does not reformat the rest of the document, and it leaves code, maths, raw HTML and front matter as written. Apart from the marker and bullet repairs, which exist to change the rendering, a fix that would alter how the document renders is skipped and listed instead. A separate repair handles simple mojibake — text garbled by being decoded with the wrong encoding — and lists every line it changed.</p>
<p>Neither touches the file on disk. They update the preview and the in-memory document so you can read the result first, with a summary in the lower pane and a saveable cleanup log. If you want to keep it, you save or export it. If changes exist only in memory, the app asks before you close the tab, follow a link or quit.</p>

<h2>Handing it on</h2>
<p>Export as Markdown writes the text exactly as it is. Export as HTML writes a single self-contained file with the maths already rendered and local images embedded. Export as Word turns formulas into Word equations, and Export as PDF writes a PDF directly. Printing always uses the light palette, so a dark preview prints as dark text on white.</p>

<h2>Guardrails</h2>
<p>Large documents raise a warning, expensive automatic resource checks are skipped, and files above the safe open limit are blocked rather than allowed to hang the window. Raw HTML in the source is sanitized before preview and export, links never run programs, and web images are blocked, so a document from somewhere else cannot execute anything or quietly load anything. Saving keeps the file&rsquo;s encoding, byte order mark and line endings, and asks first if the file changed on disk.</p>
<p>The app goes to the internet for one thing only: Mermaid, the library that draws diagrams. It is not included, and the app asks before downloading it — about 3.6&nbsp;MB, once, checked before use. Without it, diagrams are shown as their source text.</p>

<h2>What it does not do</h2>
<div class="compare">
  <p class="compare-label">Instead of</p>
  <p><strong>Being a Markdown editor.</strong> The Source and Split views, with spell checking and a Save button, are there to correct the problems the checks find. There is no formatted editing, no new-document command and no file management. To write, use an editor: the preview here reloads when it saves.</p>
  <p><strong>Reformatting your file.</strong> Cleanup touches only the lines with a problem, and exporting as Markdown writes your text unchanged, so a fix never arrives with a page of unrelated changes.</p>
</div>
HTML
;;
bakmil-metro) cat <<'HTML'
<h2>What it is for</h2>
<p>The Bakmil ↔ Nərimanov shuttle runs on its own timetable, and the question anyone standing on the platform has is the same one every time: when does the next one leave? That question deserves an answer in one screen, immediately, on a phone with poor reception — not an app to install, an account to make, or a page that loads a carousel first.</p>
<p>Open it and the next departures are already on screen. That is the entire product.</p>

<h2>How the schedule stays current</h2>
<p>The timetable is refreshed automatically once a day from Baku Metro&rsquo;s own scheduling endpoint. That endpoint is undocumented and unofficial — it was found by inspecting the operator&rsquo;s own site, not published as an API — which shapes how the update is handled.</p>
<p>If the source ever stops returning valid data, the job does not publish what it got. The previously published schedule is left exactly as it was and the failure is recorded separately, so the app keeps showing the last known-good timetable rather than an empty screen or invented times. Stale but true beats fresh and wrong when someone is deciding whether to run for a train.</p>

<h2>Built small on purpose</h2>
<p>Plain HTML, CSS and JavaScript, with no framework and no build step. The update script has no third-party dependencies at all — it runs on Node&rsquo;s built-ins — so there is no dependency tree to audit and nothing to go stale in the background. It installs as a progressive web app if you want it on a home screen, and works as an ordinary page if you do not.</p>

<h2>What it does not do</h2>
<div class="compare">
  <p class="compare-label">Instead of</p>
  <p><strong>Asking who you are.</strong> No account, no login, no analytics, no tracking. The app does not know or care who is looking at it.</p>
  <p><strong>Claiming to be official.</strong> Bakı Metropoliteni is not affiliated with this project and does not endorse it. The schedule comes from their data; the app carries that disclaimer in plain sight rather than implying an endorsement it does not have.</p>
</div>
HTML
;;
apk-finder) cat <<'HTML'
<h2>What it is for</h2>
<p>Many Chinese-market vehicles ship an Android-based infotainment system with no Google Play Services, no Play Store, and no consistent alternative. The same is true of degoogled phones and plenty of custom ROMs. Without the Play Store, finding an APK is only part of the problem: an app may still depend on Google services or require hardware features your head unit lacks.</p>
<p>APK Finder detects what is really on your device and checks each app against that. It runs on Android 8.0 or later, needs no root and does not require Google Play Services or an account. Your device must allow installation of apps from outside its app store; some car manufacturers restrict this.</p>
<p>Individual vehicle models and firmware may behave differently; compatibility estimates are not a guarantee that an app will run.</p>

<h2 id="quick-start">Quick start</h2>
<ol>
  <li>With the vehicle parked, check the Android version and whether your head unit permits installation from outside its app store.</li>
  <li>Get APK Finder from the official download page when a public build is available. Open the APK on the device and confirm Android&rsquo;s installer prompts.</li>
  <li>Search for an app, open its details and review the preliminary compatibility result.</li>
  <li>Download the chosen version, review the APK inspection results and confirm installation only if you are satisfied with the findings.</li>
</ol>
<p>Read the <a href="apk-finder-install-guide.html">guide to installing Android apps on a car without Google Play</a> for detailed steps and troubleshooting.</p>

<h2>It profiles the device first</h2>
<p>The first time it needs to, it profiles the hardware: Android version, CPU architecture, display, hardware features, and crucially which service framework is actually present — Google Play Services, the Play Store, microG, Huawei Mobile Services, or none at all. That profile is stored locally, can be re-detected on demand, and can be exported as a diagnostic to clipboard or file. Every compatibility answer afterwards is measured against that real device rather than an assumed one.</p>
<p>On supported head units it will also make a best-effort attempt to identify the vehicle model and infotainment software version, and show it at the top of the app. When it cannot, it stays silent and blocks nothing.</p>

<h2>Searching several sources at once</h2>
<p>It searches F-Droid, IzzyOnDroid and APKPure together, merging results for the same app into a single card so you compare versions rather than hunt across three interfaces. All three are on when you first install the app. Each source can be switched off independently in Settings if you would rather not use it.</p>

<h2>Keeping apps up to date</h2>
<p>The Updates screen lists apps you installed that have a newer compatible version in the sources you have enabled. It checks only when you open it. APK Finder can also download and install its own new versions, for devices without a browser.</p>

<h2>Compatibility, checked twice</h2>
<p>The first check is <strong>preliminary</strong>, built from repository metadata and shown before you download anything, so an obviously incompatible build can be ruled out immediately. The second is a more detailed check of the actual downloaded standard APK against your Android version, CPU architecture, hardware features and system libraries. Split-package bundles get the same checks when you tap Install.</p>

<h2>The Google-dependency report</h2>
<p>This is the part built specifically for devices without Google. A downloaded APK&rsquo;s manifest is checked for references to Play Services and Firebase, and the overall result says, for example, that some features may not work. An inspection screen names each Google service found — such as Maps, Sign-In, Play Integrity, Billing, push messaging, location or Cast — with a low, medium or high impact rating and what may be affected. It is an estimate: it does not tell you for certain what will stop working.</p>

<h2>Downloading and installing</h2>
<p>Downloads stream with progress and can be cancelled, and each file is checked by SHA-256 against the hash its repository published. APKPure publishes no hash, so for its files APK Finder says that nothing confirms the file is genuine and asks before a new install. Split-APK bundles (XAPK, APKS and unencrypted APKM) install directly, except those with separate game data. Installation hands off to Android&rsquo;s standard package installer — no root, no silent install — and reports the real completion status rather than assuming success.</p>

<h2>Built for a dashboard</h2>
<p>Content is centred and width-capped instead of stretching across a very wide landscape display, and touch targets are larger than Android&rsquo;s defaults. This is an app used at arm&rsquo;s length, on a screen bolted into a dashboard, often without anything resembling a precise pointer.</p>

<h2 id="compatibility">Tested devices and vehicle compatibility</h2>
<p>The following record combines the published APK Finder 0.25.0 release README with owner-reported vehicle testing. Results apply to the tested configuration only; Android version or vehicle brand alone does not establish compatibility.</p>
<div class="tablewrap">
  <table class="roster">
    <thead><tr><th scope="col">Device or environment</th><th scope="col">Reported test status</th></tr></thead>
    <tbody>
      <tr><td data-label="Device">Leopard 7</td><td data-label="Test status">Owner-reported testing; Android version, firmware and detailed results not recorded here</td></tr>
      <tr><td data-label="Device">Android 13 without Google services</td><td data-label="Test status">Reported as tested in the 0.25.0 release README; the 0.24.1 test used an emulator, not a vehicle</td></tr>
      <tr><td data-label="Device">Android 14</td><td data-label="Test status">Not tested for this release</td></tr>
      <tr><td data-label="Device">Other BYD DiLink head units</td><td data-label="Test status">Not tested according to the 0.25.0 release README</td></tr>
      <tr><td data-label="Device">Other Chinese-market car head units</td><td data-label="Test status">No model-specific test results reported</td></tr>
    </tbody>
  </table>
</div>
<p>Best-effort model identification on some head units is not evidence that APK Finder has been tested on that vehicle. When reporting a successful or failed installation, include the model, year, market, Android and firmware versions, and whether search, download and installation worked. Do not include VINs or personal data.</p>

<h2 id="faq">Frequently asked questions</h2>
<h3>Does APK Finder replace Google Play Services?</h3>
<p>No. It searches alternative repositories and checks an app against your device; it does not install or emulate Google services.</p>
<h3>Can it install apps on a locked car head unit?</h3>
<p>Only if your vehicle already permits third-party APK installation. APK Finder uses Android&rsquo;s installer, does not root the system and does not unlock manufacturer restrictions.</p>
<h3>Does a compatible result guarantee an app will work?</h3>
<p>No. A check can identify known technical requirements but cannot exercise every feature of an app. Read any Google-dependency warnings before installing.</p>
<h3>Does it need the internet or a Google account?</h3>
<p>Internet access is needed to retrieve repository catalogues and APK files. APK Finder itself does not require a Google account; the apps you choose may have separate account requirements.</p>
<h3>What if an app is not listed or fails to install?</h3>
<p>Check enabled repositories, available versions and the APK inspection result. The <a href="apk-finder-install-guide.html#troubleshooting">installation troubleshooting guide</a> covers common causes.</p>

<h2>Non-negotiables</h2>
<div class="compare">
  <p class="compare-label">By design</p>
  <p><strong>No Google anywhere in its own dependency graph.</strong> No Play Services, Firebase, Sign-In, Maps SDK, Play Billing, Play Integrity or Analytics. A tool for Google-free devices that itself depends on Google would be a contradiction.</p>
  <p><strong>Nothing is sent to us.</strong> No telemetry, no analytics, no ads. All compatibility analysis and APK inspection run entirely on the device. The app contacts the sources you enable; while APKPure is on, it receives your search terms and, when you open Updates, the names of some installed apps. The <a href="privacy.html#apk-finder">privacy policy</a> has the details.</p>
  <p><strong>Warnings cannot be globally silenced.</strong> Google-dependency and signature-mismatch warnings can only be overridden per download, deliberately, by you. There is no setting that turns them all off and lets you forget.</p>
</div>
HTML
;;
pdf-classifier) cat <<'HTML'
<h2>What it is for</h2>
<p>OCR is the expensive step in any document pipeline — whether the cost is per-page cloud pricing, GPU time, or an afternoon of someone&rsquo;s attention. In most real archives a large share of the PDFs already carry a perfectly good text layer and need no OCR at all, while others carry one that looks present and is quietly useless. Sorting those apart by hand does not scale, and guessing wrong is expensive in both directions: OCR everything and you pay for work already done; trust the text layer blindly and you extract garbage.</p>
<p>PDF Classifier is the step before the expensive step. Point it at a file or a folder, and it tells you, page by page, which pages need OCR and which do not — then gets out of the way.</p>

<h2>How it decides</h2>
<p>&ldquo;Does this PDF have a text layer?&rdquo; is the wrong question — plenty of PDFs have one that is unusable. Each page is judged on the things that actually predict whether extraction will work:</p>
<ul>
  <li><strong>Text density</strong>, measured against the space the page actually occupies.</li>
  <li><strong>Artifacts</strong> — <code>(cid:123)</code> sequences, replacement characters, mojibake from a bad encoding.</li>
  <li><strong>Script consistency</strong>, so a page that drifts between alphabets is caught.</li>
  <li><strong>Bounding-box coverage</strong> and <strong>reading order</strong>, which is where a technically-present text layer usually fails.</li>
</ul>
<p>The result is a per-page and per-document verdict, and a <strong>recommended processing mode</strong> that downstream tooling can route on directly, rather than a coarse yes-or-no flag. A document is rarely uniformly good or bad, and the per-page verdict is what lets you OCR six pages of a two-hundred-page report instead of all of it.</p>

<h2>Where the verdict lives</h2>
<p>By default the summary is written back into the PDF itself as namespaced XMP metadata, with a compact DocInfo fallback and roundtrip verification. That makes the file self-describing: whatever moves it next can read the decision without a companion file to lose or a database to query. Re-embedding replaces the previous block in place rather than leaving stale classification data beside it.</p>
<p>Embedded metadata is checked against a content fingerprint before it is trusted, so a PDF that was re-saved after classification is never silently treated as already classified — the one failure mode that would quietly corrupt a routing decision.</p>
<p>Alongside that, every scan writes run-level JSONL and CSV reports and records itself in a local SQLite history that survives deleting or moving a run&rsquo;s output folder. Sidecar JSON is available but off by default, and when enabled its location is explicit rather than assumed. CSV exports carry a UTF-8 byte-order mark, so Excel renders Cyrillic and Azerbaijani text instead of guessing the system codepage.</p>

<h2>The desktop application</h2>
<p>The app opens by asking which of two jobs you are doing, before the database is touched at all.</p>
<p><strong>The regular application</strong> has seven tabs. <em>Dashboard</em> shows all-time and last-run statistics with clickable drilldowns straight into filtered results. <em>Scan</em> runs a folder, recursively, with excludes. <em>Results</em> filters, searches, exports and offers a context menu, with per-row columns for classification source, completeness and sidecar write status, and tinting for dry runs. <em>PDF Detail</em> gives a per-page table, a page preview, a provenance summary, and a three-way human-review override that persists. <em>Metadata</em>, <em>Settings</em> and <em>Logs</em> complete it, with settings separating appearance and persistence from classification thresholds. Single-file actions run on a background thread, so the window never freezes mid-scan.</p>
<p><strong>Quick One-File Classification</strong> does exactly one PDF with no database involved — no connection, no migration, no run recorded, no effect on the dashboard or history. It reuses the same classifier, the same review interface and the same metadata schema as the full workflow, and stamps its output so it stays import-ready if you later decide it belongs in the record.</p>

<h2>Also a command line and a library</h2>
<p>Everything the interface does is available from the CLI — classify one file, scan a tree, read, verify or embed metadata, set a human override — and a small Python API exposes the routing decision to downstream OCR tools directly, so the classifier can sit inside a pipeline rather than in front of a person.</p>

<h2>Languages</h2>
<p>Language reporting is deliberately narrow. English, Russian and Azerbaijani are reported as document languages; mixed documents among them are expected rather than penalised, and formula symbols are treated as scientific notation rather than as language text. Other scripts are used as artifact and unsupported-script diagnostics, but are never claimed as supported OCR routes — a claim the tool cannot honestly make is worse than no claim.</p>

<h2>What it deliberately does not do</h2>
<div class="compare">
  <p class="compare-label">Instead of</p>
  <p><strong>Bundling an OCR engine and an opinion.</strong> It performs no OCR and depends on no OCR engine — not Tesseract, PaddleOCR, MinerU or anything else. It produces a routing decision; you keep the choice of what acts on it, and you can change that choice later without reclassifying.</p>
  <p><strong>Rewriting your source files without being asked.</strong> Metadata embedding is on by default in the desktop app&rsquo;s settings and off by default on the CLI&rsquo;s scan command unless you explicitly ask for it. Nothing else in a source PDF is touched.</p>
</div>
HTML
;;
find-similar-photos) cat <<'HTML'
<h2>What it does</h2>
<p>Select photographs in the Library and run <strong>Library &gt; Plug-in Extras &gt; Find Similar
   photos (histograms)</strong>. Enter a similarity threshold — 0.7 to 0.9 suits most catalogs, and
   1.0 finds near-exact duplicates — and each group of similar photographs is placed in its own
   collection inside a <strong>Similars</strong> collection set. Files in a format the comparison
   cannot read are listed first, and you decide whether to continue without them.</p>
<p>Every pair of photographs inside a group meets the threshold. Two pictures are not grouped just
   because each resembles a third one in a different way, which is how similarity grouping
   usually drifts into nonsense on a large selection.</p>

<h2>Similar, not identical</h2>
<div class="compare">
  <p class="compare-label">Instead of</p>
  <p><strong>Matching checksums and calling it duplicate detection.</strong> A checksum finds byte-identical files, which is the easy half of the problem and rarely the half you have. Two exports at different sizes, a re-edit, the same frame from a burst — none of those match on bytes, and all of them are what you actually want grouped. Comparing colour histograms, then rejecting pairs whose coarse structure does not agree, finds them without grouping every photograph that merely shares a colour cast.</p>
</div>

<h2>What it changes</h2>
<p>Collections, and nothing else. It never writes photo metadata and never modifies an image file.
   Running it again offers to replace the previous <strong>Similars</strong> set.</p>

<h2>Status, stated plainly</h2>
<p>The comparison runs in a native helper bundled inside the plugin, built from C++ against
   OpenCV, libheif and LibRaw, because pixel comparison across a large selection is not work for
   Lightroom&rsquo;s scripting runtime. That helper is currently built for <strong>Apple Silicon
   Macs only</strong>, and it still loads part of its image-library stack from Homebrew at run
   time: it works on a Mac with Homebrew&rsquo;s <code>opencv</code>, <code>libheif</code> and
   <code>libraw</code> installed, and is expected to fail on one without them.</p>
<p>Tested in Lightroom Classic on a Mac. The progress bar is an estimate, and cancelling does not
   stop a comparison already under way.</p>

<h2>Licensing</h2>
<p>The plugin&rsquo;s own code is licensed under Apache&nbsp;2.0. For HEIC and RAW support it bundles
   libheif and libde265, which are LGPL, LibRaw, which is LGPL or CDDL, and the x265 encoder, which is
   <strong>GPL&nbsp;2.0</strong>. The GPL is not compatible with Apache&nbsp;2.0 for redistribution as
   one combined work, and each bundled library keeps its own licence in any copy you receive.</p>
HTML
;;

photo-statistics) cat <<'HTML'
<h2>What it reports</h2>
<p>Run <strong>Library &gt; Plug-in Extras &gt; File type statistics on selection</strong>. A
   dialog counts the selection by kind — total, RAW, HEIC, the formats the similar-photo
   comparison can read, and everything else — and lists the extensions it found. The counts come
   from file extensions, so they describe what the files say they are.</p>

<h2>The HEIC check</h2>
<p>Tick <strong>Check for corrupted HEIC files</strong> and every selected <code>.heic</code> or
   <code>.heif</code> file is opened with libheif and asked for its primary image. Files that fail
   are added to a collection named <strong>CorruptedHIEC</strong>. Later runs add to that collection
   rather than replacing it, and the plugin writes nothing else to the catalog or to the files.</p>
<div class="compare">
  <p class="compare-label">Instead of</p>
  <p><strong>Promising to find every damaged file.</strong> The check catches files that are no longer valid HEIC containers. A file whose header survived but whose image data was cut short still passes — that was tested against a real truncated file — so a clean result means the container is intact, not that every pixel is.</p>
</div>

<h2>Status, stated plainly</h2>
<p>The HEIC check uses a native helper built for <strong>Apple Silicon Macs</strong>, and the
   plugin is Mac-only. It has been tested in Lightroom Classic on a Mac.</p>

<h2>Licensing</h2>
<p>The plugin&rsquo;s own code is licensed under Apache&nbsp;2.0. Its HEIC helper bundles libheif and
   libde265, which are LGPL, and the x265 encoder, which is <strong>GPL&nbsp;2.0</strong>. The GPL is
   not compatible with Apache&nbsp;2.0 for redistribution as one combined work, and each bundled
   library keeps its own licence in any copy you receive.</p>
HTML
;;

capture-year-check) cat <<'HTML'
<h2>What it checks</h2>
<p>Select photographs and run <strong>Library &gt; Plug-in Extras &gt; Check Capture Year vs
   Folder</strong>. Each photograph&rsquo;s capture year is compared with the folder it sits in,
   below a root you choose: a folder named <code>Photos</code> by default, or an exact path.
   <code>Photos/1993</code>, <code>Photos/1990s</code> and <code>Photos/1990s/1993</code> are all
   recognised, and optionally folders such as <code>1993 Vacation</code>. A month check for
   <code>YYYY-MM</code> folders and a tolerance of up to a week around New Year are both
   available.</p>
<p>Results go into one collection set the plugin owns: a collection for each kind of mismatch,
   such as <em>Folder 1993 – Metadata 1995</em>, and others for photographs with no capture date,
   outside the root, or in a folder it could not interpret.</p>

<h2>Careful about scope</h2>
<div class="compare">
  <p class="compare-label">Instead of</p>
  <p><strong>Treating no selection as the whole catalog.</strong> When nothing is selected, Lightroom hands a plugin every photograph in the filmstrip. This one notices and stops, and it asks you to confirm the count before it starts.</p>
  <p><strong>Updating results as it goes.</strong> Results change only after a complete scan, in one catalog operation; cancel, or hit an error, and they stay exactly as they were. Photographs from earlier scans keep their results, so a large library can be worked through a folder at a time.</p>
</div>

<h2>What it never changes</h2>
<p>Capture dates, or any other metadata. Dates are read from the raw metadata fields, never parsed
   from locale-formatted display strings, and the only things written are the plugin&rsquo;s own
   collections. A collection set with the same name that the plugin did not create is left
   alone.</p>

<h2>Status, stated plainly</h2>
<p>Pure Lua with no native helper, written for Lightroom Classic on both macOS and Windows against
   SDK 12 with a minimum of SDK 10. It has been tested in Lightroom Classic on a Mac, and its logic
   is also covered by automated tests that run outside Lightroom. It has <strong>not yet been
   tested on Windows</strong>.</p>
HTML
;;

face-assistant) cat <<'HTML'
<h2>How it works</h2>
<p>One menu item, <strong>Library &gt; Plug-in Extras &gt; Face Assistant…</strong>, opens a
   console that stays beside the Library and follows your selection. From there you find faces in
   the selected photographs, import the person keywords your catalog already carries as a starting
   point, review unnamed faces — one known person at a time, ranked by resemblance, or in
   similarity groups you can name together — and apply the confirmed names.</p>
<ul>
  <li><strong>No selection, no scan.</strong> There is no background pass over the whole catalog.</li>
  <li><strong>It learns only from faces you confirm.</strong> A group action applies to exactly the faces ticked when you press it, and the last one can be undone.</li>
  <li><strong>Names are compared sensibly.</strong> Accents and case are folded for Latin letters, so <em>Zoe</em> and <em>Zoë</em> are one person — but not for Cyrillic, where the mark is what separates two different letters.</li>
  <li><strong>A read-only keyword check</strong> reports person keywords that look like duplicates of each other.</li>
</ul>

<h2>Your keywords stay yours</h2>
<div class="compare">
  <p class="compare-label">Instead of</p>
  <p><strong>Inventing its own names and hierarchy.</strong> It works with the person keywords already in Lightroom&rsquo;s Keyword List, and never creates, renames or deletes one. Names reach your photographs only when you press <strong>Apply confirmed names</strong>, and only as keywords you chose. Taking a wrongly imported name off a photograph is a separate action that asks first.</p>
</div>

<h2>Where the data lives</h2>
<p>Everything runs on your Mac. The plugin makes no network requests: the model download buttons
   open the model pages in your browser, and you place the files yourself. The people it knows and
   their face data are kept in a local database in your user Library folder, shared across your
   catalogs, with backups beside it. That database holds face embeddings — biometric data about
   the people in your photographs — so treat an export of it as carefully as the photographs
   themselves.</p>

<h2>Status, stated plainly</h2>
<p>Version 0.3 is an early release for Lightroom Classic 15 and later, on <strong>Apple Silicon
   Macs only</strong>, running on the CPU, and it has been tested in Lightroom Classic on a Mac. Its
   matching thresholds have not been measured against a benchmark set, so treat every proposed
   match as a suggestion to review. It is not yet signed or notarised.</p>
<h2>Licensing</h2>
<p>The plugin is licensed under Apache&nbsp;2.0. No model weights are included: the default models
   are published under the MIT and Apache&nbsp;2.0 licences, and an optional alternative backend uses
   weights released <strong>for non-commercial research only</strong>, which you would be bound by if
   you chose it.</p>
HTML
;;

ocr-bench) cat <<'HTML'
<h2>What it is for</h2>
<p>Scientific papers rarely give up their text cleanly. Columns interleave, tables collapse, formulas turn to noise and scanned pages have no text at all. A retrieval library built on that output inherits every mistake.</p>
<p>Scientific OCR Bench reads each PDF with the engine you choose, checks the result, lets you correct it against the page, and exports what is ready.</p>

<h2>What it does</h2>
<ul>
  <li><strong>Four ways to read.</strong> The PDF&rsquo;s own text layer, MinerU, Surya 2 or Chandra 2. You choose for each run; no engine is picked for you.</li>
  <li><strong>A plan before the run.</strong> Each document&rsquo;s pages, which of them are scans, duplicates on request, and where the results will go.</li>
  <li><strong>Structured output.</strong> Canonical JSON, Markdown, figure and table crops and a quality report for each document, with embedding-ready records for those that pass the checks.</li>
  <li><strong>Review against the page.</strong> Every text block is boxed and quality problems are listed, blocking ones first. Text, boxes and captions can be corrected.</li>
  <li><strong>Careful export.</strong> Only documents marked ready are copied unless you say otherwise, and each is checked again first.</li>
  <li><strong>A command line too.</strong> What the application runs can be repeated as a command.</li>
</ul>

<h2>What gets written</h2>
<div class="compare">
  <p class="compare-label">Instead of</p>
  <p><strong>Editing the last result.</strong> Every run, update and correction writes a new version and leaves earlier ones unedited. The three newest are kept unless you change that.</p>
</div>
<p><strong>A run writes into your source PDFs by default</strong>: it saves its page check inside each file. Turn that off for a read-only or shared folder.</p>

<h2>Status, stated plainly</h2>
<p>Under active development and run from source; there is no installer. The OCR engines are set up for Windows. MinerU and Surya 2 can run without a usable GPU, very slowly. Chandra 2 needs an NVIDIA GPU with about 12&nbsp;GiB free, and Docker Desktop. macOS support is experimental: the other engines are not qualified there, and a fault in the Qt framework can crash the application while a screen reader is reading one of its tables.</p>
<p>Check the tables that matter. Surya 2 can run together the two values of a stacked table cell into a number that is not in the document. Pages with several columns read from the PDF&rsquo;s text layer can come out in the wrong order without the quality check noticing.</p>

<h2>Licensing</h2>
<p>The application is licensed under Apache&nbsp;2.0 and includes the Chandra inference code, also Apache&nbsp;2.0, unchanged. Model weights are not included and carry their own terms:</p>
<ul>
  <li><strong>Chandra 2 and Surya 2</strong> use modified OpenRAIL-M licences. Apart from personal or research use, they <strong>do not permit use</strong> by an organisation above a revenue or funding figure &mdash; US$2&nbsp;million for Chandra, US$5&nbsp;million for Surya &mdash; and they bar anyone competing with the models&rsquo; publisher, Datalab. They also ask for attribution and extend their terms to the models&rsquo; output.</li>
  <li><strong>MinerU</strong> has its own licence: Apache&nbsp;2.0 with added terms, including a separate commercial licence for very large businesses.</li>
</ul>
<p>The application asks you to accept the Chandra or Surya licence before the first run with that engine; the command line does not ask. Check the terms before using a model for work.</p>
HTML
;;

vcf-duplicates) cat <<'HTML'
<h2>What it is for</h2>
<p>Address books exported from Outlook, iCloud and Google carry notes and links no other application wants, and combining two exports leaves the same people twice.</p>

<h2>What it does</h2>
<ul>
  <li><strong>Finds duplicates</strong> by e-mail address, by a telephone number where the names do not contradict each other, or by a matching name and organization. A name on its own groups nobody.</li>
  <li><strong>Merges field by field</strong> and shows the merged card before you accept it. You can also merge contacts you picked yourself.</li>
  <li><strong>Cleans by rule</strong>, with ready-made sets for Outlook, Apple Contacts and Google Contacts. It counts what a cleanup would change before you apply it.</li>
  <li><strong>Edits and combines.</strong> Change a card by field or as raw text, delete contacts, or append a second file to the open one.</li>
  <li><strong>Points out problems</strong> such as cards with no name, malformed addresses and photos that are broken or too large, and can shrink or remove photos.</li>
</ul>
<p>It reads vCard 2.1, 3.0 and 4.0 files.</p>

<h2>What saving does</h2>
<div class="compare">
  <p class="compare-label">Instead of</p>
  <p><strong>Rewriting every card.</strong> What you did not touch is written back as it was, in the file&rsquo;s own encoding and line endings. The file is replaced only once the new copy is complete, and every edit can be undone.</p>
</div>
<p><strong>Save writes over the file you opened.</strong> Work on a copy, or use Save As, until you are happy with the result.</p>

<h2>Status, stated plainly</h2>
<p>Still in development. The current version is run from source with <code>uv</code>; there is no installer. It is written for macOS and Windows, but has been built and tested on macOS only and <strong>has not been run on Windows</strong>. It is licensed under Apache&nbsp;2.0 and uses the Qt framework under the LGPL.</p>
HTML
;;

restore-missing-photos) cat <<'HTML'
<h2>What it is for</h2>
<p>Lightroom records where every photograph lives. Move the files with Finder, restore from a backup to a different path, or swap a drive letter, and the catalog is left pointing at places nothing exists — every affected photo marked missing, all its edits and metadata intact but detached from any actual pixels.</p>
<p>The files usually still exist. They are on the backup drive, or the NAS, or the old disk in a drawer. What is missing is the correspondence between the catalog&rsquo;s expected path and where the file actually sits now. This plugin rebuilds that correspondence and, if you want, copies the files back to the paths the catalog already expects — so no relinking is needed afterwards.</p>

<h2>The workflow</h2>
<p>Use Lightroom&rsquo;s own <strong>Find All Missing Photos</strong>, select what you want to recover, and run the plugin. It shows the paths the catalog is expecting, and optionally saves them to a text file for reference. Then you point it at a folder that might contain replacements — a backup drive, a NAS share, an old export — and it scans.</p>
<p>The selection is captured when the workflow starts and held for its whole duration, so it survives you clicking around in Lightroom mid-scan. It is discarded when the workflow ends.</p>

<h2>Indexing, and why it counts rather than estimates</h2>
<p>Indexing walks the chosen folder once. There is deliberately no preliminary counting pass, because counting the tree takes about as long as indexing it and would nearly double the wait for a progress bar. So the dialog shows a running count — <em>Indexing files… (1,250 indexed)</em> — rather than a percentage it would have to invent. It can be cancelled, and a cancelled index is discarded rather than half-used.</p>
<p>Each folder&rsquo;s index is kept in memory for the rest of the Lightroom session. Scanning the same share again — including on a later <em>Search Another Folder</em> pass — reuses it instead of walking the tree a second time. Nothing is written to disk, and a plugin reload or a Lightroom restart always forces a fresh scan.</p>
<p>Because a reused index describes the folder as it was earlier, every match is verified to still exist immediately before it is accepted. One that has since moved is dropped from the index so it is not offered again, and the results report how many were caught that way.</p>

<h2>When something goes wrong</h2>
<p>If the source disk or NAS share disconnects part-way through, you get an explicit <strong>Indexing Failed</strong> error with a path to the error log — not a generic Lightroom task failure, and not a results screen full of &ldquo;not found&rdquo; that looks like a completed scan. An incomplete index is never treated as a finished one. That distinction is the difference between retrying a scan and wrongly concluding your backup does not have the files.</p>

<h2>Duplicates</h2>
<p>When several files match one missing photo, you choose how it behaves: <strong>manual review</strong>, where you decide each case, or <strong>first match</strong>, where it takes the first and keeps moving. The active mode is shown in the folder-picker title before every scan, so it is never a surprise, and it can be changed from the plugin&rsquo;s menu or from Plug-in Manager — both read and write the same setting.</p>

<h2>What it does not do</h2>
<div class="compare">
  <p class="compare-label">Instead of</p>
  <p><strong>Touching your catalog.</strong> The plugin copies files into place. It does not rewrite catalog paths, edit metadata, or modify the originals it finds.</p>
  <p><strong>Searching anything you did not point it at.</strong> It reads the folders you choose and the photos you selected, and nothing else.</p>
</div>
HTML
;;
location-caption) cat <<'HTML'
<h2>What it is for</h2>
<p>A GPS-tagged photograph knows its coordinates, and reverse geocoding will happily turn those into a city. But &ldquo;Paris&rdquo; is not what the picture is of — the picture is of the Eiffel Tower. The useful name is almost always more specific than the administrative one, and it is exactly the name that is hardest to remember six months later when you are captioning a trip.</p>
<p>This plugin reads a photograph&rsquo;s position, asks OpenStreetMap what is actually at that spot, and proposes the specific landmark — monument, museum, hotel, archaeological site, park — for you to approve.</p>

<h2>How it decides</h2>
<p>Photographs are grouped into coordinate clusters first, so a series shot around one site is looked up once rather than once per frame. Everything within the configured radius — 500 m by default — is considered together, then ranked so that a specific landmark outranks the complex containing it, which outranks the surrounding city, <em>when the evidence supports it</em>. That last clause matters: the ranking is evidence-led, so an ambiguous position produces an honest set of candidates rather than a confident wrong answer.</p>

<h2>Nothing is written until you approve it</h2>
<p>Every suggestion goes through a review dialog. Accept it, pick a different candidate, edit the text yourself, or exclude the photograph entirely. Only then is anything written.</p>
<p>What gets written is deliberately narrow: the approved place goes to Lightroom&rsquo;s <strong>Sublocation</strong> field, and you choose whether it replaces the existing value or is appended to it. Caption, City, State/Province, Country, ISO country code, title, keywords, copyright, capture time and GPS are all left alone. Nothing is written to your original files or to XMP sidecars.</p>

<h2>What leaves your machine</h2>
<p>Before the first lookup, the plugin shows a one-time disclosure. GPS coordinates from the selected photographs are sent to the configured geocoding service to retrieve place names — that is the whole point of the tool and it cannot work otherwise. Image files, thumbnails, filenames, captions and your identity are never sent. Requests are throttled and cached to stay within the public services&rsquo; usage policies.</p>

<h2>Where it currently stands</h2>
<p>Everything testable outside a running Lightroom process is implemented and unit tested — candidate ranking, metadata formatting, caching, provider clients, coordinate grouping — including tests against real captured responses from the live geocoding services. The modules that talk to Lightroom itself are written against the documented, long-stable Lightroom Classic SDK, but have not been fully exercised inside Lightroom.</p>
<p>That is why this is listed as a beta, and why the honest advice is to run it against a disposable test catalog first. The plugin never touches anything beyond your current selection either way, but a plugin that writes metadata deserves to earn trust on a catalog you can throw away.</p>

<h2>What it does not do</h2>
<div class="compare">
  <p class="compare-label">Instead of</p>
  <p><strong>Captioning your library unattended.</strong> There is no bulk mode that writes without review. Every photograph is approved individually, because a plausible wrong landmark is worse than no landmark.</p>
  <p><strong>Sending your photographs anywhere.</strong> Coordinates go out. Images never do.</p>
</div>
HTML
;;
geocrawler) cat <<'HTML'
<h2>What it is for</h2>
<p>Exploration data accumulates faster than anyone catalogs it. A project folder inherited from a partner, a drive returned by a contractor, or twenty years of a company&rsquo;s own work all arrive as the same thing: a file tree nobody can characterise without opening it. How much of this is seismic? How many wells? Is this the same survey as that one, under a different name? Which of these files claim a coordinate system, and should we believe them?</p>
<p>Geocrawler answers those questions by reading the data rather than the folder names. It crawls the tree, categorises what it finds, opens the headers, and produces a report you can hand to someone else.</p>

<h2>What it reads</h2>
<ul>
  <li><strong>SEG-Y</strong> — binary and textual headers, geometry, survey metadata, and the byte layouts that vary between vendors more than the standard suggests they should.</li>
  <li><strong>LAS well logs</strong> — curves, headers and well identification, with format and status reported separately so an unsupported LAS 3.0 file is distinguishable from a supported file that failed to read.</li>
  <li><strong>Coordinate reference systems</strong> — detected from the data, with EPSG codes and project context where they can be established.</li>
</ul>

<h2>Duplicates</h2>
<p>Duplicate detection works at file level and at folder level. The folder-level check is the one that earns its keep: it is common to find the same survey delivered twice into differently named directories, and comparing content rather than names is what surfaces it. That is usually the single largest reclaimable chunk of a repository.</p>

<h2>Cleaning up</h2>
<p>Geocrawler can also delete what it finds: the duplicate copies you tick, and temporary and backup files from their own tab. Dry-run is on by default, so nothing is removed until you turn it off. Each item is checked against the scan again before it goes. Among duplicates at least one verified copy is always kept, and groups matched by size alone cannot be deleted.</p>
<p>Deletions go to the Recycle Bin by default, so they can be undone. Network shares often have no Recycle Bin, and then nothing is deleted. Turning that option off makes deletion permanent and asks you to type a confirmation. Temporary and backup files are listed by name alone and may include the only copy of something, so read that list before deleting from it.</p>

<h2>What comes out</h2>
<p>A PySide6 desktop application for reviewing results interactively, and exports for everyone who was not at the screen: Excel workbooks for stakeholder review and handoff, and Markdown reports for quick documentation. The catalog data underneath supports ongoing data management rather than being a one-off summary.</p>

<h2>Why it is careful about what it claims</h2>
<p>A header is an assertion, not a fact. Files routinely carry coordinate systems that were never correct, byte layouts that do not match the standard they name, and survey names that disagree with their contents. Geocrawler reports what a file claims, marks what it inferred, and distinguishes &ldquo;this format is not supported&rdquo; from &ldquo;this file failed to read&rdquo; — because those lead to completely different next actions, and conflating them wastes an afternoon.</p>

<h2>What it does not do</h2>
<div class="compare">
  <p class="compare-label">Instead of</p>
  <p><strong>Interpreting your data.</strong> It is an inventory and quality tool. It tells you what you have and what is questionable about it; it does not process seismic or interpret logs.</p>
  <p><strong>Deleting on its own.</strong> Scanning does not change your files. Which copy is authoritative stays your decision, and files are removed only when you ask.</p>
</div>
HTML
;;
segy-coordinate-security) cat <<'HTML'
<h2>What it is for</h2>
<p>Seismic data has to be shared — with a processing vendor, a farm-in partner, a data room — and the coordinates in it are frequently the most sensitive thing it carries. Where a survey was shot can reveal an exploration position long before anyone wants that known. But stripping the coordinates outright breaks the data: line geometry, relative positions and bin topology all have to survive, or what you shipped is no longer usable seismic.</p>
<p>This tool removes direct georeferencing while preserving the geometry, applying one consistent local-grid transformation across a whole delivery set — then independently verifies the result before you hand it over.</p>

<h2>Three steps, in this order</h2>
<p><strong>Audit</strong> reads every trace by default and examines all three standard coordinate pairs, the scalars, the units, and both the primary and extended textual headers. A quick mode exists for exploration but deliberately cannot be used to build a plan — a sanitization decision should not rest on a sample.</p>
<p><strong>Plan</strong> produces one reviewable transformation for the whole dataset: rotation, scale, reflection and target origin. Every populated field, whether selected or excluded, is checked against the scalar before the plan is written, so a magnitude that cannot be re-encoded is rejected up front rather than surfacing as an overflow mid-sanitize. Excluding a field the audit flagged as genuinely georeferenced requires you to acknowledge that explicitly.</p>
<p><strong>Sanitize</strong> writes copies. Inputs are never modified and existing outputs are never overwritten. The whole set is written to a staging directory, every file is reopened and checked, and the result is promoted atomically only once all of them succeed — so an interrupted run cannot leave a half-sanitized delivery that looks finished.</p>
<p><strong>Verify</strong> then checks the output independently, and can also be pointed at a delivery someone else produced, on its own terms.</p>

<h2>What is preserved, and what is replaced</h2>
<p>Direct map coordinates in the standard CDP, source and receiver header locations are replaced. Binary headers, seismic samples, trace order, inline and crossline words and bin topology are left unchanged, so the output still loads as seismic. Textual headers are replaced with a controlled functional header that declares the preserved inline/crossline bytes, the transformed X/Y bytes, the scalar, the units and the sample layout — and states plainly that the local grid has no external reference.</p>
<p>Vendor-specific or duplicated coordinates in nonstandard header bytes are not rewritten automatically. They are reported for review, and a reviewed mapping can be declared in the plan so it is transformed along with the standard fields, restricted to a fixed set of safe offsets.</p>

<h2>The honest security boundary</h2>
<p>This is the part worth reading before relying on the tool. Preserved geometry remains a recognisable fingerprint. If someone already holds another copy of the same survey, the shape of the acquisition can be matched against it. The tool therefore reports <strong>no direct georeferencing detected</strong> — never that re-identification is impossible, because that would be a claim it cannot support.</p>
<p>The audit, the plan and the internal manifest disclose source paths, coordinate evidence and the transformation itself. They are working files and must stay out of the external delivery.</p>

<h2>The desktop application</h2>
<p>Audit, Transformation Plan, Sanitize, Verify, Verify Existing, Geometry QA, 3D Survey QA and Settings screens, with Verify Existing sitting outside the pipeline so a third-party file can be checked independently. Geometry QA displays one line or every verified line and fits the map to the loaded geometry. A bundled, fully offline Azerbaijan and Caspian Sea basemap outline is available as a background that needs no network at all, and public map tiles stay disabled until explicitly allowed — you should not have to send survey geometry to a tile server to look at it. A saved plan can be reloaded to reuse its rotation, scale and scalar when adding more lines or a 3D volume to an existing batch.</p>

<h2>What it does not do</h2>
<div class="compare">
  <p class="compare-label">Instead of</p>
  <p><strong>Promising anonymity.</strong> It removes direct georeferencing and says so precisely. It does not claim the result cannot be matched to a survey by someone who already has one.</p>
  <p><strong>Touching your originals.</strong> Sanitize reads inputs and writes copies. It never modifies a source file and never overwrites an existing output.</p>
</div>
HTML
;;
cassandra-risking) cat <<'HTML'
<h2>What it is for</h2>
<p>A prospect&rsquo;s chance of success is a number that gets quoted in meetings for years and explained approximately once. By the time anyone asks why the seal risk was 0.6, the spreadsheet has been copied twice, the person who set it has moved on, and the reasoning exists only as a recollection. The number survives; the evidence behind it does not.</p>
<p>Cassandra structures geological risking so the evidence stays attached. Each assessment records the interpretation, the data it rests on, and the reviewer context — and a published scenario freezes all of it together, so the number can still be defended months later.</p>

<h2>Geological chance of success, and only that</h2>
<p>The scope is deliberately narrow. Cassandra calculates geological Pg and refuses to mix it with economics — no EMV, no recoverable volumes, no development chance. Those are real questions, but blending them into one figure is how a geological risk becomes an unfalsifiable commercial one. Keeping them apart is what lets a geologist defend the part they are actually responsible for.</p>

<h2>How an assessment is structured</h2>
<p>The classic components — <strong>Play, Source, Charge, Reservoir, Seal</strong> and <strong>Trap</strong> — each get their own assessment tab, with shared play risk kept explicitly separate from prospect and segment risk. That separation runs through the whole model:</p>
<ul>
  <li><strong>Play</strong> — the shared geological chance for the selected play: working petroleum system, regional seal preservation, migration fairway.</li>
  <li><strong>Segment</strong> — the local interpretation currently selected, such as one mapped closure.</li>
  <li><strong>Prospect</strong> — a roll-up of the segment results within the active play, each recalculated from its own answers, for single- and multi-segment prospects.</li>
  <li><strong>Cross-play</strong> — a review layer across plays for the same prospect, covering independent plays, overlapping plays and alternative concepts.</li>
</ul>

<h2>The evidence base</h2>
<p>Every geological hypothesis can carry attached data and evidence alongside the judgment itself, with reviewer comments in the same place. The workflow is judgment-led: the geologist&rsquo;s grade sets the direction and strength, and the attached evidence adjusts the confidence in it, because real assessments are a mix: some components rest on a measurement, others on an experienced opinion, and pretending otherwise makes the record less honest rather than more rigorous. Several datasets of the same type can coexist against one hypothesis, each labelled, so two seismic interpretations do not silently overwrite one another.</p>

<h2>DHI, kept separate</h2>
<p>Direct hydrocarbon indicators are handled as an explicit likelihood-ratio update to charge and trap, applied on top of the geological assessment rather than folded invisibly into it. You can see what the base geological case was and what the DHI did to it — which is the only way a reviewer can disagree with one without discarding the other.</p>

<h2>Publishing and reopening</h2>
<p>Before a scenario is frozen, the app checks circulation and publish readiness. A published scenario becomes read-only and keeps its reproducibility metadata and review context, so the snapshot is genuinely a snapshot. Reopening it creates a new draft rather than editing the published record — the earlier decision stays intact and quotable, and the revision is visibly a revision.</p>
<p>Exports produce a risk narrative with that metadata attached, rather than a bare number.</p>

<h2>What it does not do</h2>
<div class="compare">
  <p class="compare-label">Instead of</p>
  <p><strong>Replacing geological interpretation with automation.</strong> The application structures, records and calculates. The interpretation is the geologist&rsquo;s, and the tool is designed to make that authorship explicit rather than to obscure it behind a model.</p>
  <p><strong>Reaching for a server.</strong> This release is a desktop application working against a local database and project snapshot files. It does not sync, and it does not offer a portfolio aggregation workflow.</p>
</div>
HTML
;;
esac
}

# --- category page copy ------------------------------------------------------
cat_head () {  # category -> "h1|intro|meta"
case "$1" in
  Business) printf '%s' 'Reporting and document work, <span class="hl">without the busywork.</span>|Applications for the repetitive middle of office work: getting a schedule out of the tool that authored it and back in again, deciding which documents need OCR, turning scientific papers into clean text, reading long technical Markdown without surprises, and merging duplicate contacts.|Project2Excel, Excel2Project, PDF Classifier, Scientific OCR Bench, Markdown Renderer and VCF Duplicates: schedule conversion, PDF routing, scientific OCR, Markdown tooling and contact cleanup from Bluebonnet Studios.' ;;
  "Web &amp; Mobile") printf '%s' 'Away from the desk, <span class="hl">and asking nothing of you.</span>|Two applications for hardware a desktop tool never reaches — a phone at a metro platform, and an Android head unit with no Google Play Services. Both work without an account and neither includes telemetry.|Bakmil Metro Schedule and APK Finder: a Baku metro shuttle web app, and a Google-independent Android app finder for car head units.' ;;
  Lightroom) printf '%s' 'The catalog chores <span class="hl">nobody wants to do twice.</span>|Plugins for Lightroom Classic that take on the unglamorous work of a large library: finding the photographs you already have twice, counting what you actually hold, checking capture dates against their folders, putting missing files back where the catalog expects them, and naming the people in a photograph and the place it was taken.|Lightroom Classic plugins for similar-photo detection, file statistics, capture-date checks, restoring missing files, offline face recognition and landmark-accurate location captions.' ;;
  Geoscience) printf '%s' 'Subsurface data, <span class="hl">audited and honest.</span>|Three tools for exploration work, sharing one habit: they say what they know, mark what they inferred, and refuse to turn a guess into a fact.|Geocrawler, SEG-Y Coordinate Security and Cassandra Risking: subsurface data audit, seismic sanitization and prospect risking.' ;;
esac
}

category_page () {  # category
  local c="$1" page label h1 intro meta info
  page="$(cat_page "$c")"; label="$(cat_label "$c")"
  info="$(cat_head "$c")"
  h1="$(printf '%s' "$info" | cut -d'|' -f1)"
  intro="$(printf '%s' "$info" | cut -d'|' -f2)"
  meta="$(printf '%s' "$info" | cut -d'|' -f3)"

  page_open "$label — Bluebonnet Studios" "$meta" "" "$page"
cat <<HTML
  <div class="page-head">
    <div class="page-head-inner">
      <div>
        <p class="eyebrow">$label</p>
        <h1>$h1</h1>
        <p>$intro</p>
      </div>
      <div class="stats">
        <div><b>$(count_in "$c")</b><span>Tools</span></div>
        <div><b>$(total_tools)</b><span>In catalog</span></div>
      </div>
    </div>
  </div>

  <div class="layout">
HTML
  rail "$page"
cat <<HTML
    <main class="content" id="main">
      <section>
        <h2 class="section-label">$label</h2>
HTML
  roster "index.html#access" "$c"
cat <<HTML
      </section>

      <section>
        <h2 class="section-label">Detail</h2>
        <div class="details">
HTML
  printf '%s\n' "$TOOLS" | while IFS=$'\t' read -r name slug tcat ver plat stat desc lic vsrc; do
    [ "$tcat" = "$c" ] || continue
    cat <<HTML
        <article class="detail" id="$slug">
          <div class="detail-head">
            <h3><a href="$slug.html">$name</a></h3>
            $(status_chip "$stat")
          </div>
          <p>$(tool_lede "$slug")</p>
          <dl class="facts">
            <div><dt>Version</dt><dd>$ver</dd></div>
            <div><dt>Platform</dt><dd>$plat</dd></div>
            <div><dt>License</dt><dd>$(tool_license "$slug")</dd></div>
            <div><dt>Read more</dt><dd><a href="$slug.html">$slug.html</a></dd></div>
          </dl>
        </article>
HTML
  done
cat <<HTML
        </div>
      </section>
$(art "${page%.html}" tail)
    </main>
  </div>
HTML
  page_close
}

# --- about page --------------------------------------------------------------

# --- privacy policy ----------------------------------------------------------
# Published because the Microsoft Store listing needs a policy at a public URL.
# Every claim below was verified against the application sources on 2026-08-30,
# the APK Finder claims against its v0.21.4 source on 2026-09-15, and the claims
# for the split Lightroom plugins and Face Assistant against their sources on
# 2026-09-15. On 2026-11-28 the released sources of Excel2Project 0.9.22 and
# Project2Excel 1.1.17, and the source of VCF Duplicates 0.6.3, were searched
# for network use and none was found; the Scientific OCR Bench 0.4.489 source
# was read for what it contacts. The Bakmil web app's source was searched for
# requests the same day, as were the Python lines added up to Excel2Project
# 0.9.28 and Project2Excel 1.1.20. On 2026-12-08 the Markdown Renderer 2.1.0
# source was read for what it contacts: only the pinned Mermaid file on
# cdn.jsdelivr.net, after the user agrees, which its content security policy
# names as the one outside host.
# The per-application network table is the part that must stay true.
privacy_page () {
  page_open "Privacy — Bluebonnet Studios" \
    "How Bluebonnet Studios software handles your data: what stays on your device, what touches a network, and what the publisher receives." \
    "" "privacy.html"
cat <<'HTML'
  <div class="page-head">
    <div class="page-head-inner">
      <div>
        <p class="eyebrow">Privacy policy</p>
        <h1>What stays on your machine, <span class="hl">and what does not.</span></h1>
        <p>Effective 31 December 2026. This policy covers every application listed in this
           catalog and this website itself.</p>
      </div>
    </div>
  </div>

  <div class="layout">
HTML
  rail "privacy.html"
cat <<'HTML'
    <main class="content" id="main">
      <div class="prose">
        <h2>Summary</h2>
        <p>Bluebonnet Studios software has <strong>no user accounts, no sign-in, no advertising,
           no analytics and no telemetry.</strong> The publisher receives nothing from any
           application. Your documents, photographs and data are read on your own device and are
           never uploaded.</p>
        <p><strong>No application in this catalog uses your location.</strong> None of them asks
           your device where you are, and none contains any code capable of it. Where coordinates
           appear at all, they are values already stored inside the files you chose to process —
           the position a camera recorded in a photograph, or the survey geometry inside a seismic
           file — never a reading of where you are.</p>
        <p>Eight of the seventeen applications do contact a network, for reasons named below. Each is
           listed rather than glossed over.</p>

        <h2>What each application does with the network</h2>
        <table>
          <thead><tr><th>Application</th><th>Network use</th></tr></thead>
          <tbody>
            <tr><td>Project2Excel</td><td><strong>None.</strong> Runs fully offline</td></tr>
            <tr><td>Excel2Project</td><td><strong>None.</strong> Runs fully offline</td></tr>
            <tr><td>VCF Duplicates</td><td><strong>None.</strong> Runs fully offline</td></tr>
            <tr><td>Find Similar Photos for Lightroom</td><td><strong>None.</strong> Runs fully offline</td></tr>
            <tr><td>Photo Statistics for Lightroom</td><td><strong>None.</strong> Runs fully offline</td></tr>
            <tr><td>Check Capture Year vs Folder for Lightroom</td><td><strong>None.</strong> Runs fully offline</td></tr>
            <tr><td>Restore Missing Photos for Lightroom</td><td><strong>None.</strong> Runs fully offline</td></tr>
            <tr><td>Face Assistant for Lightroom</td><td><strong>None.</strong> Runs fully offline; face data stays on your Mac</td></tr>
            <tr><td>Cassandra Risking</td><td><strong>None.</strong> Runs fully offline</td></tr>
            <tr><td>PDF Classifier</td><td>Checks for application updates only</td></tr>
            <tr><td>Geocrawler</td><td>Checks for application updates only</td></tr>
            <tr><td>Markdown Renderer</td><td>Downloads its diagram library once, when you agree</td></tr>
            <tr><td>SEG-Y Coordinate Security</td><td>Optional map tiles, off until you enable them</td></tr>
            <tr><td>Location Caption Assistant for Lightroom</td><td>Looks up place names for coordinates already stored in your photographs</td></tr>
            <tr><td>Bakmil Metro Schedule</td><td>A website; loads and caches its own timetable</td></tr>
            <tr><td>APK Finder</td><td>Searches, downloads and checks for updates in the app repositories you enable; checks for its own updates when you ask</td></tr>
            <tr><td>Scientific OCR Bench</td><td>Downloads engine components and models; reads documents on your own computer</td></tr>
          </tbody>
        </table>

        <h2>Information stored on your device</h2>
        <p>Applications store their own settings, and most keep a rotating local diagnostic log.
           <strong>Log entries can include the file paths of documents you open and files you
           create</strong>, because that is what makes a fault report usable. Document contents
           are not written to logs. All of it stays on your device, none of it is accessible to
           the publisher, and you can delete it at any time — the application recreates what it
           needs on next launch.</p>
HTML
cat <<'HTML'
        <h2 id="project2excel">Project2Excel</h2>
        <p>This section is the policy for the Microsoft Store listing of Project2Excel.</p>
        <p>Project2Excel converts Microsoft Project <code>.mpp</code> files that you select into
           Excel <code>.xlsx</code> workbooks. Reading and conversion happen entirely on your
           device, using components bundled inside the application. <strong>It makes no network
           requests and can be used with networking disabled.</strong> Nothing you open, convert
           or save is sent anywhere.</p>
        <p>It stores the following locally, none of which leaves your device or is accessible to
           the publisher:</p>
        <ul>
          <li><strong>Settings</strong> — your export preferences and the folders last used for opening and saving, in the application's per-user application data location.</li>
          <li><strong>Diagnostic log</strong> — a rotating local log of roughly 1&nbsp;MB across up to five files, recording events such as when an export started and finished, how many tasks were exported, and any warnings. <strong>These entries include the file paths of the project files you convert and the workbooks you create.</strong> Task notes from your project files are deliberately excluded.</li>
          <li><strong>Temporary files</strong> — while reading a project file the application writes a temporary file to your system temporary folder and deletes it once conversion completes.</li>
          <li><strong>Output files</strong> — the workbooks it creates are written only where you choose.</li>
        </ul>
        <p>You can delete the settings file and the logs at any time. In the Microsoft Store
           version these files live in the application's own per-user package data folder and are
           removed when you uninstall it.</p>
        <p>The application bundles open-source components, including the MPXJ project-file
           library, a Java runtime, the Qt framework and OpenPyXL. They execute locally and
           transmit nothing. The Microsoft Store handles distribution, installation and updates
           under Microsoft's own privacy practices; the publisher receives only the aggregate
           acquisition statistics the Store provides.</p>

        <h2>The eight applications that contact a network</h2>
        <h3>PDF Classifier and Geocrawler — update checks</h3>
        <p>Both can check whether a newer version exists, against a local network share first and
           a public release channel second. The check sends nothing about you or your documents.
           A downloaded package is never executed before its checksum has been verified, and
           nothing installs without your explicit confirmation.</p>

        <h3>Markdown Renderer — its diagram library, once</h3>
        <p>Markdown Renderer does not include Mermaid, the library that draws diagrams. When a
           document contains one, the app offers to download it and asks before it does: one
           file of about 3.6&nbsp;MB from <code>cdn.jsdelivr.net</code>, checked against a
           recorded fingerprint before it is kept and again before each use. It is needed once.
           The download service sees your IP address and what is fetched; nothing about you or
           your documents is sent. The app is allowed to contact no other address: web images in
           a document are blocked, and a web link you click opens in your own browser. Without
           the download, diagrams are shown as their source text.</p>

        <h3>SEG-Y Coordinate Security — optional map tiles</h3>
        <p>The geometry view can draw a background map using public OpenStreetMap tiles.
           <strong>This is off until you enable it in Settings</strong> and authorise it for the
           current view. When enabled, the tile server receives the map areas you look at, which
           necessarily indicates the region your survey covers. A bundled offline basemap outline
           is available as an alternative that needs no network at all.</p>

        <h3>Location Caption Assistant for Lightroom — place names for coordinates in your photographs</h3>
        <p><strong>This plug-in does not use your location, and no application in this catalog
           does.</strong> None of them asks your device where you are, and none contains any code
           capable of it.</p>
        <p>What it works with is a coordinate <em>inside the data you chose to process</em>. When
           a camera or phone records a photograph it can store the position where the picture was
           taken in the file itself. For photographs you have selected in Lightroom, the plug-in
           reads that stored coordinate from the catalog and asks two public OpenStreetMap
           services — Nominatim and Overpass — what landmarks exist at that position, so it can
           suggest "Eiffel Tower" rather than "Paris". It is the same act as typing a
           coordinate into a map search, on data already in your own files.</p>
        <p>Your photographs are never uploaded — only the coordinate. Nearby photographs are
           grouped so each area is looked up once rather than once per photograph. Requests
           identify the plug-in and the studio's contact address, as those services' usage
           policies require. Nominatim and Overpass are operated by the OpenStreetMap Foundation
           under their own privacy terms. Nothing is written to your catalog until you approve
           each suggestion, and photographs with no stored coordinate are skipped entirely.</p>

        <h3>Scientific OCR Bench — engine and model downloads</h3>
        <p>Setting up an OCR engine downloads software packages, and each engine downloads its
           model files the first time it needs them. The Chandra engine also needs a container
           image, and Surya a helper program; the settings screen asks before fetching either.
           The download services see your IP address and what is fetched.</p>
        <p>Documents are read on your own computer. The Chandra engine uses a model server that
           the application runs there in Docker, and the application has no setting for another
           server&rsquo;s address. It sends nothing to the publisher and has no update check, and
           it switches MinerU&rsquo;s telemetry off. The engines and their libraries are
           third-party software with terms of their own.</p>

        <h3>Bakmil Metro Schedule — its own pages and timetable</h3>
        <p>This is a web app, so your browser loads its pages and timetable from bbst.us, and that
           web server receives your IP address and browser details, as with any website. A copy is
           kept on your device so it works offline, and is refreshed in the background. The app
           loads nothing from other sites, runs no analytics and does not ask for your location.
           Its links to the Baku Metro timetable and to GitHub contact those sites only if you
           follow them.</p>

        <h3 id="apk-finder">APK Finder — the app repositories you enable</h3>
        <p>APK Finder searches app repositories and downloads apps from them, so it has to contact
           them. Requests go to the repositories switched on in its settings: F-Droid, IzzyOnDroid and
           APKPure. All three are on when you first install the app, and you can turn each one off.
           Like any web request, each one reveals your IP address and which apps you look at or
           download.</p>
        <p>F-Droid and IzzyOnDroid searches run against a catalogue downloaded to your device, so
           <strong>your search terms stay on the device</strong>. APKPure publishes no such
           catalogue: <strong>when APKPure is enabled, your search terms are sent to
           apkpure.com.</strong> App icons are loaded from the addresses the repositories list; turn
           off &ldquo;Allow repository icons/images&rdquo; and no image requests are made. The
           one-tap download of the SAI installer always comes from F-Droid, even if F-Droid is
           switched off for searching.</p>
        <p>The Updates screen looks for newer versions of apps you installed, only when you open it.
           F-Droid and IzzyOnDroid are compared on the device. <strong>When APKPure is enabled, it
           is sent the package names of installed apps that the other two do not cover</strong>,
           which tells it that those apps are on your device. Apps that came with the device and
           apps without a launcher icon are not included.</p>
        <p>&ldquo;Check for updates&rdquo; in Settings asks GitHub, only when you tap it, which version
           of APK Finder is published. If you choose to download the update, that comes from GitHub
           too, and Android asks you before it is installed.</p>
        <p>Device profiling, compatibility checks and inspection of downloaded apps all run on the
           device. Your device profile, download history and diagnostic log never leave it unless
           you export them yourself. It contains no analytics, advertising or Google services
           libraries, and it does not ask for your location.</p>

        <h2>Face Assistant for Lightroom — face data</h2>
        <p>Face Assistant makes no network requests. To recognise people it stores, on your Mac,
           the names you confirm and <strong>face embeddings</strong> — numerical descriptions of
           faces, which are biometric data about the people in your photographs — together with
           face positions, your review decisions and the keywords you linked. They are kept in a
           database readable only by your user account, in your Library folder, with backups
           beside it, and are shared across your Lightroom catalogs. Its log records operations
           and outcomes, not names, paths or images. An export you create contains names and
           embeddings wherever you save it, so handle it as carefully as the photographs.</p>

        <h2>This website</h2>
        <p>This site sets no cookies, runs no analytics and loads nothing from any other site:
           its fonts, images and scripts are all served from this address. Two things are worth
           naming:</p>
        <ul>
          <li><strong>Hosting</strong> is GitHub Pages, so GitHub receives your IP address and browser details when a page loads.</li>
          <li><strong>Your theme choice</strong> is remembered in your browser's local storage under <code>bbst-theme</code>. It never leaves your browser, and clearing site data removes it.</li>
        </ul>

        <h2>Information the publisher receives</h2>
        <p><strong>None.</strong> No usage data, no crash reports, no file contents, no file names.
           If you email support or open a GitHub discussion or issue, the publisher receives
           whatever you put in it — a GitHub discussion is public and visible to anyone.</p>

        <h2>Children</h2>
        <p>These are general-purpose professional tools. They do not knowingly collect information
           from anyone, including children.</p>

        <h2>Changes to this policy</h2>
        <p>A revised version will be published at this address with an updated effective date.</p>

        <h2>Contact</h2>
        <p>Questions about this policy: <a href="mailto:dev@bbst.us">dev@bbst.us</a></p>
      </div>
HTML
  art privacy tail
cat <<'HTML'
    </main>
  </div>
HTML
  page_close
}

about_page () {
  page_open "About — Bluebonnet Studios" \
    "Bluebonnet Studios builds small, precise tools for document workflows, photo catalogs, subsurface data and devices without Google services." \
    "about" "about.html"
cat <<'HTML'
  <div class="page-head">
    <div class="page-head-inner">
      <div>
        <p class="eyebrow">About</p>
        <h1>A small studio that builds <span class="hl">specific tools.</span></h1>
        <p>Bluebonnet Studios builds software for people whose work is stuck between
           applications: a schedule trapped in the tool that authored it, a folder of PDFs that
           may or may not be readable, a photo catalog with twenty years of accumulated mess, a
           seismic dataset that has to leave the building without giving away where it came from,
           a car with an Android screen and no way to install anything on it.</p>
      </div>
    </div>
  </div>

  <div class="layout">
HTML
  rail "about.html"
cat <<'HTML'
    <main class="content" id="main">
      <div class="prose">
        <h2>How the tools are built</h2>
        <p>Most of this catalog is native desktop software — eight PySide6 applications on
           Windows and macOS, and one built on Tauri. The rest goes where a desktop
           program cannot: six Lightroom Classic plugins, a web app that installs nothing, and an
           Android app for car head units with no Play Store. Whatever the platform, they open
           fast and keep their data on your machine.</p>
        <ul>
          <li><strong>Nothing phones home.</strong> No telemetry, no account, no licence server.
              Where a tool touches the network at all, it says what it contacts and why, and the
              <a href="privacy.html">privacy policy</a> names each one.</li>
          <li><strong>One version number per application</strong>, held in a single source and read
              back at runtime, so the number in the About dialog is the number that was built.</li>
          <li><strong>Uncertainty is reported, not resolved.</strong> Several of these tools work on
              data where a confident wrong answer is worse than a flagged ambiguity, and they are
              written that way on purpose.</li>
          <li><strong>Long operations show progress and can be cancelled</strong>, and batch runs end
              with real totals rather than a cheerful summary.</li>
        </ul>

        <h2>Releases and updates</h2>
        <p>The desktop applications that check for updates share one mechanism, which tries a
           local network share first and a public release channel second. A package is never executed before its checksum has
           been verified, and nothing installs without explicit confirmation. No credentials are
           embedded in any shipped application.</p>
        <p>This site is the public record of what exists. Builds released to the public are on the
           <a href="downloads.html">downloads page</a>, each file with its SHA-256 checksum; the rest
           stay in private distribution — see <a href="index.html#access">Access and releases</a> for
           what each status means and how to ask about a build.</p>

        <h2>Licensing</h2>
        <p>Most of the catalog is released under the Apache License 2.0, copyright Bluebonnet
           Studios. Each tool page states the licence that applies to it, and names any bundled
           component or separately downloaded model whose own licence restricts how it may be used or
           redistributed. Where a licence has not been declared yet, the page says &ldquo;Not
           stated&rdquo; rather than implying one.</p>

        <h2>Where the name comes from</h2>
        <p>Lupinus texensis, the Texas bluebonnet: royal-cobalt petals, a pale banner spot that
           turns magenta once the flower has been pollinated, yellow-green buds at the top of the
           raceme that have not opened yet, and vivid grass underneath. That is the whole palette
           this site is built from, and the reason the mark is a flower on a stem rather than a
           logotype.</p>
        <p>The status colours come from the same place, and mean what the flower means: grass for
           what is available, bud yellow for what has not opened, the pollinated magenta for what
           has been handed out on request, and no colour at all for what has not started.</p>
      </div>
HTML
  art about tail
cat <<HTML
    </main>
  </div>
HTML
  page_close
}

# --- downloads pages ---------------------------------------------------------
# downloads.html lists each catalogued tool that has a published release in the
# downloads repository, in catalog order; download-<slug>.html is that tool's own
# page, with its files, release notes, README and user guide. Visitors are never
# sent to the GitHub release page, which always shows source archives and a tag.
# File names and URLs come from GitHub release data, so they are escaped before
# they reach the page.

download_files () {  # slug -> the file table for that tool's release
  printf '%s\n' "$DOWNLOADS" | awk -F'\t' -v s="$1" '
    function esc(x) { gsub(/&/, "\\&amp;", x); gsub(/</, "\\&lt;", x); gsub(/>/, "\\&gt;", x); gsub(/"/, "\\&quot;", x); return x }
    function human(b,   u, i) {
      split("B KB MB GB", u, " "); i = 1
      while (b >= 1024 && i < 4) { b /= 1024; i++ }
      return i == 1 ? sprintf("%d %s", b, u[i]) : sprintf("%.1f %s", b, u[i])
    }
    $1 != s { next }
    !open {
      open = 1
      printf "            <div class=\"tablewrap\">\n              <table class=\"roster downloads\">\n"
      printf "                <thead>\n                  <tr>\n"
      printf "                    <th scope=\"col\">File</th>\n"
      printf "                    <th scope=\"col\">Size</th>\n"
      printf "                    <th scope=\"col\">SHA-256</th>\n"
      printf "                    <th scope=\"col\"><span class=\"visually-hidden\">Download</span></th>\n"
      printf "                  </tr>\n                </thead>\n                <tbody>\n"
    }
    {
      sha = ($9 == "" ? "Not provided" : "<code>" esc($9) "</code>")
      printf "                  <tr>\n"
      printf "                    <td class=\"file\" data-label=\"File\">%s</td>\n", esc($7)
      printf "                    <td class=\"num\" data-label=\"Size\">%s</td>\n", human($8)
      printf "                    <td class=\"hash\" data-label=\"SHA-256\">%s</td>\n", sha
      printf "                    <td class=\"act\" data-label=\"Get\"><a class=\"btn\" href=\"%s\">Download<span class=\"visually-hidden\"> %s</span></a></td>\n", esc($10), esc($7)
      printf "                  </tr>\n"
    }
    END { if (open) printf "                </tbody>\n              </table>\n            </div>\n" }'
}

checksum_help () {
cat <<'HTML'
      <section>
        <h2 class="section-label">Checking a download</h2>
        <div class="prose">
          <p>Compare the checksum of the file you downloaded with the one listed above. They must match
             exactly; if they do not, delete the file and download it again.</p>
          <ul>
            <li><strong>Windows</strong> — in PowerShell, <code>Get-FileHash .\file-name</code></li>
            <li><strong>macOS and Linux</strong> — in Terminal, <code>shasum -a 256 file-name</code></li>
          </ul>
        </div>
      </section>
HTML
}

downloads_page () {
  local n_tools n_files
  n_tools="$(printf '%s\n' "$DOWNLOADS" | awk -F'\t' 'NF>=10 && !seen[$1]++ {n++} END{print n+0}')"
  n_files="$(printf '%s\n' "$DOWNLOADS" | awk -F'\t' 'NF>=10 {n++} END{print n+0}')"

  page_open "Downloads — Bluebonnet Studios" \
    "Published builds of Bluebonnet Studios software, with the SHA-256 checksum of every file." \
    "downloads" "downloads.html"
cat <<HTML
  <div class="page-head">
    <div class="page-head-inner">
      <div>
        <p class="eyebrow">Downloads</p>
        <h1>Published builds, <span class="hl">checksums included.</span></h1>
        <p>The newest public release of each tool that has one. Every file is listed with its SHA-256
           checksum, so you can confirm that what arrived is what was published, and each release
           comes with its notes, a README and a user guide. Tools not listed here are distributed
           on request.</p>
      </div>
      <div class="stats">
        <div><b>$n_tools</b><span>Tools</span></div>
        <div><b>$n_files</b><span>Files</span></div>
      </div>
    </div>
  </div>

  <div class="layout">
HTML
  rail "downloads.html"
cat <<HTML
    <main class="content" id="main">
HTML
  if [ "$n_files" = "0" ]; then
cat <<HTML
      <section>
        <h2 class="section-label">Nothing published yet</h2>
        <div class="prose">
          <p>No builds are published for download yet. Every tool in the catalog is currently
             distributed on request — see <a href="index.html#access">Access and releases</a> for how
             to ask for one.</p>
        </div>
      </section>
HTML
  else
cat <<HTML
      <section>
        <h2 class="section-label">Published builds</h2>
        <div class="details">
HTML
    printf '%s\n' "$TOOLS" | while IFS=$'\t' read -r name slug rest; do
      [ -n "$slug" ] && has_download "$slug" || continue
      local page="download-$slug.html" chip=""
      [ "$(download_field "$slug" 4)" = "true" ] && chip='<span class="chip is-beta">Prerelease</span>'
cat <<HTML
          <article class="detail" id="$slug">
            <div class="detail-head">
              <h3><a href="$page">$name</a></h3>
              $chip
            </div>
            <p>Version $(download_field "$slug" 2) &middot; published $(download_field "$slug" 5) &middot;
               <a href="$page#notes">Release notes</a> &middot; <a href="$page#readme">README</a> &middot;
               <a href="$page#guide">User guide</a></p>
HTML
      download_files "$slug"
      printf '          </article>\n'
    done
cat <<'HTML'
        </div>
      </section>

HTML
    checksum_help
  fi
  art downloads tail
cat <<HTML
    </main>
  </div>
HTML
  page_close
}

download_page () {  # slug
  local slug="$1" name ver pub chip=""
  name="$(tool_field "$slug" 1)"
  ver="$(download_field "$slug" 2)"; pub="$(download_field "$slug" 5)"
  [ "$(download_field "$slug" 4)" = "true" ] && chip='<span class="chip is-beta">Prerelease</span>'

  local title="Download $name $ver — Bluebonnet Studios"
  local description="Download $name $ver: files with SHA-256 checksums, release notes, README and user guide."
  local intro=""
  if [ "$slug" = "apk-finder" ]; then
    title="Download APK Finder $ver — Android Apps Without Google Play"
    description="Download APK Finder for Android car head units without Google Play Services. Find apps, check compatibility and install APKs on Android 8.0 or later."
    intro='<p>Find and check Android apps for Chinese car head units without Google Play Services. Requires Android 8.0 or later and permission to install apps from outside the app store; no root or Google account required.</p> <p><a href="apk-finder-install-guide.html">Installation and troubleshooting guide for car head units</a> &middot; <a href="apk-finder-install-guide-ru.html" hreflang="ru" lang="ru">Инструкция на русском</a></p>'
  fi
  page_open "$title" "$description" "downloads" "download-$slug.html"
cat <<HTML
  <div class="page-head">
    <div class="page-head-inner">
      <div>
        <p class="eyebrow"><a href="downloads.html">Downloads</a></p>
        <h1>$name <span class="hl">$ver</span></h1>
        <div class="head-meta">
          $chip
          <span class="ver">Published $pub</span>
        </div>
        $intro
        <p><a href="#files">Files</a> &middot; <a href="#notes">Release notes</a> &middot;
           <a href="#readme">README</a> &middot; <a href="#guide">User guide</a> &middot;
           <a href="$slug.html">About $name</a></p>
      </div>
    </div>
  </div>

  <div class="layout">
HTML
  rail "downloads.html"
cat <<HTML
    <main class="content" id="main">
      <section id="files">
        <h2 class="section-label">Files</h2>
HTML
  download_files "$slug"
cat <<HTML
      </section>

HTML
  checksum_help
cat <<HTML

      <section id="notes">
        <h2 class="section-label">Release notes</h2>
        <div class="prose doc">
$(download_doc "$slug" notes)
        </div>
      </section>

      <section id="readme">
        <h2 class="section-label">README</h2>
        <div class="prose doc">
$(download_doc "$slug" readme)
        </div>
      </section>

      <section id="guide">
        <h2 class="section-label">User guide</h2>
        <div class="prose doc">
$(download_doc "$slug" guide)
        </div>
      </section>
HTML
  art "download-$slug" tail
cat <<HTML
    </main>
  </div>
HTML
  page_close
}

# --- APK Finder practical installation guide ---------------------------------
apk_install_guide () {
  page_open "How to Install Android Apps on a Car Without Google Play — APK Finder" \
    "A practical guide to installing APKs on Chinese car infotainment systems without Google Play: check Android requirements, find compatible apps and resolve installation errors." \
    "" "apk-finder-install-guide.html"
cat <<'HTML'
  <div class="page-head">
    <div class="page-head-inner">
      <div>
        <p class="eyebrow"><a href="apk-finder.html">APK Finder</a></p>
        <h1>How to install Android apps on a car without Google Play</h1>
        <p>Find apps for Android-based infotainment systems, recognise Google service dependencies, and use APK Finder to check a downloaded package before installing it.</p>
HTML
  if has_download apk-finder; then
    printf '        <p class="hero-download"><a class="btn" href="download-apk-finder.html#files">Download APK Finder</a></p>\n'
  fi
cat <<'HTML'
      </div>
    </div>
  </div>
  <div class="layout">
HTML
  rail "web-apps.html" "related"
cat <<'HTML'
    <main class="content" id="main">
      <div class="prose">
        <h2 id="requirements">Before you start</h2>
        <p>This guide is for the built-in Android-based head units found in some Chinese-market cars, not Android Auto or Apple CarPlay. Some head units have no Google Play Store or Play Services. That does not automatically mean every APK will be supported.</p>
        <ul>
          <li>Park the vehicle safely before using the infotainment screen.</li>
          <li>Check that the head unit runs Android 8.0 or later and permits installation from outside the manufacturer&rsquo;s app store.</li>
          <li>Use a working internet connection for repository searches and downloads, and check available storage.</li>
          <li>Use your vehicle manufacturer&rsquo;s approved installation method. Do not bypass OEM restrictions or modify safety-critical vehicle software.</li>
        </ul>
        <p>APK Finder is designed for devices without Google Play Services; it requires neither root nor a Google account. For actual test evidence and limitations, see the <a href="apk-finder.html#compatibility">compatibility information</a>.</p>

        <h2 id="install">1. Install APK Finder</h2>
HTML
  if has_download apk-finder; then
cat <<'HTML'
        <ol>
          <li>Open the <a href="download-apk-finder.html#files">official APK Finder download page</a> in your car&rsquo;s browser or obtain the file on another device and transfer it using a method your vehicle supports.</li>
          <li>Download the APK listed under Files. Where possible, compare its SHA-256 checksum with the one published on the page. Do not install a file whose checksum does not match.</li>
          <li>Open the APK in your car&rsquo;s browser or file manager. If Android requests permission to install from that source, review the prompt and grant permission only if you trust the source and your vehicle allows it.</li>
          <li>Confirm the installation in Android&rsquo;s package installer, then open APK Finder.</li>
        </ol>
HTML
  else
    printf '        <p>No public APK Finder build is listed at present. See the <a href="apk-finder.html">product page</a> for availability; do not use an unverified mirror.</p>\n'
  fi
cat <<'HTML'
        <p>If the manufacturer blocks third-party installations, APK Finder cannot remove that restriction. Consult the vehicle manufacturer or an authorised service provider.</p>

        <h2 id="search">2. Find an app</h2>
        <p>Open APK Finder, enter the app name in <strong>Search apps…</strong> and tap <strong>Search</strong>. The enabled F-Droid, IzzyOnDroid and APKPure repositories are searched in parallel. A result may be available from more than one source: check the publisher, package and version before choosing. Repository availability and app catalogue contents can change.</p>
        <p>Open the app&rsquo;s details. APK Finder checks its repository metadata against your device profile and shows a <em>preliminary</em> result. It considers available information about Android version and CPU architecture, but repository data alone cannot confirm every requirement.</p>

        <h2 id="inspect">3. Download and inspect</h2>
        <p>Choose a suitable version and tap <strong>Download</strong>. For a standard APK, the app can inspect the file itself and compare it with the device profile; checks include Android version, processor architecture, required device features, system libraries and potential Google dependencies. If automatic inspection is disabled, the same checks run when you tap <strong>Install</strong> or <strong>Inspect</strong>. When the repository publishes a checksum, APK Finder always compares the downloaded file with it. APKPure publishes none, so for a new install from there the app warns that nothing confirms the file is genuine: check the package name and developer.</p>
        <p>Use <strong>Inspect</strong> to review the detailed findings. A valid checksum is not a security certification, and a compatibility result is not a guarantee of safety or functionality. Only install software from a publisher you trust.</p>
        <h3>Why apps may still fail without Google services</h3>
        <ul>
          <li>Apps that depend on Google Sign-In may not let you sign in.</li>
          <li>Maps, certain location features or push notifications may be missing.</li>
          <li>Apps requiring Play Integrity or data delivered through the Play Store may not start or may lose features.</li>
        </ul>
        <p>APK Finder can identify manifest references to these services and estimate the possible impact. It cannot test every feature, and an app that installs successfully may still fail at runtime.</p>

        <h2 id="confirm">4. Confirm installation</h2>
        <p>Tap <strong>Install</strong> after reading the results. If warnings are shown, review them rather than ignoring them. Android may ask you to allow APK Finder to install apps from this source; approve only when appropriate. The system installer still requires your confirmation.</p>
        <p>APK Finder also installs split packages (XAPK, APKS and unencrypted APKM) through Android&rsquo;s installer and checks them when you tap Install. Games with separate data files and encrypted APKM files need another installer, and some head units may refuse split packages; the release user guide explains what to do. Use the app only while it is safe to do so.</p>

        <h2 id="troubleshooting">Troubleshooting</h2>
        <h3>There are no search results</h3>
        <p>Check your internet connection and which repositories are enabled. The first F-Droid catalogue download can take time. Try the exact app name or package name; if a repository reports an error, another enabled repository may still return results.</p>
        <h3>Android says the app is not installed</h3>
        <p>Inspect the compatibility findings for unsupported Android versions, missing system libraries, installer restrictions or a processor architecture mismatch. Make sure enough storage is available. If the car blocks installations, consult its manufacturer rather than trying to bypass restrictions.</p>
        <h3>An update is refused</h3>
        <p>Android may refuse an older build or a file signed with a different key from the installed app. Obtain an update from the original trusted source; do not uninstall the existing app merely to bypass this warning, since uninstalling can delete its data.</p>
        <h3>An installed app opens but does not work</h3>
        <p>Review the Google-dependency report and required hardware features again. Look for a version or alternative app that does not depend on missing services. APK Finder does not supply Google Play Services or guarantee that an app can work on a specific car.</p>
        <h3>Where can I get support?</h3>
        <p>See the <a href="apk-finder.html">APK Finder product page</a> for contact details and the <a href="apk-finder.html#compatibility">documented test status</a>. Include the vehicle model, year, market, Android version and firmware, and the step that failed. Do not share your VIN, account details or personal information.</p>
HTML
  if has_download apk-finder; then
    printf '        <p><a href="download-apk-finder.html#guide">Read the full APK Finder release user guide</a> for the detailed settings and inspection results.</p>\n'
  fi
cat <<'HTML'
        <h2 id="privacy">Privacy</h2>
        <p>APK Finder runs compatibility analysis and inspection locally, without analytics or advertising. It contacts the enabled repositories to find and download apps. All three repositories are on when you first install the app, and each can be turned off. While APKPure is on, it receives your search terms and, when you open Updates, the package names of installed apps that the other two do not cover. &ldquo;Check for updates&rdquo; contacts GitHub only when you tap it. See the <a href="privacy.html#apk-finder">privacy policy</a> for more information.</p>
      </div>
    </main>
  </div>
HTML
  page_close
}

# --- APK Finder Russian pages ------------------------------------------------
# Equivalent content, not separate releases: official file and release documents
# stay on the existing download page. Keep compatibility evidence in step with
# the English pages when updating either language.
apk_rail_ru () {  # current page
  local product="" guide=""
  if [ "$1" = product ]; then product=' aria-current="page"'; else guide=' aria-current="page"'; fi
  cat <<HTML
    <nav class="rail" aria-label="APK Finder">
      <h2>APK Finder</h2>
      <a href="apk-finder-ru.html"$product>О приложении</a>
      <a href="apk-finder-install-guide-ru.html"$guide>Инструкция по установке</a>
      <a href="apk-finder-ru.html#compatibility">Совместимость</a>
      <a href="apk-finder-ru.html#faq">Вопросы и ответы</a>
    </nav>
HTML
}

apk_download_ru () {
  if has_download apk-finder; then
    printf '        <p class="hero-download"><a class="btn" href="download-apk-finder.html#files">Скачать APK Finder</a></p>\n'
  else
    printf '        <p>Публичная версия пока недоступна для скачивания.</p>\n'
  fi
}

apk_product_ru () {
  page_open "APK Finder — Android-приложения для китайских авто без Google Play" \
    "APK Finder ищет APK для Android-магнитол китайских автомобилей без сервисов Google, проверяет совместимость и помогает устанавливать приложения." \
    "" "apk-finder-ru.html" ru
  cat <<'HTML'
  <div class="page-head">
    <div class="page-head-inner">
      <div>
        <p class="eyebrow"><a href="web-apps.html">Мобильные и веб-приложения</a></p>
        <h1>APK Finder — приложения для китайских автомобилей без Google Play</h1>
        <p>Поиск APK, проверка совместимости с Android-магнитолой и анализ зависимостей от сервисов Google перед установкой.</p>
HTML
  apk_download_ru
  cat <<'HTML'
      </div>
    </div>
  </div>
  <div class="layout">
HTML
  apk_rail_ru product
  cat <<'HTML'
    <main class="content" id="main">
      <div class="prose">
        <h2>Для чего нужен APK Finder</h2>
        <p>Во многих автомобилях для китайского рынка установлена мультимедийная система на базе Android без Google Play Store и Google Play Services (GMS). Даже если найти нужный APK, приложение может не работать из-за отсутствия сервисов Google, несовместимой версии Android или аппаратных ограничений.</p>
        <p>APK Finder предназначен для таких устройств, а также для смартфонов без сервисов Google и альтернативных прошивок Android. Требуется Android 8.0 или новее. Не нужны root-права и аккаунт Google, но устройство должно разрешать установку сторонних APK. Программа не снимает ограничения производителя.</p>

        <h2 id="quick-start">Как начать</h2>
        <ol>
          <li>На стоянке проверьте версию Android и возможность установки сторонних приложений на головном устройстве.</li>
          <li>Скачайте APK Finder с официальной страницы, если доступна публичная версия, и установите его через системный установщик Android.</li>
          <li>Найдите нужное приложение и ознакомьтесь с предварительной оценкой совместимости.</li>
          <li>Скачайте подходящую версию, изучите результаты проверки APK и подтвердите установку, если вас устраивают результаты.</li>
        </ol>
        <p><a href="apk-finder-install-guide-ru.html">Подробная инструкция по установке приложений на Android-магнитолу</a>.</p>

        <h2>Проверка устройства и поиск приложений</h2>
        <p>Когда это впервые требуется, APK Finder определяет версию Android, архитектуру процессора, экран, аппаратные возможности и наличие Google Play Services, Play Store, microG или Huawei Mobile Services. Профиль хранится на устройстве; его можно обновить или экспортировать для диагностики. На поддерживаемых головных устройствах программа также пытается определить модель автомобиля и версию мультимедийной системы.</p>
        <p>Поиск одновременно охватывает F-Droid, IzzyOnDroid и APKPure. Результаты для одного приложения объединяются. После установки включены все три источника; каждый можно отключить в настройках отдельно.</p>
        <p>Экран <span lang="en">Updates</span> показывает установленные вами приложения, для которых в активных источниках есть более новая совместимая версия. Проверка выполняется только при открытии этого экрана. APK Finder также может скачать и установить собственное обновление.</p>

        <h2>Совместимость APK и зависимости от Google</h2>
        <p>Предварительная оценка использует сведения из каталогов. После загрузки обычного APK выполняется более подробная проверка файла: версия Android, архитектура процессора, необходимые функции и системные библиотеки. Пакеты из нескольких APK проходят такую же проверку при нажатии <span lang="en">Install</span>.</p>
        <p>Отдельный отчёт показывает найденные в манифесте ссылки на Google Play Services и Firebase, например Google Maps, вход в аккаунт Google, Play Integrity, платежи, уведомления и геолокацию. Он помогает оценить возможные ограничения, но не гарантирует работоспособность всех функций.</p>
        <p>Если источник публикует контрольную сумму SHA-256, APK Finder всегда сравнивает её с загруженным файлом. APKPure её не публикует, поэтому перед новой установкой из этого источника программа предупреждает, что подлинность файла ничем не подтверждена. Пакеты XAPK, APKS и незашифрованные APKM устанавливаются напрямую, кроме игр с отдельными файлами данных. Установка выполняется штатным установщиком Android с подтверждением пользователя, без root и скрытой установки.</p>
        <p>Интерфейс рассчитан на широкие экраны автомобильных мультимедийных систем и крупные сенсорные элементы. Используйте его только на стоянке.</p>

        <h2 id="compatibility">Проверенные устройства и совместимость</h2>
        <p>Данные взяты из описания версии 0.25.0 и информации владельца о тестировании на автомобиле. Совместимость зависит от конкретного устройства и прошивки.</p>
        <div class="tablewrap">
          <table class="roster">
            <thead><tr><th scope="col">Устройство или среда</th><th scope="col">Статус тестирования</th></tr></thead>
            <tbody>
              <tr><td data-label="Устройство">Leopard 7</td><td data-label="Статус">Тестирование подтверждено владельцем; версия Android, прошивка и подробные результаты не указаны</td></tr>
              <tr><td data-label="Устройство">Android 13 без сервисов Google</td><td data-label="Статус">Проверено согласно описанию версии 0.25.0; версия 0.24.1 проверялась в эмуляторе, не на автомобиле</td></tr>
              <tr><td data-label="Устройство">Android 14</td><td data-label="Статус">Не проверено для этой версии</td></tr>
              <tr><td data-label="Устройство">Другие головные устройства BYD DiLink</td><td data-label="Статус">Не проверены согласно описанию версии 0.25.0</td></tr>
              <tr><td data-label="Устройство">Другие китайские автомобили</td><td data-label="Статус">Результаты по конкретным моделям отсутствуют</td></tr>
            </tbody>
          </table>
        </div>
        <p>Автоматическое распознавание модели не означает, что приложение было проверено на этой машине. Сообщая о результатах, указывайте модель, год выпуска, рынок, версию Android и прошивку, а также результат поиска, загрузки и установки. Не передавайте VIN или личные данные.</p>

        <h2 id="faq">Часто задаваемые вопросы</h2>
        <h3>Заменяет ли APK Finder сервисы Google?</h3>
        <p>Нет. Он ищет приложения в альтернативных каталогах и проверяет их совместимость, но не устанавливает и не эмулирует сервисы Google.</p>
        <h3>Можно ли установить APK на заблокированную магнитолу?</h3>
        <p>Только если производитель разрешает установку сторонних приложений. APK Finder не снимает блокировки и не получает root-права.</p>
        <h3>Гарантирует ли проверка работу приложения?</h3>
        <p>Нет. Программа проверяет известные технические требования, но не может протестировать все функции стороннего приложения.</p>
        <h3>Нужны ли интернет и аккаунт Google?</h3>
        <p>Для поиска и загрузки нужен интернет. Сам APK Finder не требует аккаунта Google; выбранные вами приложения могут иметь собственные требования.</p>
        <h3>Что делать, если приложение не найдено или не устанавливается?</h3>
        <p>Проверьте включённые источники, доступные версии и результаты анализа. См. <a href="apk-finder-install-guide-ru.html#troubleshooting">раздел решения проблем</a>.</p>

        <h2>Конфиденциальность</h2>
        <p>Анализ совместимости и проверка APK выполняются на устройстве, без рекламы и аналитики. При включённом APKPure на apkpure.com передаются поисковые запросы, а при открытии экрана <span lang="en">Updates</span> — имена пакетов установленных приложений, которых нет в двух других источниках. Проверка обновлений самого APK Finder обращается к GitHub только по вашему нажатию. Подробности — в <a href="privacy.html#apk-finder" hreflang="en">политике конфиденциальности (на английском)</a>.</p>
        <p>Вопросы и сообщения об ошибках: <a href="mailto:dev@bbst.us">dev@bbst.us</a>.</p>
      </div>
    </main>
  </div>
HTML
  page_close ru
}

apk_install_guide_ru () {
  page_open "Как установить приложения на магнитолу без Google Play — APK Finder" \
    "Инструкция для китайских автомобилей: как скачать и установить APK без Google Play, проверить совместимость с Android и устранить ошибки установки." \
    "" "apk-finder-install-guide-ru.html" ru
  cat <<'HTML'
  <div class="page-head">
    <div class="page-head-inner">
      <div>
        <p class="eyebrow"><a href="apk-finder-ru.html">APK Finder</a></p>
        <h1>Как установить приложения на Android-магнитолу без Google Play</h1>
        <p>Пошаговая инструкция для мультимедийных систем китайских автомобилей без сервисов Google.</p>
HTML
  apk_download_ru
  cat <<'HTML'
      </div>
    </div>
  </div>
  <div class="layout">
HTML
  apk_rail_ru guide
  cat <<'HTML'
    <main class="content" id="main">
      <div class="prose">
        <h2 id="requirements">Перед началом</h2>
        <p>Речь идёт о встроенной системе автомобиля на базе Android, а не об Android Auto или Apple CarPlay. Отсутствие Google Play Store не означает, что любой APK будет совместим.</p>
        <ul>
          <li>Припаркуйте автомобиль в безопасном месте.</li>
          <li>Проверьте, что головное устройство работает на Android 8.0 или новее и разрешает установку APK из сторонних источников.</li>
          <li>Проверьте интернет-соединение и свободное место.</li>
          <li>Используйте разрешённый производителем способ установки; не обходите ограничения и не изменяйте системы, отвечающие за безопасность автомобиля.</li>
        </ul>
        <p>APK Finder не требует root или аккаунта Google. Ознакомьтесь с <a href="apk-finder-ru.html#compatibility">данными о тестировании и совместимости</a>.</p>

        <h2 id="install">1. Установите APK Finder</h2>
HTML
  if has_download apk-finder; then
    cat <<'HTML'
        <ol>
          <li>Откройте <a href="download-apk-finder.html#files">официальную страницу загрузки</a> в браузере автомобиля или скачайте файл на другом устройстве и перенесите разрешённым способом.</li>
          <li>Скачайте APK из раздела <span lang="en">Files</span>. По возможности сравните SHA-256 файла с опубликованной контрольной суммой. При несовпадении не устанавливайте файл.</li>
          <li>Откройте APK в браузере или файловом менеджере. Если Android запросит разрешение на установку из этого источника, предоставьте его только если доверяете источнику и производитель разрешает установку.</li>
          <li>Подтвердите установку в системном установщике Android и откройте APK Finder.</li>
        </ol>
HTML
  else
    printf '        <p>Публичная версия пока недоступна. Следите за обновлениями на <a href="apk-finder-ru.html">странице приложения</a>, не используйте непроверенные копии.</p>\n'
  fi
  cat <<'HTML'
        <p>Если производитель запрещает установку сторонних приложений, APK Finder не может снять это ограничение. Обратитесь к производителю или в авторизованный сервис.</p>

        <h2 id="search">2. Найдите приложение</h2>
        <p>Откройте APK Finder, введите название приложения в поле <strong lang="en">Search apps…</strong> и нажмите <strong lang="en">Search</strong>. Поиск выполняется в активных источниках F-Droid, IzzyOnDroid и APKPure. Сравните издателя, имя пакета и версию. Доступность источников и их содержимое могут меняться.</p>
        <p>Откройте сведения о приложении. Предварительная оценка учитывает доступные сведения о версии Android и архитектуре процессора, но данные каталогов не всегда полны.</p>

        <h2 id="inspect">3. Скачайте и проверьте APK</h2>
        <p>Выберите подходящую версию и нажмите <strong lang="en">Download</strong>. Для обычного APK программа может проверить сам файл: версию Android, архитектуру процессора, системные библиотеки, обязательные аппаратные возможности и возможные зависимости от Google. Если автоматическая проверка выключена, она выполняется при нажатии <strong lang="en">Install</strong> или <strong lang="en">Inspect</strong>. Если источник публикует контрольную сумму, APK Finder всегда сравнивает с ней SHA-256 файла. APKPure её не публикует, поэтому перед новой установкой программа предупреждает, что подлинность файла ничем не подтверждена: проверьте имя пакета и разработчика.</p>
        <p>Изучите подробный отчёт. Совпадение контрольной суммы не является сертификатом безопасности, а совместимость не гарантирует работу приложения. Устанавливайте ПО только от издателей, которым доверяете.</p>
        <h3>Почему приложения могут не работать без Google</h3>
        <ul>
          <li>Вход через Google может быть недоступен.</li>
          <li>Карты, уведомления и отдельные функции геолокации могут не работать.</li>
          <li>Приложения, требующие Play Integrity или данных, доставляемых через Google Play, могут не запускаться.</li>
        </ul>
        <p>Оценка по манифесту помогает обнаружить такие зависимости, но не заменяет реальное тестирование приложения.</p>

        <h2 id="confirm">4. Подтвердите установку</h2>
        <p>Нажмите <strong lang="en">Install</strong> после ознакомления с результатами. Не игнорируйте предупреждения. При необходимости разрешите установку из APK Finder, если это допустимо; затем подтвердите действие в системном установщике Android.</p>
        <p>Пакеты из нескольких APK (XAPK, APKS и незашифрованные APKM) APK Finder тоже устанавливает через Android и проверяет при нажатии <strong lang="en">Install</strong>. Для игр с отдельными файлами данных и зашифрованных APKM нужен другой установщик, а некоторые магнитолы могут отклонять такие пакеты; порядок действий описан в руководстве к версии.</p>

        <h2 id="troubleshooting">Решение проблем</h2>
        <h3>Нет результатов поиска</h3>
        <p>Проверьте интернет и включённые источники. Первая загрузка каталога F-Droid может занять время. Попробуйте точное название или имя пакета.</p>
        <h3>Android сообщает, что приложение не установлено</h3>
        <p>Проверьте версию Android, архитектуру процессора, наличие системных библиотек, свободное место и ограничения установщика. Если машина блокирует сторонние APK, обратитесь к производителю.</p>
        <h3>Не удаётся обновить приложение</h3>
        <p>Android может отклонить более старую версию или файл, подписанный другим ключом. Получите обновление из исходного доверенного источника. Не удаляйте установленную программу только ради обхода предупреждения: это может удалить её данные.</p>
        <h3>Приложение установлено, но не работает</h3>
        <p>Изучите отчёт о зависимостях от Google и обязательных возможностях устройства. Попробуйте найти альтернативное приложение без отсутствующих сервисов. APK Finder не предоставляет сервисы Google и не гарантирует работу программы на конкретном автомобиле.</p>
        <h3>Куда обратиться за помощью</h3>
        <p>См. <a href="apk-finder-ru.html">страницу APK Finder</a> и <a href="apk-finder-ru.html#compatibility">статус тестирования</a>. Сообщите модель, год выпуска и рынок автомобиля, версии Android и прошивки, а также этап, на котором возникла ошибка. Не передавайте VIN, данные аккаунта и другую личную информацию.</p>
HTML
  if has_download apk-finder; then
    printf '        <p><a href="download-apk-finder.html#guide" hreflang="en">Полное руководство к версии (на английском)</a>.</p>\n'
  fi
  cat <<'HTML'
        <h2 id="privacy">Конфиденциальность</h2>
        <p>Анализ APK выполняется локально, без рекламы и аналитики. Для поиска и загрузки нужны обращения к репозиториям; после установки включены все три источника, и каждый можно отключить. При включённом APKPure этому сервису передаются поисковые запросы, а при открытии экрана <span lang="en">Updates</span> — имена пакетов установленных приложений, которых нет в двух других источниках. Проверка обновлений самого APK Finder обращается к GitHub только по вашему нажатию. См. <a href="privacy.html#apk-finder" hreflang="en">политику конфиденциальности (на английском)</a>.</p>
      </div>
    </main>
  </div>
HTML
  page_close ru
}

# --- index page --------------------------------------------------------------
# --- home page category panels ----------------------------------------------
# The home page names the four categories and what each is for; the roster
# itself lives on the category pages. One short line per category — the longer
# pitch is cat_head, which the category page uses.
cat_pitch () {
  case "$1" in
    Business)   printf 'The repetitive middle of office work: moving a schedule between the tool that authored it and a spreadsheet, deciding what needs expensive processing, reading long technical documents without surprises, and tidying exported contacts.' ;;
    "Web &amp; Mobile") printf 'Hardware a desktop tool never reaches: a phone on a metro platform, and an Android head unit in a car that has no Play Store. Neither asks who you are.' ;;
    Lightroom)  printf 'The unglamorous work of a large photo library: the photographs you already have twice, capture dates that disagree with their folders, the files the catalog has lost, and the people and places in a picture.' ;;
    Geoscience) printf 'Exploration data handled by tools that share one habit — they say what they know, mark what they inferred, and refuse to turn a guess into a fact.' ;;
  esac
}

# The tool names in a category. Spans, not links: the whole panel is already a
# link, and an anchor inside an anchor is invalid. Names only — versions and
# status belong in the roster on the category page, not in a panel to be scanned.
cat_tool_names () {  # category
  printf '%s\n' "$TOOLS" | while IFS=$'\t' read -r name slug cat _rest; do
    [ "$cat" = "$1" ] || continue
    printf '<span class="cat-tool">%s</span>' "$name"
  done
}

count_status () {  # status
  printf '%s\n' "$TOOLS" | awk -F'\t' -v s="$1" '$6==s' | wc -l | tr -d ' '
}

category_panels () {
  printf '      <div class="cat-grid">\n'
  printf '%s\n' "$CATEGORIES" | while IFS='|' read -r c page label; do
    local n; n="$(count_in "$c")"
    printf '        <a class="cat-panel" href="%s">\n' "$page"
    printf '          <span class="cat-panel-head"><span class="cat-panel-name">%s</span><span class="cat-panel-n">%s</span></span>\n' "$label" "$n"
    printf '          <span class="cat-panel-pitch">%s</span>\n' "$(cat_pitch "$c")"
    printf '          <span class="cat-panel-tools">%s</span>\n' "$(cat_tool_names "$c" | tr -d '\n')"
    printf '          <span class="cat-panel-go">View %s<svg viewBox="0 0 16 16" aria-hidden="true" focusable="false"><path d="M3 8h9M8.5 4.5L12 8l-3.5 3.5" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></svg></span>\n' "$label"
    printf '        </a>\n'
  done
  printf '      </div>\n'
}

index_page () {
  page_open "Bluebonnet Studios — Software Catalog" \
    "Tools for document workflows, OCR routing, Lightroom catalogs, subsurface data and Android devices without Google — each listed with its version, platform and availability." \
    "catalog" "index.html"
cat <<HTML
  <div class="page-head">
$(art index crown)
    <div class="page-head-inner">
      <div>
        <p class="eyebrow">Software catalog</p>
        <h1>One job each, <span class="hl">wherever the work happens.</span></h1>
        <p>$(total_tools) applications across Windows, macOS, Lightroom, the browser and Android
           — document workflows, OCR routing, photo catalogs and subsurface data. Each is listed
           with its version, platform and availability, so you can see what exists, what is
           finished, and what you can actually get hold of.</p>
      </div>
      <div class="stats">
        <div><b>$(total_tools)</b><span>Tools</span></div>
        <div><b>$(printf '%s\n' "$CATEGORIES" | wc -l | tr -d ' ')</b><span>Categories</span></div>
        <div><b>$(count_status private)</b><span>Private releases</span></div>
      </div>
    </div>
  </div>

  <div class="layout">
HTML
  rail "index.html"
cat <<HTML
    <main class="content" id="main">
      <section>
        <h2 class="section-label">Four kinds of tool</h2>
        <p class="section-intro">Each category has its own page, with the full roster and every
           version, platform and status. Start wherever your problem lives.</p>
HTML
  category_panels
cat <<HTML
      </section>
HTML
  access_section
cat <<HTML
    </main>
  </div>
HTML
  page_close
}


# --- consistency check -------------------------------------------------------
# A tool can be added to CATALOG.txt before its page copy is written. That
# builds, but the page would be nearly empty, so say so rather than ship it
# quietly.
check_copy () {
  local missing=""
  # Category copy is keyed by the category name, which is HTML-escaped along
  # with everything else in CATEGORIES. A case pattern that still spells the
  # unescaped name matches nothing and yields an empty heading, so check it.
  printf '%s\n' "$CATEGORIES" | while IFS='|' read -r c page label; do
    [ -n "$c" ] || continue
    [ -n "$(cat_pitch "$c")" ] || echo "build: warning: category [$c] has no cat_pitch — its home-page panel will be blank" >&2
    [ -n "$(cat_head "$c")" ] || echo "build: warning: category [$c] has no cat_head — its page will have an empty heading" >&2
  done
  printf '%s\n' "$TOOLS" | while IFS=$'\t' read -r name slug rest; do
    [ -n "$slug" ] || continue
    if [ -z "$(tool_lede "$slug")" ]; then
      echo "build: warning: [$slug] has no tool_lede in build.sh" >&2
    fi
    if [ -z "$(tool_prose "$slug")" ]; then
      echo "build: warning: [$slug] has no tool_prose in build.sh — its page will be thin" >&2
    fi
    if [ -z "$(tool_meta_desc "$slug")" ]; then
      echo "build: warning: [$slug] has no tool_meta_desc in build.sh" >&2
    fi
  done
}

# Build the sitemap from the public page inventory, never from a filesystem
# glob: stale pages, unlisted apps and cached release documents are not entries.
# No <lastmod>: the catalog has one "updated" date, not one per page, and a wrong
# date teaches search engines to ignore the field.
sitemap () {
  printf '%s\n' '<?xml version="1.0" encoding="UTF-8"?>' '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">'
  {
    printf '%s\n' index.html about.html privacy.html downloads.html
    printf '%s\n' "$CATEGORIES" | cut -d'|' -f2
    printf '%s\n' "$TOOLS" | while IFS=$'\t' read -r name slug rest; do
      [ -n "$slug" ] && printf '%s.html\n' "$slug"
    done
    for slug in $DOWNLOAD_SLUGS; do printf 'download-%s.html\n' "$slug"; done
    if [ -n "$(tool_field apk-finder 1)" ]; then
      printf '%s\n' apk-finder-install-guide.html apk-finder-ru.html apk-finder-install-guide-ru.html
    fi
  } | while IFS= read -r page; do
    printf '  <url><loc>%s</loc></url>\n' "$(page_url "$page")"
  done
  printf '%s\n' '</urlset>'
}

# --- drive -------------------------------------------------------------------
check_copy

# Tools that have a download, in catalog order. Every one must have its three
# documents before any page is written, so a half-fetched state fails the build
# rather than publishing a download page with an empty section.
# An if, not a && chain: a chain that ends false on the last tool would make the
# whole substitution fail, and set -e would stop the build without a word.
DOWNLOAD_SLUGS="$(printf '%s\n' "$TOOLS" | while IFS=$'\t' read -r name slug rest; do
  if [ -n "$slug" ] && has_download "$slug"; then printf '%s\n' "$slug"; fi; done)"
for slug in $DOWNLOAD_SLUGS; do
  for kind in notes readme guide; do
    [ -f "$DOWNLOADS_DOCS/$slug/$kind.html" ] || {
      echo "build: $DOWNLOADS_DOCS/$slug/$kind.html not found — run 'bash fetch-downloads.sh'" >&2; exit 1; }
  done
done

index_page > index.html
about_page > about.html
privacy_page > privacy.html
downloads_page > downloads.html
printf '%s\n' "$CATEGORIES" | while IFS='|' read -r c page label; do
  category_page "$c" > "$page"
done
printf '%s\n' "$TOOLS" | while IFS=$'\t' read -r name slug rest; do
  [ -n "$slug" ] || continue
  tool_page "$slug" > "$slug.html"
done
for slug in $DOWNLOAD_SLUGS; do
  download_page "$slug" > "download-$slug.html"
done
if [ -n "$(tool_field apk-finder 1)" ]; then
  apk_install_guide > apk-finder-install-guide.html
  apk_product_ru > apk-finder-ru.html
  apk_install_guide_ru > apk-finder-install-guide-ru.html
fi
# A download page whose tool no longer has a download would keep offering a
# withdrawn release, so it goes. Only pages this build generates are touched.
for f in download-*.html; do
  [ -e "$f" ] || continue
  s="${f#download-}"; s="${s%.html}"
  case " $(printf '%s ' $DOWNLOAD_SLUGS)" in
    *" $s "*) ;;
    *) rm -f -- "$f"; echo "build: removed $f — $s no longer has a download" ;;
  esac
done
sitemap > sitemap.xml
printf 'User-agent: *\nAllow: /\n\nSitemap: %s/sitemap.xml\n' "$SITE_URL" > robots.txt
echo "built: index, about, privacy, downloads, $(printf '%s\n' "$DOWNLOAD_SLUGS" | grep -c .) download pages, $(printf '%s\n' "$CATEGORIES" | wc -l | tr -d ' ') categories, $(total_tools) tool pages — $(ls -1 *.html | wc -l | tr -d ' ') files"

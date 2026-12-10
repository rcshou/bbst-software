#!/usr/bin/env bash
# Regression tests for build.sh, run offline against a small fixture catalog in
# a scratch directory. Covers the version fallback and the page head contract.
#
#   bash tests/build.test.sh
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cp "$ROOT/build.sh" "$work/"

{
  printf '# slug\trepo\tsubpath\tname\tcategory\tplatform\tstatus\tsummary\t[version]\n'
  # A fetched version, with a stale authored one beside it: the fetched one wins.
  printf 'fetched\tacme/a\t\tFetched Tool\tBusiness\tWindows\tprivate\tA tool\t0.0.1\n'
  # Nothing fetched, an authored version: used, and marked as having no published release.
  printf 'authored\tacme/b\t\tAuthored Tool\tBusiness\tWindows\tdev\tA tool\t1.57.20\r\n'
  # Nothing fetched and nothing authored.
  printf 'bare\tacme/c\t\tBare Tool\tBusiness\tmacOS\tdev\tA tool\n'
  # A version file: the cached value is shown, marked.
  printf 'sourced\tacme/d\t\tSourced Tool\tBusiness\tWindows\tdev\tA tool\t@app/version.py\n'
  # A version file not yet fetched: a dash, never the path.
  printf 'unfetched\tacme/e\t\tUnfetched Tool\tBusiness\tWindows\tdev\tA tool\t@app/version.py\n'
  # A tool with a search-title phrase in build.sh: the title says what it does.
  printf 'apk-finder\tacme/f\t\tAPK Finder\tWeb & Mobile\tAndroid\tdev\tA tool\n'
} > "$work/CATALOG.txt"
printf '# slug\tversion\tlicense\nfetched\t2.0.0\tApache-2.0\nauthored\t—\tApache-2.0\nbare\t—\tNot stated\nsourced\t0.8.14\tProprietary\n' > "$work/catalog-cache.tsv"
printf '# slug\tversion\n' > "$work/downloads-cache.tsv"

( cd "$work" && bash build.sh ) > "$work/out.txt" 2>&1
rc=$?

pass=0; fail=0
check () {  # label | expected | actual
  if [ "$2" = "$3" ]; then pass=$((pass+1)); else fail=$((fail+1)); printf 'FAIL %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3"; fi
}
has () { grep -qF -- "$2" "$work/$1" && echo yes || echo no; }

check "build succeeds"                        0 "$rc"
check "fetched version wins"                  yes "$(has fetched.html '<dd>2.0.0</dd>')"
check "authored version used and marked"      yes "$(has authored.html '<dd>1.57.20<small class="ver-note">no published release</small></dd>')"
check "authored version in the roster"        yes "$(has business-tools.html '>1.57.20</td>')"
check "no version shows a dash, unmarked"     yes "$(has bare.html '<dd>—</dd>')"
check "fetched version is not marked"         no  "$(has fetched.html 'ver-note')"
check "version-file version marked"           yes "$(has sourced.html '<dd>0.8.14<small class="ver-note">no published release</small></dd>')"
check "unfetched version file shows a dash"   yes "$(has unfetched.html '<dd>—')"
check "version-file path never published"     0   "$(grep -l '@app/version.py' "$work"/*.html | wc -l | tr -d ' ')"
sources="$(grep -o 'srcset="[^"]*"' "$work/index.html" | cut -d'"' -f2)"
check "home crown offers both WebP copies"    2   "$(printf '%s\n' "$sources" | grep -c '\.webp$')"
check "every offered image exists"            ""  "$(for f in $sources; do [ -f "$ROOT/$f" ] || printf '%s ' "$f"; done)"
check "every page carries the CSP"            0   "$(grep -L 'http-equiv="Content-Security-Policy"' "$work"/*.html | wc -l | tr -d ' ')"
check "no page loads a third-party font"      0   "$(grep -l 'fonts.googleapis\|fonts.gstatic' "$work"/*.html | wc -l | tr -d ' ')"
check "no inline script"                      0   "$(grep -l '<script>' "$work"/*.html | wc -l | tr -d ' ')"
check "section labels are headings"           0   "$(grep -l '<p class="section-label">' "$work"/*.html | wc -l | tr -d ' ')"

# Discoverability: every page names its own address, the sitemap lists exactly the
# pages that exist, and robots.txt points at it.
site="$(sed -n 's/^SITE_URL="\(.*\)"$/\1/p' "$ROOT/build.sh")"
check "SITE_URL matches CNAME"                "https://$(tr -d '\r\n' < "$ROOT/CNAME")" "$site"
check "every page has a canonical link"       0   "$(grep -L '<link rel="canonical" href="' "$work"/*.html | wc -l | tr -d ' ')"
check "every page's og:url equals its canonical" 0 "$(for f in "$work"/*.html; do
  [ "$(sed -n 's/.*<link rel="canonical" href="\([^"]*\)".*/\1/p' "$f")" = "$(sed -n 's/.*<meta property="og:url" content="\([^"]*\)".*/\1/p' "$f")" ] || echo "$f"; done | wc -l | tr -d ' ')"
check "home page canonical is the site root"  yes "$(has index.html "<link rel=\"canonical\" href=\"$site/\" />")"
check "tool page canonical names its file"    yes "$(has fetched.html "<link rel=\"canonical\" href=\"$site/fetched.html\" />")"
check "sitemap lists every page once"         "$(ls "$work"/*.html | wc -l | tr -d ' ')" "$(grep -c '<loc>' "$work/sitemap.xml")"
check "sitemap lists a tool page"             yes "$(has sitemap.xml "<loc>$site/fetched.html</loc>")"
check "sitemap lists the home page as the root" yes "$(has sitemap.xml "<loc>$site/</loc>")"
check "sitemap names no page that is missing" ""  "$(sed -n 's|.*<loc>'"$site"'/\(.*\)</loc>.*|\1|p' "$work/sitemap.xml" | while read -r f; do [ -z "$f" ] || [ -f "$work/$f" ] || printf '%s ' "$f"; done)"
check "robots.txt names the sitemap"          yes "$(has robots.txt "Sitemap: $site/sitemap.xml")"
check "a tool with a phrase titles itself by what it does" yes "$(has apk-finder.html '<title>APK Finder — Install Android apps without Google Play Services</title>')"
check "a tool without a phrase keeps the plain title"      yes "$(has fetched.html '<title>Fetched Tool — Bluebonnet Studios</title>')"
check "no page title runs past 70 characters" 0 "$(for f in "$work"/*.html; do sed -n 's/.*<title>\(.*\)<\/title>.*/\1/p' "$f" | awk 'length($0)>70'; done | wc -l | tr -d ' ')"
check "robots.txt blocks nothing"             0   "$(grep -ci 'disallow' "$work/robots.txt")"

[ "$fail" = 0 ] || cat "$work/out.txt"
printf '%s passed, %s failed\n' "$pass" "$fail"
[ "$fail" = 0 ]

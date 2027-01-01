#!/usr/bin/env bash
# Regression tests for build.sh, run offline against a small fixture catalog in
# a scratch directory. Covers version fallback, the page head contract and SEO.
#
#   bash tests/build.test.sh
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cp "$ROOT/build.sh" "$ROOT/build-ru.sh" "$work/"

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
  # A released tool with a search-title phrase in build.sh: the title says what it does.
  printf 'apk-finder\tacme/private-app\t\tAPK Finder\tWeb & Mobile\tAndroid\treleased\tAn app finder\n'
} > "$work/CATALOG.txt"
printf '# slug\tversion\tlicense\nfetched\t2.0.0\tApache-2.0\nauthored\t—\tApache-2.0\nbare\t—\tNot stated\nsourced\t0.8.14\tProprietary\napk-finder\t9.8.7\tApache-2.0\n' > "$work/catalog-cache.tsv"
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
check "a tool with a phrase titles itself by what it does" yes "$(has apk-finder.html '<title>APK Finder — Android Apps for Chinese Cars Without Google Play</title>')"
check "a tool without a phrase keeps the plain title"      yes "$(has fetched.html '<title>Fetched Tool — Bluebonnet Studios</title>')"
# Characters, not bytes, whatever the locale: UTF-8 continuation bytes are dropped.
check "no page title runs past 70 characters" 0 "$(for f in "$work"/*.html; do sed -n 's/.*<title>\(.*\)<\/title>.*/\1/p' "$f" | LC_ALL=C tr -d '\200-\277' | LC_ALL=C awk 'length($0)>70'; done | wc -l | tr -d ' ')"
check "Google ownership file is unchanged"    "google-site-verification: google12f7084edf7d5a95.html" "$(cat "$ROOT/google12f7084edf7d5a95.html")"
check "Yandex ownership file keeps its code"   1   "$(grep -c '<body>Verification: d1e2dc3f44ebd5b4</body>' "$ROOT/yandex_d1e2dc3f44ebd5b4.html")"
check "Bing ownership file keeps its code"     1   "$(grep -c '<user>A05598DEB560487ACE30EE844323785E</user>' "$ROOT/BingSiteAuth.xml")"
check "robots.txt blocks nothing"             0   "$(grep -ci 'disallow' "$work/robots.txt")"

[ "$fail" = 0 ] || cat "$work/out.txt"

# Every real generated HTML page has one canonical, identical to its og:url;
# the sitemap uses that exact public inventory, not arbitrary files.
check_seo () {
  local f expected canonical og
  for f in "$work"/*.html; do
    [ "${f##*/}" = orphan.html ] && continue
    expected="https://dev.bbst.us/${f##*/}"
    [ "${f##*/}" = index.html ] && expected="https://dev.bbst.us/"
    canonical="$(sed -n 's/.*<link rel="canonical" href="\([^"]*\)".*/\1/p' "$f")"
    og="$(sed -n 's/.*<meta property="og:url" content="\([^"]*\)".*/\1/p' "$f")"
    check "one canonical for ${f##*/}" "$expected" "$canonical"
    check "matching og:url for ${f##*/}" "$expected" "$og"
    check "sitemap entry for ${f##*/}" 1 "$(grep -Fc "<loc>$expected</loc>" "$work/sitemap.xml")"
    check "Open Graph title for ${f##*/}" 1 "$(grep -c 'property="og:title"' "$f")"
    check "Open Graph description for ${f##*/}" 1 "$(grep -c 'property="og:description"' "$f")"
    check "Open Graph public image for ${f##*/}" 1 "$(grep -c 'property="og:image" content="https://dev.bbst.us/assets/bluebonnet-header-wordmark-light.png"' "$f")"
  done
  check "sitemap contains only generated pages" "$(for f in "$work"/*.html; do [ "${f##*/}" = orphan.html ] || printf "%s\n" "$f"; done | wc -l | tr -d ' ')" "$(grep -c '<loc>' "$work/sitemap.xml")"
}
check_seo
check "robots points to sitemap" yes "$(has robots.txt 'Sitemap: https://dev.bbst.us/sitemap.xml')"
check "escaped category title" yes "$(has web-apps.html 'content="Web &amp; Mobile — Bluebonnet Studios"')"
check "no download CTA without release" no "$(has apk-finder.html 'itemprop="downloadUrl"')"
check "no sitemap download entry without release" no "$(has sitemap.xml 'download-apk-finder.html')"
check "APK software schema" yes "$(has apk-finder.html 'itemtype="https://schema.org/SoftwareApplication"')"
check "APK privacy disclosure" yes "$(has apk-finder.html 'it receives your search terms and, when you open Updates, the names of some installed apps')"
check "APK false privacy claim removed" no "$(has apk-finder.html 'Nothing is transmitted.')"
check "APK quick start exists" yes "$(has apk-finder.html 'id="quick-start"')"
check "APK FAQ exists" yes "$(has apk-finder.html 'id="faq"')"
check "APK compatibility distinguishes tested and untested" yes "$(has apk-finder.html 'Not tested for this release')"
check "Leopard 7 testing is explicitly qualified" yes "$(has apk-finder.html 'Leopard 7</td><td data-label="Test status">Owner-reported testing')"
check "Android emulator testing distinguished from real vehicles" yes "$(has apk-finder.html 'the 0.24.1 test used an emulator, not a vehicle')"
check "APK privacy default repositories verified" yes "$(has privacy.html 'All three are on when you first install the app')"
check "APK stale default privacy claim removed" no "$(has privacy.html 'which are off until you enable them')"
check "APK update network disclosure" yes "$(has privacy.html 'in Settings asks GitHub, only when you tap it')"
check "Privacy effective date matches the policy" yes "$(has privacy.html 'Effective 31 December 2026.')"
check "Updates disclosure in the policy" yes "$(has privacy.html 'is sent the package names of installed apps')"
check "Guide states repository defaults" yes "$(has apk-finder-install-guide.html 'All three repositories are on when you first install the app')"
check "Guide discloses update network request" yes "$(has apk-finder-install-guide.html '&ldquo;Check for updates&rdquo; contacts GitHub only when you tap it')"
check "APK install guide linked from product" yes "$(has apk-finder.html 'href="apk-finder-install-guide.html"')"
check "APK guide has independent search title" yes "$(has apk-finder-install-guide.html '<title>How to Install Android Apps on a Car Without Google Play — APK Finder</title>')"
check "APK guide includes troubleshooting" yes "$(has apk-finder-install-guide.html 'id="troubleshooting"')"
check "APK guide no download link without release" no "$(has apk-finder-install-guide.html 'href="download-apk-finder.html')"
check "APK guide included in sitemap" yes "$(has sitemap.xml 'https://dev.bbst.us/apk-finder-install-guide.html')"

check_apk_languages () {
  local en ru f
  for en in apk-finder apk-finder-install-guide; do
    ru="$en-ru"
    check "English language for $en" yes "$(has "$en.html" '<html lang="en">')"
    check "Russian language for $ru" yes "$(has "$ru.html" '<html lang="ru">')"
    for f in "$en.html" "$ru.html"; do
      check "English alternate for $f" yes "$(has "$f" "<link rel=\"alternate\" hreflang=\"en\" href=\"https://dev.bbst.us/$en.html\"")"
      check "Russian alternate for $f" yes "$(has "$f" "<link rel=\"alternate\" hreflang=\"ru\" href=\"https://dev.bbst.us/$ru.html\"")"
      check "Default alternate for $f" yes "$(has "$f" "<link rel=\"alternate\" hreflang=\"x-default\" href=\"https://dev.bbst.us/$en.html\"")"
      check "Three language alternates for $f" 3 "$(grep -c 'rel="alternate" hreflang=' "$work/$f")"
    done
    for f in "$en.html" "$ru.html"; do
      check "one language switch on $f" 1 "$(grep -c 'class="lang-switch"' "$work/$f")"
      check "switch on $f links both languages" 2 "$(grep -c "<a href=\"\($en\|$ru\).html\" hreflang=\"[a-z]*\" lang=\"[a-z]*\" aria-label=" "$work/$f")"
    done
    check "English is current on $en" yes "$(has "$en.html" 'title="English" aria-current="true">EN</a>')"
    check "Russian is not current on $en" yes "$(has "$en.html" 'title="Русский">RU</a>')"
    check "Russian is current on $ru" yes "$(has "$ru.html" 'title="Русский" aria-current="true">RU</a>')"
    check "English is not current on $ru" yes "$(has "$ru.html" 'title="English">EN</a>')"
  done
}
check_apk_languages
check "tool without Russian text has no alternates" no "$(has fetched.html 'hreflang=')"
check "tool without Russian text has no switch" no "$(has fetched.html 'lang-switch')"
check "tool without Russian text has no Russian page" no "$(test -e "$work/fetched-ru.html" && echo yes || echo no)"
check "the build says so" yes "$(grep -q '\[fetched\] has no tool_prose_ru' "$work/out.txt" && echo yes || echo no)"
check "Russian roster links an untranslated tool to its English page" yes "$(has business-tools-ru.html '<a href="fetched.html">Fetched Tool</a>')"
# Every page with a switch has its pair, and a Russian page links to an English one
# only through hreflang or where no Russian page exists.
check_russian_pages () {
  local f base links
  for f in index about privacy downloads business-tools web-apps lightroom-plugins geoscience-tools; do
    check "Russian $f page" yes "$(has "$f-ru.html" '<html lang="ru">')"
    check "switch on $f" 1 "$(grep -c 'class="lang-switch"' "$work/$f.html")"
  done
  check "every switch has both pages" "" "$(for f in $(grep -l 'lang-switch' "$work"/*.html); do
    base="${f%.html}"; base="${base%-ru}"; [ -f "$base.html" ] && [ -f "$base-ru.html" ] || printf '%s ' "${f##*/}"; done)"
  check "Russian pages link to Russian pages" "" "$(for f in "$work"/*-ru.html; do
    links="$(sed 's/href="[^"]*" hreflang=//g' "$f" | grep -o 'href="[a-z0-9-]*\.html' | sed 's/href="//; s/\.html//' | sort -u)"
    for base in $links; do [ "$base" != "${base%-ru}" ] || [ ! -f "$work/$base-ru.html" ] || printf '%s>%s ' "${f##*/}" "$base"; done; done)"
}
check_russian_pages
check "Russian geoscience category wording" yes "$(has index-ru.html 'Геологоразведка')"
check "Russian private availability wording" yes "$(has index-ru.html 'По запросу')"
check "Russian policy has the same date" yes "$(has privacy-ru.html 'Действует с 31 декабря 2026 года.')"
check "Russian policy says the English text prevails" yes "$(has privacy-ru.html 'В случае расхождений преимущественную силу имеет')"
check "Russian policy links to the English text" yes "$(has privacy-ru.html '<a href="privacy.html" hreflang="en">английский текст</a>')"
check "Russian policy covers the same applications" "$(grep -c '<tr><td>' "$work/privacy.html")" "$(grep -c '<tr><td>' "$work/privacy-ru.html")"
check "Russian policy has the same sections" "$(grep -c '<h[23]' "$work/privacy.html")" "$(grep -c '<h[23]' "$work/privacy-ru.html")"
check "Russian policy has the Updates disclosure" yes "$(has privacy-ru.html 'ему отправляются имена пакетов установленных приложений')"
# Every catalogued tool has Russian text, with as many headings, list items and
# paragraphs as the English, so that an edit to one language alone is noticed.
shape () { grep -oE '<(h2|h3|li|p|tr)[ >]' | sort | uniq -c | tr -d '\n'; }
check "Russian tool text matches the English in shape" "" "$(
  eval "$(sed -n '/^tool_prose () {/,/^}/p' "$ROOT/build.sh")"; ru_text () { return 1; }; . "$ROOT/build-ru.sh"
  for slug in $(grep -v '^#' "$ROOT/CATALOG.txt" | cut -f1 | tr -d '\r'); do
    [ "$slug" = apk-finder ] && { [ -n "$(tool_prose_ru "$slug")" ] || printf '%s ' "$slug"; continue; }
    [ "$(tool_prose "$slug" | shape)" = "$(tool_prose_ru "$slug" | shape)" ] || printf '%s ' "$slug"
    for part in summary subtitle title_phrase meta_desc lede; do [ -n "$("tool_${part}_ru" "$slug")" ] || printf '%s:%s ' "$slug" "$part"; done
  done)"
check "Russian product localized title" yes "$(has apk-finder-ru.html '<title>APK Finder — Android-приложения для китайских авто без Google Play</title>')"
check "Russian guide localized title" yes "$(has apk-finder-install-guide-ru.html '<title>Как установить приложения на магнитолу без Google Play — APK Finder</title>')"
check "Russian Leopard 7 qualification" yes "$(has apk-finder-ru.html 'По сообщению разработчика, приложение тестировалось на Leopard 7. Версия Android, версия прошивки и подробные результаты не указаны.')"
check "Russian emulator qualification" yes "$(has apk-finder-ru.html 'версия 0.24.1 проверялась в эмуляторе, не на автомобиле')"
check "Russian guide troubleshooting anchor" yes "$(has apk-finder-install-guide-ru.html 'id="troubleshooting"')"
check "Russian product guide link" yes "$(has apk-finder-ru.html 'href="apk-finder-install-guide-ru.html"')"
check "Russian guide product compatibility link" yes "$(has apk-finder-install-guide-ru.html 'href="apk-finder-ru.html#compatibility"')"
for f in apk-finder-ru.html apk-finder-install-guide-ru.html; do
  check "No Russian release link without release in $f" no "$(has "$f" 'href="download-apk-finder')"
done

# A published release must supply the CTA, software version and download page;
# the sitemap must ignore an unrelated existing HTML file and unpublished apps.
printf '<p>An old page</p>\n' > "$work/orphan.html"
printf 'apk-finder\t9.8.7\tapk-finder-v9.8.7\tfalse\t2026-01-02\thttps://example.com/release\tfixture.apk\t1234\t\thttps://example.com/fixture.apk\n' >> "$work/downloads-cache.tsv"
mkdir -p "$work/downloads-docs/apk-finder"
for kind in notes readme guide; do printf '<p>Fixture %s</p>\n' "$kind" > "$work/downloads-docs/apk-finder/$kind.html"; done
( cd "$work" && bash build.sh ) > "$work/published-out.txt" 2>&1
check "published fixture builds" 0 "$?"
check_seo
check_apk_languages
check_russian_pages
check "orphan is not indexed in sitemap" no "$(has sitemap.xml 'orphan.html')"
check "private repo is not exposed in sitemap" no "$(has sitemap.xml 'acme/private-app')"
check "APK release CTA" yes "$(has apk-finder.html 'itemprop="downloadUrl" href="download-apk-finder.html#files"')"
check "APK schema release version derives from caches" yes "$(has apk-finder.html 'itemprop="softwareVersion" content="9.8.7"')"
check "download title targets searches and derives version" yes "$(has download-apk-finder.html '<title>Download APK Finder 9.8.7 — Android Apps Without Google Play</title>')"
check "download file remains cache-derived" yes "$(has download-apk-finder.html 'href="https://example.com/fixture.apk"')"
check "APK guide link from download page" yes "$(has download-apk-finder.html 'href="apk-finder-install-guide.html"')"
check "APK guide links to current download" yes "$(has apk-finder-install-guide.html 'href="download-apk-finder.html#files"')"
check "APK guide links to release user guide" yes "$(has apk-finder-install-guide.html 'href="download-apk-finder.html#guide"')"
check "APK guide describes split package installs" yes "$(has apk-finder-install-guide.html 'Games with separate data files and encrypted APKM files need another installer')"
# Facts that stopped being true in APK Finder 0.25.0 must not return in either language.
for f in apk-finder apk-finder-install-guide apk-finder-ru apk-finder-install-guide-ru; do
  check "no removed verification setting in $f" 0 "$(grep -c 'verification is enabled\|проверка включена\|включённой проверке' "$work/$f.html")"
  check "no old split-package limit in $f" 0 "$(grep -c 'not receive the same\|не проходят такую же' "$work/$f.html")"
done
for f in apk-finder-install-guide apk-finder-ru apk-finder-install-guide-ru; do
  check "Updates disclosure in $f" 1 "$(grep -c 'the package names of installed apps\|имена пакетов установленных приложений' "$work/$f.html")"
done
check "Download page links to Russian guide" yes "$(has download-apk-finder.html 'href="apk-finder-install-guide-ru.html"')"
for f in apk-finder-ru.html apk-finder-install-guide-ru.html; do
  check "Russian localized release CTA in $f" yes "$(has "$f" 'href="download-apk-finder-ru.html#files">Скачать APK Finder')"
  check "Russian page does not claim localized app UI in $f" no "$(has "$f" 'Русский интерфейс')"
done
check "Russian guide links to the release guide" yes "$(has apk-finder-install-guide-ru.html 'href="download-apk-finder-ru.html#guide"')"
check "Russian installation guide names the actual Files section" yes "$(has apk-finder-install-guide-ru.html 'из раздела «Файлы»')"
check "Russian download Files section heading" yes "$(has download-apk-finder-ru.html '<h2 class="section-label">Файлы</h2>')"
check "Russian download page marks the documents as English" 3 "$(grep -c '<div class="prose doc" lang="en">' "$work/download-apk-finder-ru.html")"
check "Russian download page offers the same file" yes "$(has download-apk-finder-ru.html 'href="https://example.com/fixture.apk">Скачать')"
check "the build keeps the Russian download page" no "$(grep -q 'removed download-apk-finder-ru' "$work/published-out.txt" && echo yes || echo no)"

for anchor in files notes readme guide; do
  check "preserved download anchor $anchor" yes "$(has download-apk-finder.html "id=\"$anchor\"")"
done

printf 'apk-finder\t9.8.8\tApache-2.0\n' >> "$work/catalog-cache.tsv"
( cd "$work" && bash build.sh ) > "$work/mismatch-out.txt" 2>&1
check "mismatched release fixture builds" 0 "$?"
check "APK version omitted if public release differs" no "$(has apk-finder.html 'itemprop="softwareVersion"')"
check "APK download remains visible when versions differ" yes "$(has apk-finder.html 'itemprop="downloadUrl"')"

# A new build without the catalogued app must not advertise its guide in sitemap.
mkdir -p "$work/unlisted"
cp "$ROOT/build.sh" "$ROOT/build-ru.sh" "$work/catalog-cache.tsv" "$work/downloads-cache.tsv" "$work/unlisted/"
grep -v '^apk-finder[[:space:]]' "$work/CATALOG.txt" > "$work/unlisted/CATALOG.txt"
( cd "$work/unlisted" && bash build.sh ) > "$work/unlisted-out.txt" 2>&1
check "unlisted APK fixture builds" 0 "$?"
check "unlisted APK guide not generated" no "$(test -e "$work/unlisted/apk-finder-install-guide.html" && echo yes || echo no)"
check "unlisted APK guide not included in sitemap" no "$(has unlisted/sitemap.xml 'apk-finder-install-guide.html')"
for f in apk-finder-ru.html apk-finder-install-guide-ru.html; do
  check "unlisted Russian page $f not generated" no "$(test -e "$work/unlisted/$f" && echo yes || echo no)"
  check "unlisted Russian page $f not indexed" no "$(has unlisted/sitemap.xml "$f")"
done

[ "$fail" = 0 ] || cat "$work/out.txt" "$work/published-out.txt" "$work/mismatch-out.txt" "$work/unlisted-out.txt"
printf '%s passed, %s failed\n' "$pass" "$fail"
[ "$fail" = 0 ]

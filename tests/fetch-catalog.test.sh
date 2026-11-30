#!/usr/bin/env bash
# Regression tests for fetch-catalog.sh, run offline. gh is replaced on PATH by a
# stub that replays fixed repository data, so the version rules are exercised
# without a network.
#
#   bash tests/fetch-catalog.test.sh
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/repos"

# Each fake repository is a folder under $FAKE_REPOS holding `license` (the SPDX
# id), an optional `licensetext` (the licence file GitHub serves), an optional
# `release` (latest release tag), an optional `releases` (every
# published release tag, one per line), an optional `tags` (one tag per line) and
# any repository content, served base64-encoded.
cat > "$work/bin/gh" <<'SH'
#!/usr/bin/env bash
[ "$*" = "auth status" ] && exit 0
for a in "$@"; do case "$a" in repos/*) target="${a#repos/}" ;; esac; done
jq=""; prev=""
for a in "$@"; do [ "$prev" = "--jq" ] && jq="$a"; prev="$a"; done
case "$target" in
  */license)         f="$FAKE_REPOS/${target%/license}/licensetext"; [ -f "$f" ] || exit 1; base64 < "$f" | tr -d '\n' ;;
  */releases/latest) f="$FAKE_REPOS/${target%/releases/latest}/release"; [ -f "$f" ] || exit 1; cat "$f" ;;
  */releases\?*)     f="$FAKE_REPOS/${target%/releases\?*}/releases"; [ -f "$f" ] && cat "$f"; exit 0 ;;
  */tags*)           f="$FAKE_REPOS/${target%%/tags*}/tags"; [ -f "$f" ] && cat "$f"; exit 0 ;;
  */contents/*)      f="$FAKE_REPOS/${target%%/contents/*}/${target#*/contents/}"
                     # `base64 -w0` is GNU-only; BSD base64 wraps by default and
                     # has no -w, so fold the newlines out instead.
                     [ -f "$f" ] || exit 1; base64 < "$f" | tr -d '\n' ;;
  *)                 d="$FAKE_REPOS/$target"; [ -d "$d" ] || exit 1
                     case "$jq" in .name) basename "$d" ;; *) cat "$d/license" ;; esac ;;
esac
SH
chmod +x "$work/bin/gh"

repo () {  # owner/name | license
  mkdir -p "$work/repos/$1"; printf '%s\n' "$2" > "$work/repos/$1/license"
}

pass=0; fail=0
check () {  # label | expected | actual
  if [ "$2" = "$3" ]; then pass=$((pass+1)); else fail=$((fail+1)); printf 'FAIL %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3"; fi
}
version_of () { awk -F'\t' -v s="$1" '!/^#/ && $1==s {print $2}' "$work/cache.tsv"; }

# A release tag with a product prefix, as Project2Excel publishes.
repo acme/prefixed Apache-2.0; printf 'prefixed-v1.0.12\n' > "$work/repos/acme/prefixed/release"
# A bare "v" tag.
repo acme/plain Apache-2.0;    printf 'v2.3.4\n' > "$work/repos/acme/plain/release"
# No release: the highest bare version tag wins, and a prefixed tag is ignored.
repo acme/tagged Apache-2.0;   printf 'v1.9.6\nv1.10.0\nother-v9.9.9\n' > "$work/repos/acme/tagged/tags"
# A tag that is not a version is shown as it is, not mangled.
repo acme/named Apache-2.0;    printf 'nightly\n' > "$work/repos/acme/named/release"
# A Lightroom plugin: the version comes from Info.lua, whatever the tags say.
repo acme/plugin Apache-2.0;   printf 'v7.0.0\n' > "$work/repos/acme/plugin/release"
mkdir -p "$work/repos/acme/plugin/Tool.lrplugin"
printf 'return {\n  VERSION = { major = 2, minor = 1, revision = 0, build = 1, },\n}\n' > "$work/repos/acme/plugin/Tool.lrplugin/Info.lua"
# One repository publishing two apps, as Project2Excel and Excel2Project do. The
# sibling's release is the one GitHub calls "latest", and 1.9.0 sorts after
# 1.10.0 as text.
repo acme/shared Apache-2.0
printf 'second-v0.9.22\nfirst-v1.9.0\nfirst-v1.10.0\n' > "$work/repos/acme/shared/releases"
printf 'second-v0.9.22\n' > "$work/repos/acme/shared/release"

# A project whose release lags its version file.
repo acme/lagging Apache-2.0;  printf 'v0.4.3\n' > "$work/repos/acme/lagging/release"
mkdir -p "$work/repos/acme/lagging/app"
printf '"""Version."""\n\n__version__ = "0.8.14"\n' > "$work/repos/acme/lagging/app/version.py"
# Licence files GitHub cannot identify.
repo acme/closed NOASSERTION
printf 'Copyright (c) 2026 Acme. All rights reserved.\n\nThis software and its documentation are\nproprietary to Acme.\n' > "$work/repos/acme/closed/licensetext"
repo acme/unclear NOASSERTION
printf 'All rights reserved. Do not remove proprietary notices.\n' > "$work/repos/acme/unclear/licensetext"

{
  printf '# slug\trepo\tsubpath\tname\tcategory\tplatform\tstatus\tsummary\n'
  printf 'prefixed\tacme/prefixed\t\tP\tBusiness\tWindows\tprivate\ts\n'
  printf 'plain\tacme/plain\t\tP\tBusiness\tWindows\tprivate\ts\n'
  printf 'tagged\tacme/tagged\t\tT\tBusiness\tWindows\tprivate\ts\r\n'
  printf 'named\tacme/named\t\tN\tBusiness\tWindows\tprivate\ts\n'
  printf 'plugin\tacme/plugin\tTool.lrplugin\tL\tLightroom\tPlugin\tprivate\ts\n'
  # The optional ninth column: an authored version beside a real release is
  # reported, and one with nothing to fetch is left for build.sh to use.
  printf 'stale\tacme/plain\t\tS\tBusiness\tWindows\tprivate\ts\t0.0.1\n'
  printf 'unreleased\tacme/norelease\t\tU\tBusiness\tWindows\tdev\ts\t3.0.0\n'
  printf 'first\tacme/shared\t\tF\tBusiness\tWindows\tprivate\ts\n'
  printf 'second\tacme/shared\t\tS\tBusiness\tWindows\tprivate\ts\n'
  # A third app in that repository with nothing of its own published.
  printf 'third\tacme/shared\t\tT\tBusiness\tWindows\tdev\ts\n'
  # A "@path" ninth column reads the project's own version file.
  printf 'lagging\tacme/lagging\t\tL\tBusiness\tWindows\tprivate\ts\t@app/version.py\r\n'
  printf 'lost\tacme/lagging\t\tL\tBusiness\tWindows\tprivate\ts\t@app/missing.py\n'
  printf 'closed\tacme/closed\t\tC\tBusiness\tWindows\tprivate\ts\n'
  printf 'unclear\tacme/unclear\t\tU\tBusiness\tWindows\tprivate\ts\n'
} > "$work/catalog.txt"
repo acme/norelease Apache-2.0
printf '# slug\tversion\tlicense\nlost\t0.7.0\tApache-2.0\nunclear\t1.0.0\tMIT\n' > "$work/cache.tsv"

( cd "$work" && PATH="$work/bin:$PATH" FAKE_REPOS="$work/repos" \
    CATALOG_FILE="$work/catalog.txt" CACHE_FILE="$work/cache.tsv" \
    bash "$ROOT/fetch-catalog.sh" ) > "$work/out.txt" 2>&1
rc=$?

check "fetch succeeds"                    0 "$rc"
check "product-prefixed release tag"      "1.0.12" "$(version_of prefixed)"
check "bare v release tag"                "2.3.4" "$(version_of plain)"
check "highest bare tag without release"  "1.10.0" "$(version_of tagged)"
check "non-version tag left as it is"     "nightly" "$(version_of named)"
check "plugin version from Info.lua"      "2.1.0" "$(version_of plugin)"
check "release still wins over authored"  "2.3.4" "$(version_of stale)"
check "authored beside release is warned" "0" "$(grep -q 'remove the authored version (0.0.1) for stale' "$work/out.txt"; echo $?)"
check "nothing fetched stays unversioned" "—" "$(version_of unreleased)"
check "no warning without a release"      "1" "$(grep -q 'for unreleased' "$work/out.txt"; echo $?)"
# Shared-repository finding, 2026-11-28: "latest" can belong to a sibling app.
check "own release beats sibling latest"  "1.10.0" "$(version_of first)"
check "sibling reads its own release"     "0.9.22" "$(version_of second)"
check "sibling release is never borrowed" "—" "$(version_of third)"

licence_of () { awk -F'\t' -v s="$1" '!/^#/ && $1==s {print $3}' "$work/cache.tsv"; }
check "version file wins over release"    "0.8.14" "$(version_of lagging)"
check "unreadable version file keeps last" "0.7.0" "$(version_of lost)"
check "unreadable version file is warned" "0" "$(grep -q 'app/missing.py gave no __version__' "$work/out.txt"; echo $?)"
check "proprietary licence recognised"    "Proprietary" "$(licence_of closed)"
check "other unidentified licence kept"   "MIT" "$(licence_of unclear)"

[ "$fail" = 0 ] || cat "$work/out.txt"
printf '%s passed, %s failed\n' "$pass" "$fail"
[ "$fail" = 0 ]

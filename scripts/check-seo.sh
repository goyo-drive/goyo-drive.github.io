#!/bin/sh
# Usage: scripts/check-seo.sh <unused|sitemap|robots|redirects>
set -e
cd "$(dirname "$0")/.."
BASE=https://goyo-drive.github.io
case "$1" in
unused)
  test ! -e albumate/style.css && test ! -e albumate/icon.png
  test -z "$(find albumate -type f ! -name index.html)" ;;
sitemap)
  xmllint --noout sitemap.xml
  pages=$(find . -name index.html -not -path './.git/*' -not -path './albumate/*' | sed 's|^\./||; s|index.html$||' | sort)
  locs=$(sed -n 's|.*<loc>'"$BASE"'/\(.*\)</loc>.*|\1|p' sitemap.xml | sort)
  test "$pages" = "$locs"
  ! grep -q albumate sitemap.xml ;;
robots)
  grep -qx 'User-agent: \*' robots.txt
  grep -qx 'Allow: /' robots.txt
  grep -qx "Sitemap: $BASE/sitemap.xml" robots.txt ;;
redirects)
  for f in albumate/index.html albumate/privacy/index.html albumate/support/index.html; do
    grep -q 'http-equiv="refresh"' "$f"; grep -q 'url=/fewshot/' "$f"
  done ;;
*) echo "unknown check: $1" >&2; exit 2 ;;
esac
echo "ok: $1"

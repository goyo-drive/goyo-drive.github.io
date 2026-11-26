#!/bin/sh
# Usage: scripts/check-seo.sh [unused|sitemap|robots|redirects|all]
# With no argument, or all, runs unused, sitemap, robots, and redirects.
set -e
cd "$(dirname "$0")/.."
BASE=https://goyo-drive.github.io

usage() {
  echo "Usage: scripts/check-seo.sh [unused|sitemap|robots|redirects|all]" >&2
  echo "With no argument, or all, runs unused, sitemap, robots, and redirects." >&2
  exit 2
}

run_unused() {
  test ! -e albumate/style.css && test ! -e albumate/icon.png
  test -z "$(find albumate -type f ! -name index.html)"
}

run_sitemap() {
  xmllint --noout sitemap.xml
  pages=$(find . -name index.html -not -path './.git/*' -not -path './albumate/*' | sed 's|^\./||; s|index.html$||' | sort)
  locs=$(sed -n 's|.*<loc>'"$BASE"'/\(.*\)</loc>.*|\1|p' sitemap.xml | sort)
  test "$pages" = "$locs"
  if grep -q albumate sitemap.xml; then
    exit 1
  fi
  # One YYYY-MM-DD lastmod on every url. A missing or malformed date fails the check.
  awk '
    BEGIN { urls = 0; n = 0; bad = 0; missing = 0; open = 0; has = 0 }
    /<url>/ {
      if (open && !has) missing++
      urls++
      open = 1
      has = 0
    }
    /<lastmod>/ {
      has = 1
      n++
      if ($0 !~ /<lastmod>[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]<\/lastmod>/) bad++
    }
    END {
      if (open && !has) missing++
      if (urls < 1 || n != urls || missing || bad) exit 1
    }
  ' sitemap.xml
}

run_robots() {
  grep -qx 'User-agent: \*' robots.txt
  grep -qx 'Allow: /' robots.txt
  grep -qx "Sitemap: $BASE/sitemap.xml" robots.txt
}

run_redirects() {
  for f in albumate/index.html albumate/privacy/index.html albumate/support/index.html; do
    grep -q 'http-equiv="refresh"' "$f"
    grep -q 'url=/fewshot/' "$f"
  done
}

if [ $# -eq 0 ] || [ "$1" = all ]; then
  for name in unused sitemap robots redirects; do
    "run_$name"
    echo "ok: $name"
  done
  exit 0
fi

case "$1" in
  unused) run_unused ;;
  sitemap) run_sitemap ;;
  robots) run_robots ;;
  redirects) run_redirects ;;
  *) usage ;;
esac
echo "ok: $1"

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
  # One YYYY-MM-DD lastmod on every url, matching each page's latest git commit date.
  entries=$(awk -v base="$BASE/" '
    BEGIN { urls = 0; n = 0; bad = 0; missing = 0; open = 0; has = 0; loc = ""; mod = "" }
    /<url>/ {
      if (open && (!has || loc == "")) missing++
      urls++
      open = 1
      has = 0
      loc = ""
      mod = ""
    }
    /<loc>/ {
      if (match($0, /<loc>[^<]*<\/loc>/)) {
        loc = substr($0, RSTART + 5, RLENGTH - 11)
      } else {
        bad++
      }
    }
    /<lastmod>/ {
      has = 1
      n++
      if ($0 !~ /<lastmod>[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]<\/lastmod>/) {
        bad++
      } else if (match($0, /<lastmod>[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]<\/lastmod>/)) {
        mod = substr($0, RSTART + 9, 10)
      }
    }
    /<\/url>/ {
      if (!open || !has || loc == "" || mod == "") {
        missing++
      } else if (index(loc, base) != 1) {
        bad++
      } else {
        rel = substr(loc, length(base) + 1)
        printf "%sindex.html\t%s\n", rel, mod
      }
      open = 0
    }
    END {
      if (open && (!has || loc == "")) missing++
      if (urls < 1 || n != urls || missing || bad) exit 1
    }
  ' sitemap.xml)
  tab=$(printf '\t')
  while IFS="$tab" read -r file mod; do
    [ -n "$file" ] || exit 1
    gitdate=$(git log -1 --format=%cs -- "$file" 2>/dev/null) || exit 1
    if [ -z "$gitdate" ] || [ "$mod" != "$gitdate" ]; then
      echo "sitemap lastmod mismatch for $file: sitemap=$mod git=$gitdate" >&2
      exit 1
    fi
  done <<EOF
$entries
EOF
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

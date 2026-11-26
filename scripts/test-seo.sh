#!/bin/sh
# One criterion at a time: order-none, order-all, usage, readme, lastmod.
set -e
cd "$(dirname "$0")/.."

expected="ok: unused
ok: sitemap
ok: robots
ok: redirects"

case "$1" in
order-none)
  out=$(scripts/check-seo.sh 2>&1) || exit 1
  test "$out" = "$expected"
  ;;
order-all)
  out=$(scripts/check-seo.sh all 2>&1) || exit 1
  test "$out" = "$expected"
  ;;
usage)
  set +e
  out=$(scripts/check-seo.sh not-a-check 2>&1)
  code=$?
  set -e
  test "$code" -eq 2
  line1=$(printf '%s\n' "$out" | sed -n '1p')
  line2=$(printf '%s\n' "$out" | sed -n '2p')
  test "$(printf '%s\n' "$out" | wc -l | tr -d ' ')" -eq 2
  test "$line1" = "Usage: scripts/check-seo.sh [unused|sitemap|robots|redirects|all]"
  test "$line2" = "With no argument, or all, runs unused, sitemap, robots, and redirects."
  ;;
readme)
  grep -F -x -q -- '- Run `scripts/check-seo.sh` with no argument, or with `all`, to run unused, sitemap, robots, and redirects.' README.md
  ;;
lastmod)
  urls=0
  while IFS= read -r line; do
    urls=$((urls + 1))
    loc=$(printf '%s\n' "$line" | sed -n 's|.*<loc>https://goyo-drive.github.io/\([^<]*\)</loc>.*|\1|p')
    mod=$(printf '%s\n' "$line" | sed -n 's|.*<lastmod>\([^<]*\)</lastmod>.*|\1|p')
    printf '%s\n' "$mod" | grep -q '^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$'
    gitdate=$(git log -1 --format=%cs -- "${loc}index.html")
    test -n "$gitdate"
    test "$mod" = "$gitdate"
  done <<EOF
$(grep '<url>' sitemap.xml)
EOF
  test "$urls" -eq 8
  scripts/check-seo.sh sitemap >/dev/null

  tmp=$(mktemp -d /tmp/pq-seo-lastmod.XXXXXX)
  trap 'rm -rf "$tmp"' EXIT
  tar -C . --exclude .git -cf - . | tar -C "$tmp" -xf -
  sed 's|<lastmod>[^<]*</lastmod>|<lastmod>not-a-date</lastmod>|' "$tmp/sitemap.xml" > "$tmp/sitemap.xml.new"
  mv "$tmp/sitemap.xml.new" "$tmp/sitemap.xml"
  set +e
  "$tmp/scripts/check-seo.sh" sitemap >/dev/null 2>&1
  code=$?
  set -e
  test "$code" -ne 0
  ;;
*)
  echo "unknown test: $1" >&2
  exit 2
  ;;
esac

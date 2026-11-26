#!/bin/sh
# One criterion at a time: order-none, order-all, usage, readme, lastmod,
# lastmod-match, lastmod-mismatch-page, lastmod-mismatch-root.
set -e
cd "$(dirname "$0")/.."

make_cloned_repo() {
  dir="$1"
  git clone -q . "$dir"
  cp scripts/check-seo.sh "$dir/scripts/check-seo.sh"
  cp sitemap.xml "$dir/sitemap.xml"
  chmod +x "$dir/scripts/check-seo.sh"
}

make_dated_repo() {
  dir="$1"
  git init -q "$dir"
  mkdir -p "$dir/scripts" "$dir/fewshot"
  cp scripts/check-seo.sh "$dir/scripts/check-seo.sh"
  chmod +x "$dir/scripts/check-seo.sh"
  printf '<!doctype html><title>root</title>\n' > "$dir/index.html"
  printf '<!doctype html><title>fewshot</title>\n' > "$dir/fewshot/index.html"
  git -C "$dir" add index.html
  GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com \
    GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com \
    GIT_AUTHOR_DATE="2026-01-10T12:00:00Z" GIT_COMMITTER_DATE="2026-01-10T12:00:00Z" \
    git -C "$dir" -c commit.gpgsign=false commit -q -m "commit root"
  git -C "$dir" add fewshot/index.html
  GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com \
    GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com \
    GIT_AUTHOR_DATE="2026-02-20T12:00:00Z" GIT_COMMITTER_DATE="2026-02-20T12:00:00Z" \
    git -C "$dir" -c commit.gpgsign=false commit -q -m "commit fewshot"
}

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
lastmod-match)
  scripts/check-seo.sh sitemap >/dev/null

  tmp=$(mktemp -d /tmp/pq-seo-match.XXXXXX)
  trap 'rm -rf "$tmp"' EXIT
  make_dated_repo "$tmp"
  cat > "$tmp/sitemap.xml" <<'XML'
<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
  <url><loc>https://goyo-drive.github.io/</loc><lastmod>2026-01-10</lastmod></url>
  <url><loc>https://goyo-drive.github.io/fewshot/</loc><lastmod>2026-02-20</lastmod></url>
</urlset>
XML
  "$tmp/scripts/check-seo.sh" sitemap >/dev/null
  ;;
lastmod-mismatch-page)
  tmp=$(mktemp -d /tmp/pq-seo-page.XXXXXX)
  trap 'rm -rf "$tmp"' EXIT
  make_cloned_repo "$tmp"
  sed 's|<loc>https://goyo-drive.github.io/fewshot/</loc><lastmod>[^<]*</lastmod>|<loc>https://goyo-drive.github.io/fewshot/</loc><lastmod>2020-01-01</lastmod>|' "$tmp/sitemap.xml" > "$tmp/sitemap.xml.new"
  mv "$tmp/sitemap.xml.new" "$tmp/sitemap.xml"
  set +e
  "$tmp/scripts/check-seo.sh" sitemap >/dev/null 2>&1
  code=$?
  set -e
  test "$code" -eq 1
  ;;
lastmod-mismatch-root)
  tmp=$(mktemp -d /tmp/pq-seo-root.XXXXXX)
  tmp2=$(mktemp -d /tmp/pq-seo-swap.XXXXXX)
  trap 'rm -rf "$tmp" "$tmp2"' EXIT
  make_cloned_repo "$tmp"
  sed 's|<loc>https://goyo-drive.github.io/</loc><lastmod>[^<]*</lastmod>|<loc>https://goyo-drive.github.io/</loc><lastmod>2020-01-01</lastmod>|' "$tmp/sitemap.xml" > "$tmp/sitemap.xml.new"
  mv "$tmp/sitemap.xml.new" "$tmp/sitemap.xml"
  set +e
  "$tmp/scripts/check-seo.sh" sitemap >/dev/null 2>&1
  code=$?
  set -e
  test "$code" -eq 1

  make_dated_repo "$tmp2"
  cat > "$tmp2/sitemap.xml" <<'XML'
<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
  <url><loc>https://goyo-drive.github.io/</loc><lastmod>2026-02-20</lastmod></url>
  <url><loc>https://goyo-drive.github.io/fewshot/</loc><lastmod>2026-01-10</lastmod></url>
</urlset>
XML
  set +e
  "$tmp2/scripts/check-seo.sh" sitemap >/dev/null 2>&1
  code2=$?
  set -e
  test "$code2" -eq 1
  ;;
*)
  echo "unknown test: $1" >&2
  exit 2
  ;;
esac

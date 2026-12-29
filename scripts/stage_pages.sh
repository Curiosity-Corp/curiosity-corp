#!/bin/sh
# The Pages artifact must not expose old briefs, internal guidance or form handlers.
# Export the Git index in a fresh directory. With no destination, test that export.
set -eu
cd "$(dirname "$0")/.."
if [ "$#" -eq 0 ]; then
    scratch=${TMPDIR:-/var/tmp}
    [ "$scratch" != /tmp ] || scratch=/var/tmp
    stage=$(mktemp -d "$scratch/crc-pages.XXXXXXXX")
    trap 'rm -rf "$stage"' EXIT
else
    stage=$1
    mkdir "$stage"
fi

git ls-files -z -- CNAME .nojekyll LICENSE LICENSES.md llms.txt robots.txt \
    site.webmanifest sitemap.xml '*.html' 'colors/*.css' 'css/*.css' \
    'css/fonts/*.woff2' css/fonts/OFL-LICENSE.txt 'js/*.js' 'vendor/*.js' 'vendor/*.css' \
    'images/*.avif' 'images/*.gif' 'images/*.ico' 'images/*.jpg' 'images/*.png' \
    'images/*.svg' 'images/*.webp' ':!images/favicon/old/*' ':!images/*blossom*' \
    ':!images/*tao*' ':!images/*tli_*' ':!images/*info-mail*' ':!images/*info-welcome*' \
    ':!images/*get-involved-success*' > "$stage/paths"
git checkout-index --prefix="$stage/site/" --stdin -z < "$stage/paths"

for file in index.html 404.html CNAME sitemap.xml images/logo.svg images/logo_white.svg; do
    test -s "$stage/site/$file" || { echo "Missing public file: $file" >&2; exit 1; }
done
for private in briefs docs scripts api mail info/images README.md image-manifest.csv; do
    test ! -e "$stage/site/$private" || { echo "Unexpected public path: $private" >&2; exit 1; }
done

if [ "$#" -eq 0 ]; then
    # Exercise the same link checker against the isolated copy in CI only.
    mkdir "$stage/site/scripts"
    cp scripts/check_links.py scripts/known-broken-links.txt "$stage/site/scripts/"
    python3 -I "$stage/site/scripts/check_links.py"
fi

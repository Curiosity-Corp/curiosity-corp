#!/bin/sh
# Inspect the pages actually published, including pages outside the menus.
# Print filenames only. A broken form can include private fields in its markup.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
failed=0

reject() {
    pattern=$1
    shift
    if grep -Eil "$pattern" "$@"; then
        printf 'Retired public content matched %s\n' "$pattern" >&2
        failed=1
    else
        result=$?
        [ "$result" -eq 1 ] || exit "$result"
    fi
}

set -- ./*.html ./*/*.html
reject 'curiosity[[:space:]]+corporation|tao[[:space:]]*learning|iblossom' \
    "$@" llms.txt sitemap.xml site.webmanifest image-manifest.csv js/*.js
reject 'images/logo\.(avif|png)|pending[^<]{0,60}(exempt|501|IRS)|(exempt|501|IRS)[^<]{0,60}pending' "$@" llms.txt

for old in images/logo.avif images/logo.png cause/iblossom.html; do
    if [ -e "$old" ]; then
        echo "Retired asset or page remains: $old" >&2
        failed=1
    fi
done

for page do
    for mark in logo.svg logo_white.svg; do
        if ! grep -Fq "images/$mark" "$page"; then
            echo "Missing CRC mark $mark in $page" >&2
            failed=1
        fi
    done
done

for page in advocate careers chapter contact internship job-shadow mentorship ngo-training volunteer; do
    file=get-involved/$page.html
    if ! grep -Fq '<address>' "$file" || ! grep -Fq 'Ravenswood, WV' "$file"; then
        echo "Missing postal contact in $file" >&2
        failed=1
    fi
    reject 'id="(jobsForm|volunteerForm|contactform)"|custom\.(jobs|volunteer|contact)\.validate\.js' "$file"
done
exit "$failed"

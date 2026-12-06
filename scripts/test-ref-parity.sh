#!/bin/sh
# Test for scripts/ref-parity.sh (Curiosity-Corp/curiosity-corp#1, default-branch detection #5). Builds throwaway source and
# destination repositories covering every state the check reports, then asserts on its table and
# exit code. POSIX sh plus git; runs in CI (job ref-parity:test), needs no network.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
check="$here/ref-parity.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM

export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.invalid
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.invalid

fail=0
assert_line() {
  # assert_line <file> <ref> <state>: the table row for <ref> has <state> in its last column.
  got=$(awk -v r="$2" '$1 == r { print $NF }' "$1")
  if [ "$got" != "$3" ]; then
    echo "FAIL: $2 expected $3, got '${got}'" >&2
    fail=1
  else
    echo "ok: $2 $3"
  fi
}

git init -q -b master "$work/src"
cd "$work/src"
git commit -q --allow-empty -m base
git tag v1
git tag -a v2 -m annotated
git branch same
git branch ahead
git branch diverged
git branch missing
cd "$work"

git clone -q --bare "$work/src" "$work/dst.git"
# Destination moves on: master and ahead advance, diverged gets its own history, missing and the
# tag v2 are absent, and a destination-only branch exists.
git clone -q "$work/dst.git" "$work/dstwork"
cd "$work/dstwork"
git commit -q --allow-empty -m "dest master ahead"
git push -q origin master
git switch -q ahead && git commit -q --allow-empty -m "dest ahead" && git push -q origin ahead
git switch -q -c dest-only && git push -q origin dest-only
cd "$work"
git -C "$work/dst.git" branch -D missing >/dev/null
git -C "$work/dst.git" tag -d v2 >/dev/null
# Source diverges on 'diverged' after the copy.
git -C "$work/src" switch -q diverged
git -C "$work/src" commit -q --allow-empty -m "source only"
# Back to master: a source's HEAD is its default branch, which ref-parity.sh now follows (#5).
git -C "$work/src" switch -q master
git -C "$work/dstwork" fetch -q origin
git -C "$work/dstwork" switch -q -c d2 origin/diverged
git -C "$work/dstwork" commit -q --allow-empty -m "dest only"
git -C "$work/dstwork" push -q origin d2:diverged

# 1. Mixed state: missing refs make the check fail (exit 1) and every row is reported.
set +e
sh "$check" "$work/src" "$work/dst.git" >"$work/out1" 2>"$work/err1"
rc=$?
set -e
cat "$work/out1"
[ "$rc" -eq 1 ] || { echo "FAIL: expected exit 1 with missing refs, got $rc" >&2; cat "$work/err1" >&2; fail=1; }
assert_line "$work/out1" master ok
assert_line "$work/out1" same ok
assert_line "$work/out1" ahead ok
assert_line "$work/out1" diverged diverged
assert_line "$work/out1" missing missing
assert_line "$work/out1" tag:v1 ok
assert_line "$work/out1" tag:v2 missing
assert_line "$work/out1" master-ancestor yes
if grep -q dest-only "$work/out1"; then echo "FAIL: destination-only branch listed" >&2; fail=1; fi

# 2. Additive repair: create the missing refs; diverged alone is reported, exit 0.
git -C "$work/dst.git" fetch -q "$work/src" refs/heads/missing:refs/heads/missing refs/tags/v2:refs/tags/v2
sh "$check" "$work/src" "$work/dst.git" >"$work/out2"
assert_line "$work/out2" missing ok
assert_line "$work/out2" tag:v2 ok
assert_line "$work/out2" diverged diverged

# 3. Source master not an ancestor of destination master: exit 1.
git -C "$work/src" switch -q master
git -C "$work/src" commit -q --allow-empty -m "source master moved on"
set +e
sh "$check" "$work/src" "$work/dst.git" >"$work/out3" 2>/dev/null
rc=$?
set -e
[ "$rc" -eq 1 ] || { echo "FAIL: expected exit 1 when master is not an ancestor, got $rc" >&2; fail=1; }
assert_line "$work/out3" master diverged
assert_line "$work/out3" master-ancestor no

# 5. Source whose default branch is main (curiosityhive, curiosity-guide and the other #2-#5 repos):
# with MASTER_BRANCH unset the ancestry check follows the source's default branch, not a missing master.
git init -q -b main "$work/srcmain"
git -C "$work/srcmain" commit -q --allow-empty -m base
git clone -q --bare "$work/srcmain" "$work/dstmain.git"
set +e
sh "$check" "$work/srcmain" "$work/dstmain.git" >"$work/out5" 2>"$work/err5"
rc=$?
set -e
cat "$work/out5"
[ "$rc" -eq 0 ] || { echo "FAIL: expected exit 0 for an identical main-based copy, got $rc" >&2; cat "$work/err5" >&2; fail=1; }
assert_line "$work/out5" main ok
assert_line "$work/out5" master-ancestor yes
if ! grep -q '^default-branch main$' "$work/out5"; then echo "FAIL: default branch main not reported" >&2; fail=1; fi

# 6. An explicit MASTER_BRANCH still wins over the detected default: no master here, so exit 1.
set +e
MASTER_BRANCH=master sh "$check" "$work/srcmain" "$work/dstmain.git" >"$work/out6" 2>/dev/null
rc=$?
set -e
[ "$rc" -eq 1 ] || { echo "FAIL: expected exit 1 with MASTER_BRANCH=master on a main-only repo, got $rc" >&2; fail=1; }
assert_line "$work/out6" master-ancestor no

# 4. Usage error: exit 2.
set +e
sh "$check" >/dev/null 2>&1
rc=$?
set -e
[ "$rc" -eq 2 ] || { echo "FAIL: expected exit 2 on usage error, got $rc" >&2; fail=1; }

[ "$fail" -eq 0 ] && echo "PASS: ref-parity" || { echo "ref-parity tests failed" >&2; exit 1; }

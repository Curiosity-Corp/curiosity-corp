#!/bin/sh
# ref-parity.sh: does DEST hold every branch and tag of SOURCE at or past its tip?
# Written for the "Centralize" items (Curiosity-Corp/curiosity-corp#1: TaoLearning/curiosity into
# Curiosity-Corp/ignite-curiosity) and reusable for any repository move. Read-only: it fetches both
# sides into a throwaway bare repository and never writes to SOURCE or DEST.
#
# Usage: scripts/ref-parity.sh SOURCE DEST      (git URLs or local paths; credentials are git's own)
#   MASTER_BRANCH  source branch to check for ancestry (default: the source's default branch, read from
#                  its HEAD; master when the source does not advertise one)
#
# Prints one row per source ref: "<ref> <source sha> <dest sha> <state>", tags as "tag:<name>".
#   ok        DEST has the ref and the source tip is it or an ancestor of it
#   diverged  DEST has the ref but not the source tip in its history (report it; never force-push)
#   missing   DEST lacks the ref (create it additively)
# Then "default-branch <name>" and "master-ancestor <source tip> <dest tip> yes|no" for that branch (the
# row keeps its name for existing readers; #5: curiosityhive and the other main-based repos). Destination-only
# refs are not listed.
# Exit: 0 when nothing is missing and source master is an ancestor of dest master, 1 otherwise,
# 2 on a usage or fetch error.
set -eu

if [ "$#" -ne 2 ]; then
  echo "usage: $0 SOURCE DEST" >&2
  exit 2
fi
source_repo=$1
dest_repo=$2

default_branch() {
  # The branch the source's HEAD points at ("ref: refs/heads/<name>\tHEAD" from ls-remote --symref).
  git ls-remote --symref "$1" HEAD 2>/dev/null |
    awk '$1 == "ref:" && $3 == "HEAD" { sub("^refs/heads/", "", $2); print $2; exit }' || true
}
if [ -n "${MASTER_BRANCH:-}" ]; then
  master=$MASTER_BRANCH
else
  master=$(default_branch "$source_repo")
  master=${master:-master}
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM
git init -q --bare "$work/r.git"
r() { git -C "$work/r.git" "$@"; }

fetch_side() {
  # fetch_side <repo> <namespace>: branches and tags of <repo> under refs/<namespace>/.
  # Commits only (blob:none): ancestry needs no file contents.
  # A named remote, because git allows --filter only on a remote it can record as a promisor.
  r remote add "$2" "$1"
  if ! r fetch -q --no-tags --filter=blob:none "$2" \
      "+refs/heads/*:refs/$2/heads/*" "+refs/tags/*:refs/$2/tags/*" 2>"$work/fetch.err"; then
    echo "error: cannot fetch $2 repository $1:" >&2
    cat "$work/fetch.err" >&2
    exit 2
  fi
}
fetch_side "$source_repo" src
fetch_side "$dest_repo" dst

short() { printf '%.8s' "$1"; }
commit_of() { r rev-parse -q --verify "$1^{commit}" 2>/dev/null || true; }

rc=0
echo "ref source dest state"
for ref in $(r for-each-ref --format='%(refname)' refs/src/heads refs/src/tags); do
  rest=${ref#refs/src/}
  case $rest in
    heads/*) name=${rest#heads/} ;;
    tags/*) name="tag:${rest#tags/}" ;;
  esac
  s=$(commit_of "$ref")
  d=$(commit_of "refs/dst/$rest")
  if [ -z "$d" ]; then
    state=missing
    rc=1
    d=-
  elif [ "$s" = "$d" ] || r merge-base --is-ancestor "$s" "$d"; then
    state=ok
  else
    state=diverged
  fi
  echo "$name $(short "$s") $(short "$d") $state"
done

echo "default-branch $master"
s=$(commit_of "refs/src/heads/$master")
d=$(commit_of "refs/dst/heads/$master")
if [ -n "$s" ] && [ -n "$d" ] && r merge-base --is-ancestor "$s" "$d"; then
  echo "master-ancestor $(short "$s") $(short "$d") yes"
else
  echo "master-ancestor $(short "${s:--}") $(short "${d:--}") no"
  rc=1
fi
exit "$rc"

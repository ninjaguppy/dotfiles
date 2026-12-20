#!/usr/bin/env bash
# Keep a repo in step with both its GitHub and Overleaf remotes.
# Used by the lazygit "X" menu (config.yml); also works on its own:
#   overleaf.sh status|pull|push|sync|push-both
# The Overleaf remote is whichever remote's URL contains overleaf.com, so its
# name doesn't matter. The GitHub remote is the current branch's upstream
# (falls back to "origin"). Merges, never rebases: Overleaf's own commits are
# shared history and must not be rewritten.
set -euo pipefail

die() { echo "overleaf.sh: $*" >&2; exit 1; }

branch=$(git symbolic-ref --short -q HEAD) || die "detached HEAD; check out a branch first"

ol=$(git remote -v | awk '$2 ~ /overleaf\.com/ {print $1; exit}')
[ -n "$ol" ] || die "no remote with an overleaf.com URL (add one: git remote add overleaf <url>)"

gh=$(git config "branch.$branch.remote" || true)
[ -n "$gh" ] && [ "$gh" != "$ol" ] || gh=origin
git remote get-url "$gh" >/dev/null 2>&1 || die "no GitHub remote ('$gh')"
gh_branch=$(git config "branch.$branch.merge" | sed 's#^refs/heads/##' || true)
[ -n "$gh_branch" ] || gh_branch=$branch

# Overleaf has a single branch (master on old projects, main on new ones).
ol_branch() {
  local b
  b=$(git symbolic-ref --short -q "refs/remotes/$ol/HEAD" 2>/dev/null | sed "s#^$ol/##") || true
  if [ -z "$b" ]; then
    b=$(git ls-remote --symref "$ol" HEAD 2>/dev/null | awk '/^ref:/ {sub("refs/heads/","",$2); print $2; exit}')
  fi
  echo "${b:-master}"
}

fetch() { echo "» fetch $1"; git fetch --quiet "$1"; }

merge_from() {  # merge_from <remote> <branch>
  local ref="$1/$2"
  if git merge-base --is-ancestor "$ref" HEAD; then
    echo "» $ref: nothing new"
  else
    echo "» merge $ref"
    git merge --no-edit --autostash "$ref"
  fi
}

push_to() {  # push_to <remote> <branch>
  echo "» push $1 ($branch → $2)"
  git push "$1" "HEAD:refs/heads/$2"
}

counts() {  # counts <remote> <branch>
  local ab
  ab=$(git rev-list --left-right --count "HEAD...$1/$2" 2>/dev/null) || { echo "$1/$2: not fetched"; return; }
  set -- "$1" "$2" $ab
  echo "$1/$2: $3 to push, $4 to pull"
}

cmd=${1:-sync}
case "$cmd" in
  status)
    fetch "$gh"; fetch "$ol"
    counts "$gh" "$gh_branch"; counts "$ol" "$(ol_branch)"
    ;;
  pull)
    fetch "$ol"; merge_from "$ol" "$(ol_branch)"
    ;;
  push)
    push_to "$ol" "$(ol_branch)"
    ;;
  push-both)
    push_to "$gh" "$gh_branch"; push_to "$ol" "$(ol_branch)"
    ;;
  sync)
    ob=$(ol_branch)
    fetch "$gh"; fetch "$ol"
    merge_from "$ol" "$ob"
    merge_from "$gh" "$gh_branch"
    push_to "$gh" "$gh_branch"
    push_to "$ol" "$ob"
    echo "» in sync with $gh and $ol"
    ;;
  *) die "unknown command '$cmd' (status|pull|push|sync|push-both)" ;;
esac

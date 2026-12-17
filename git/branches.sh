#!/usr/bin/env bash
# Git invokes shell aliases from the repository root.
set -euo pipefail
action=$1
shift
fail() {
  echo "$*" >&2; exit 2
}

default_branch() {
  local branch
  branch=$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD) || branch=
  if [[ -n "$branch" ]]; then
    printf '%s\n' "${branch#origin/}"
  elif git show-ref --verify --quiet refs/heads/main; then
    echo main
  elif git show-ref --verify --quiet refs/heads/master; then
    echo master
  else
    fail 'Could not find origin/HEAD, main or master'
  fi
}

case "$action" in
  retag)
    [[ $# == 1 || ($# == 2 && $2 == --apply) ]] || fail 'Usage: git retag TAG [--apply]'
    ref="refs/tags/$1"
    git check-ref-format "$ref" || fail 'Invalid tag name'
    old=$(git show-ref --verify --hash "$ref") || fail 'Local tag not found'
    [[ $(git cat-file -t "$old") == commit ]] || fail 'Only lightweight commit tags can be moved'
    target=$(git rev-parse --verify HEAD)
    [[ "$old" != "$target" ]] || fail 'Tag already points at HEAD'
    if [[ $# == 1 ]]; then
      printf 'Preview only. Add --apply to delete %s at %s on origin and move the local tag to %s.\n' "$ref" "$old" "$target"
      exit 0
    fi
    git push --no-follow-tags --force-with-lease="$ref:$old" origin ":$ref"
    git update-ref --no-deref "$ref" "$target" "$old"
    ;;
  switch) git switch "$(default_branch)" ;;
  rebase)
    base=${1:-$(default_branch)}
    point=$(git merge-base HEAD "$base")
    git rebase -i "$point"
    ;;
  merged | cleanup)
    [[ $# == 0 || ($# == 1 && $1 == --apply) ]] || fail 'Expected no arguments or --apply'
    primary=$(default_branch)
    base=HEAD
    if [[ "$action" == cleanup ]]; then base=$primary; fi
    branches=$(git for-each-ref --merged="$base" --format='%(refname:strip=2)%09%(worktreepath)' refs/heads/)
    while IFS=$'\t' read -r branch worktree; do
      case "$branch" in '' | main | master | "$primary") continue ;; esac
      [[ -z "$worktree" ]] || continue
      if [[ ${1:-} == --apply ]]; then
        git branch -d -- "$branch"
      else
        printf '%s\n' "$branch"
      fi
    done <<<"$branches"
    if [[ $# == 0 ]]; then echo 'Preview only. Add --apply to delete listed branches.' >&2; fi
    ;;
  merge-pr)
    [[ ${1:-} =~ ^[1-9][0-9]*$ && $# -le 2 ]] || fail 'Usage: git mpr NUMBER [branch]'
    branch=${2:-$(git symbolic-ref --short HEAD)}
    git show-ref --verify --quiet "refs/heads/$branch" || fail 'Specify an existing local branch'
    git fetch origin "refs/pull/$1/head"
    git switch -- "$branch"
    git merge --no-ff -m "Merge pull request #$1" -m "Closes #$1." FETCH_HEAD
    ;;
  *) fail 'Unknown branch action' ;;
esac

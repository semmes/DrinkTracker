#!/usr/bin/env bash
#
# Fast-forwards this clone to origin/main when it falls behind, and says so.
#
# Written to be safe to run unattended, which means it refuses more often than it
# acts. It will not touch anything if you have uncommitted work, if you are on a
# branch other than the one it watches, or if the update is not a clean
# fast-forward. In those cases it explains itself and exits 0 — a watcher that
# fails loudly every minute is a watcher you turn off.
#
#   ./scripts/sync-main.sh              # check once, pull if behind
#   ./scripts/sync-main.sh --watch      # keep checking every SYNC_INTERVAL seconds
#
# Environment:
#   SYNC_BRANCH    branch to track   (default: main)
#   SYNC_INTERVAL  seconds in --watch (default: 60)
#   SYNC_QUIET     set to 1 to suppress macOS notifications

set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BRANCH="${SYNC_BRANCH:-main}"
INTERVAL="${SYNC_INTERVAL:-60}"

cd "$REPO_ROOT" || exit 1

say() { printf '%s  %s\n' "$(date '+%H:%M:%S')" "$*"; }

notify() {
  [ "${SYNC_QUIET:-0}" = "1" ] && return 0
  command -v osascript >/dev/null 2>&1 || return 0
  # The words go in as arguments, never into the script: a commit's subject is
  # whatever its author typed, and written into the script it could run.
  osascript -e 'on run argv' \
    -e 'display notification (item 2 of argv) with title (item 1 of argv)' \
    -e 'end run' "$1" "$2" >/dev/null 2>&1 || true
}

# The submodules' folders, one to a line: contract/.
submodules() {
  git config --file .gitmodules --get-regexp '^submodule\..*\.path$' 2>/dev/null | cut -d' ' -f2-
}

# What is uncommitted here. " M contract" is left out: a submodule's checkout away
# from its pin, or holding changes of its own, which no merge here touches. It
# read as your change, and one that had not followed its pin stopped every run
# after. Anything else about a submodule counts: a new pin you staged, or its
# folder gone or replaced.
uncommitted() {
  local listed path
  listed="$(git status --porcelain)"
  while read -r path; do
    listed="$(printf '%s\n' "$listed" | grep -vxF " M $path")"
  done < <(submodules)
  printf '%s' "$listed"
}

# A merge moves a submodule's pin (contract/) and leaves its checkout where it
# was. This brings the checkout along by the clone's own rule: forward only, and
# never over work of yours there, which is a file changed or added, a branch
# checked out, a commit the pin does not hold, or files in a folder git no longer
# has checked out as a submodule.
#
# Every pass looks, so a pin that could not be fetched is tried again. Only the
# pass that merged ("merged") says what it leaves alone, or the log would repeat
# it every minute.
follow_pins() {
  local after="${1:-}" path pin said
  while read -r path; do
    pin="$(git rev-parse --quiet --verify ":$path")" || continue
    if [ -e "$path/.git" ]; then
      [ "$(git -C "$path" rev-parse HEAD 2>/dev/null)" = "$pin" ] && continue
      if ! git -C "$path" cat-file -e "$pin" 2>/dev/null; then
        said="$(git -C "$path" fetch --quiet origin </dev/null 2>&1)"
        if ! git -C "$path" cat-file -e "$pin" 2>/dev/null; then
          say "could not get the commit $path/ is pinned to — will try again${said:+: $said}"
          [ "$after" = merged ] && notify "Tallyist sync" "$path/ is behind: its new commit could not be fetched."
          continue
        fi
      fi
      if [ -n "$(git -C "$path" status --porcelain)" ] ||
         git -C "$path" symbolic-ref --quiet HEAD >/dev/null ||
         ! git -C "$path" merge-base --is-ancestor HEAD "$pin"; then
        [ "$after" = merged ] && say "$path/ has moved or holds work of yours — left as it is, not at the commit $BRANCH pins"
        continue
      fi
    elif [ "$after" != merged ]; then
      continue
    elif [ -n "$(ls -A "$path" 2>/dev/null)" ]; then
      say "$path/ holds files and is not checked out as a submodule — left as it is"
      continue
    fi
    if said="$(git submodule update --init --recursive -- "$path" </dev/null 2>&1)"; then
      say "$path/ moved to the commit $BRANCH pins"
    else
      say "$path/ did not follow to the commit $BRANCH pins: $said"
      [ "$after" = merged ] && notify "Tallyist sync" "$path/ did not follow. Run git submodule update --init --recursive."
    fi
  done < <(submodules)
}

sync_once() {
  # Without the submodules, which git fetches along by itself: a contract/ that
  # cannot be reached is not an origin that cannot. follow_pins fetches it.
  if ! git fetch --quiet --no-recurse-submodules origin "$BRANCH" 2>/dev/null; then
    say "could not reach origin — will try again"
    return 0
  fi

  local local_sha remote_sha current
  local_sha="$(git rev-parse HEAD)"
  remote_sha="$(git rev-parse "origin/$BRANCH")"
  current="$(git rev-parse --abbrev-ref HEAD)"

  # Nothing new. Commits of your own on top of origin's are not news either.
  if git merge-base --is-ancestor "$remote_sha" "$local_sha"; then
    [ "$current" = "$BRANCH" ] && follow_pins
    return 0
  fi

  # Behind, but only act if it is safe to.
  if [ "$current" != "$BRANCH" ]; then
    say "on '$current', watching '$BRANCH' — leaving it alone"
    return 0
  fi

  if [ -n "$(uncommitted)" ]; then
    say "uncommitted changes present — not pulling, nothing of yours will be touched"
    notify "Tallyist sync paused" "You have uncommitted changes. Commit or stash, then it resumes."
    return 0
  fi

  # --ff-only: if history diverged, stop rather than invent a merge commit.
  if ! git merge --ff-only "origin/$BRANCH" --quiet 2>/dev/null; then
    say "cannot fast-forward — your branch has diverged from origin/$BRANCH"
    notify "Tallyist sync stopped" "Local history diverged from $BRANCH. Needs a look."
    return 0
  fi

  local subject changed structural
  follow_pins merged
  subject="$(git log -1 --format='%s')"
  changed="$(git diff --name-only "$local_sha" "$remote_sha")"
  say "updated to $(git rev-parse --short HEAD) — $subject"

  # Xcode reads the project file once and caches it. When the pbxproj or the
  # package pins move underneath an open project, Xcode can keep showing the old
  # target list until it is reopened — so this is worth calling out rather than
  # letting it look like the build is wrong.
  structural=""
  echo "$changed" | grep -q 'project.pbxproj\|Package.resolved\|xcscheme' && structural=" · close and reopen the project in Xcode"

  notify "Tallyist updated" "$subject${structural}"
  [ -n "$structural" ] && say "project structure changed —${structural#* · }"
  return 0
}

if [ "${1:-}" = "--watch" ]; then
  say "watching origin/$BRANCH every ${INTERVAL}s — ctrl-C to stop"
  while true; do
    sync_once
    sleep "$INTERVAL"
  done
else
  sync_once
fi

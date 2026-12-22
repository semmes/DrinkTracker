#!/usr/bin/env bash
#
# Runs sync-main.sh in scratch repositories: what it pulls, what it leaves
# alone, and what it hands to osascript, for which a stand-in is on the path.
# Needs git and nothing else. CI runs it.

set -uo pipefail

SCRIPT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/${1:-sync-main.sh}"
# Named under TMPDIR, and nothing runs without it: every path below hangs off it.
T="$(mktemp -d "${TMPDIR:-/tmp}/sync-main.XXXXXX")" && [ -d "$T" ] || exit 1
trap 'rm -rf "${T:?}"' EXIT

# Not the repository of whoever runs this: from a git hook, GIT_DIR would send
# every commit below there, scratch folder or not.
unset $(git rev-parse --local-env-vars)
# Nobody's own git settings either, and submodules allowed over a file path.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com
export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=protocol.file.allow GIT_CONFIG_VALUE_0=always

mkdir "$T/bin"
printf '#!/bin/sh\nfor each in "$@"; do printf "%%s\\n" "$each"; done > "%s/said"\n' "$T" > "$T/bin/osascript"
chmod +x "$T/bin/osascript"
export PATH="$T/bin:$PATH"

failures=0
check() {
  if [ "$2" = "$3" ]; then echo "ok    $1"
  else echo "FAIL  $1 — wanted [$2], got [$3]"; failures=$((failures + 1)); fi
}

at() { git -C "$T/$1" rev-parse HEAD; }
rule() { echo "$1" >> "$T/rules/rules"; git -C "$T/rules" add rules; git -C "$T/rules" commit --quiet -m "$1"; }
land() { echo "$1" >> "$T/main/app"; git -C "$T/main" commit --quiet --all -m "$1"; }
pin() {
  rule "$1"
  git -C "$T/main/contract" fetch --quiet && git -C "$T/main/contract" checkout --quiet origin/main
  land "$1"
}
fresh() { rm -rf "${T:?}/clone"; git clone --quiet --recurse-submodules "$T/main" "$T/clone" 2>/dev/null; }
sync() { "$T/clone/scripts/sync-main.sh" > "$T/log" 2>&1; }

git init --quiet -b main "$T/rules"
echo one > "$T/rules/notes"; git -C "$T/rules" add notes
rule one
git init --quiet -b main "$T/main"
mkdir "$T/main/scripts" && cp "$SCRIPT" "$T/main/scripts/sync-main.sh" && echo one > "$T/main/app"
git -C "$T/main" submodule --quiet add "$T/rules" contract
git -C "$T/main" add . && git -C "$T/main" commit --quiet -m one

fresh; pin "a new pin"; sync
check "a new pin is pulled, and contract follows" "$(at main) $(at main/contract)" "$(at clone) $(at clone/contract)"
land "the next change"; sync
check "and the change after it is pulled" "$(at main)" "$(at clone)"

fresh; pin "a pin pulled by hand"; git -C "$T/clone" pull --quiet --ff-only; land "after it"; sync
check "a clone whose contract had stayed behind recovers" "$(at main) $(at main/contract)" "$(at clone) $(at clone/contract)"

fresh; before="$(at clone)"; echo mine >> "$T/clone/app"; land "over an edit"; sync
check "an edit of yours stops it" "$before mine" "$(at clone) $(tail -1 "$T/clone/app")"

# In a file the new pin does not touch, which git itself would check out over.
fresh; before="$(at clone/contract)"; echo mine >> "$T/clone/contract/notes"; pin "over an edit in contract"; sync
check "an edit in contract stays, and the clone moves on" "$(at main) $before mine" "$(at clone) $(at clone/contract) $(tail -1 "$T/clone/contract/notes")"

fresh; git -C "$T/clone/contract" checkout --quiet -b mine; pin "over a branch in contract"; sync
check "a branch checked out in contract stays" "$(at main) mine" "$(at clone) $(git -C "$T/clone/contract" symbolic-ref --short HEAD)"

fresh; rule "not pinned yet"; git -C "$T/clone/contract" fetch --quiet; git -C "$T/clone/contract" checkout --quiet origin/main
land "beside a contract you moved"; sync
check "a contract you moved ahead of its pin stays there" "$(at main) $(at rules)" "$(at clone) $(at clone/contract)"
before="$(at clone)"; git -C "$T/clone" add contract; land "over a staged pin"; sync
check "a pin you staged stops it" "$before M  contract" "$(at clone) $(git -C "$T/clone" status --porcelain)"

fresh; git -C "$T/clone" submodule --quiet deinit --force contract; echo mine > "$T/clone/contract/rules"; pin "over a contract git let go of"; sync
check "files in a contract that is no longer a submodule stay" "$(at main) mine" "$(at clone) $(cat "$T/clone/contract/rules")"

fresh; before="$(at clone)"; rm -rf "${T:?}/clone/contract"; echo mine > "$T/clone/contract"; pin "over a file named contract"; sync
check "a file of yours named contract stops it" "$before mine" "$(at clone) $(cat "$T/clone/contract")"

fresh; before="$(at clone/contract)"; pin "a pin that cannot be fetched"; mv "$T/rules" "$T/away"; sync
check "a pin that cannot be fetched leaves contract behind" "$(at main) $before" "$(at clone) $(at clone/contract)"
mv "$T/away" "$T/rules"; sync
check "and it follows once it can be, with nothing new to pull" "$(at main/contract)" "$(at clone/contract)"

fresh; echo mine > "$T/clone/mine"; git -C "$T/clone" add mine; git -C "$T/clone" commit --quiet -m mine; before="$(at clone)"; rm -f "$T/said"; sync
check "a commit of yours not pushed yet is not news" "$before nothing" "$(at clone) $(cat "$T/said" 2>/dev/null || echo nothing)"

subject='quoted" & (do shell script "touch ran") & "'
fresh; land "$subject"; sync
check "a commit's subject reaches osascript as an argument" "$subject" "$(tail -1 "$T/said")"
check "and never as part of the script" "0" "$(grep -c 'display notification.*do shell script' "$T/said")"

echo
if [ "$failures" -gt 0 ]; then echo "$failures failed"; exit 1; fi
echo "all passed"

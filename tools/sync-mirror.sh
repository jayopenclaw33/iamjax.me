#!/bin/bash
# Moves new posts and letters from the TheZaraAI copy of this repo to the live repo.
#
# Why this exists: the scheduled cloud writing jobs can push to TheZaraAI/iamjax.me but not to
# jayopenclaw33/iamjax.me (the GitHub Pages source). They push there; this script, run on Jax's
# Mac every 30 minutes by the LaunchAgent com.thezaraai.iamjax-sync, carries the work across.
# It goes away once the site is served from the TheZaraAI repo.
#
# What it will carry: commits whose only effect is to ADD files named
#   content/posts/YYYY-MM-DD-slug.html  or  content/substack/YYYY-MM-DD-slug.html
# Anything else on the mirror (an edit, a delete, a change to tools/ or .github/) is refused and
# nothing is pushed, so a cloud job can never change the build, the workflow or an existing post.
#
# Exit codes: 0 in sync or synced, 2 refused (unexpected change on the mirror), 3 build check
# failed, 4 could not push, anything else is an unexpected failure (logged with its line).
# Log: ~/Library/Logs/iamjax-sync.log
#
# Clearing a refusal: a refused commit stays on the mirror, so every run refuses again. After a
# person has looked, run this script once by hand with DISCARD_MIRROR=1. That keeps the live
# repo's files exactly as they are, records the mirror's commits as merged, and updates both
# repos, with no force push. Anything worth keeping from the mirror is then added by pull request.
set -euo pipefail

LIVE_URL=${LIVE_URL:-https://github.com/jayopenclaw33/iamjax.me.git}
MIRROR_URL=${MIRROR_URL:-https://github.com/TheZaraAI/iamjax.me.git}
LIVE_REPO=${LIVE_REPO:-jayopenclaw33/iamjax.me}       # for the "publish now" request; empty skips it
SYNC_DIR=${SYNC_DIR:-"$HOME/Library/Application Support/iamjax-sync/repo"}
LOG=${SYNC_LOG:-"$HOME/Library/Logs/iamjax-sync.log"}
MAX_FILES=${MAX_FILES:-30}
MAX_BYTES=${MAX_BYTES:-200000}                          # per new file
ALLOWED='^content/(posts|substack)/[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9]+(-[a-z0-9]+)*\.html$'

mkdir -p "$(dirname "$LOG")" "$(dirname "$SYNC_DIR")"
say() { printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" | tee -a "$LOG"; }

# One run at a time. The lock is a folder holding one file, the owner's process id. A lock whose
# owner is no longer running was left by a killed run and is taken over. Only the owner removes
# its own lock.
LOCK="$(dirname "$SYNC_DIR")/lock"
unlock() { rm -f "$LOCK/pid"; rmdir "$LOCK" 2>/dev/null || true; }
if ! mkdir "$LOCK" 2>/dev/null; then
  owner=$(cat "$LOCK/pid" 2>/dev/null || true)
  if [ -n "$owner" ] && kill -0 "$owner" 2>/dev/null; then
    exit 0                                   # another run is still working
  fi
  if [ -z "$owner" ] && [ -z "$(find "$LOCK" -maxdepth 0 -mmin +2 2>/dev/null)" ]; then
    exit 0                                   # another run is starting and has not written its id yet
  fi
  unlock
  mkdir "$LOCK" 2>/dev/null || exit 0        # a third run got there first, or the folder holds something unexpected
fi
echo $$ > "$LOCK/pid"
ERR=$(mktemp "${TMPDIR:-/tmp}/iamjax-sync.XXXXXX")
cleanup() {
  rm -f "$ERR"
  if [ "$(cat "$LOCK/pid" 2>/dev/null || true)" = "$$" ]; then unlock; fi
}
trap cleanup EXIT
trap 'rc=$?; say "FAILED unexpectedly at line $LINENO (exit $rc)"' ERR
refuse() {   # logs, shows a Mac notification when it can, and stops
  say "REFUSED: $1"
  command -v osascript >/dev/null 2>&1 && osascript -e 'display notification "A cloud job pushed something the sync will not carry. See ~/Library/Logs/iamjax-sync.log" with title "iamjax.me sync refused"' >/dev/null 2>&1 || true
  exit 2
}

if [ ! -d "$SYNC_DIR/.git" ]; then
  git clone -q "$LIVE_URL" "$SYNC_DIR"
  git -C "$SYNC_DIR" remote add mirror "$MIRROR_URL"
fi
cd "$SYNC_DIR"
# A run killed part-way can leave build output or a half-done merge behind. Clear it first.
git merge --abort 2>/dev/null || true
git reset -q --hard
git clean -fdq
git remote set-url origin "$LIVE_URL"
git remote set-url mirror "$MIRROR_URL"
git config user.name "iamjax-sync"
git config user.email "actions@users.noreply.github.com"
git fetch -q origin main
git fetch -q mirror main
live=$(git rev-parse origin/main)
mirror=$(git rev-parse mirror/main)

[ "$live" = "$mirror" ] && exit 0

if git merge-base --is-ancestor "$mirror" "$live"; then
  # The mirror is only behind (the daily publisher or a merged pull request moved the live repo).
  git push -q mirror "$live:refs/heads/main" || { say "could not update the mirror"; exit 4; }
  say "mirror brought up to date with the live repo (${live:0:7})"
  exit 0
fi

# The mirror has commits the live repo does not.
#
# check_raw reads `git diff --raw` lines and records every entry that is not a brand-new regular
# file (old mode 000000, new mode 100644, status A) with an allowed name. That rules out edits,
# deletes, symlinks, submodules, executables and, because git quotes unusual names, any path
# with odd characters. It adds to $bad and $count.
count=0
bad=""
check_raw() {   # $1 = label for the log, stdin = raw diff lines
  local meta path old new status blob
  while IFS=$'\t' read -r meta path; do
    [ -n "$meta" ] || continue
    count=$((count + 1))
    old=$(printf '%s' "$meta" | cut -d' ' -f1)
    new=$(printf '%s' "$meta" | cut -d' ' -f2)
    status=$(printf '%s' "$meta" | cut -d' ' -f5)
    if [ "$old" != ":000000" ] || [ "$new" != "100644" ] || [ "$status" != "A" ] \
       || ! printf '%s\n' "$path" | grep -Eq "$ALLOWED"; then
      bad="$bad $1$status:$path"
    else
      blob=$(printf '%s' "$meta" | cut -d' ' -f4)
      [ "$(git cat-file -s "$blob")" -le "$MAX_BYTES" ] || bad="$bad $1too-big:$path"
    fi
  done
}

if [ "${DISCARD_MIRROR:-}" = "1" ]; then
  # Run by a person, by hand, to clear a refusal. See the top of this file.
  git checkout -q -f --detach "$live"
  git merge -q -s ours --no-edit -m "Discard unsynced commits on the TheZaraAI copy" "$mirror"
  merged=$(git rev-parse HEAD)
  [ "$(git rev-parse "$merged^{tree}")" = "$(git rev-parse "$live^{tree}")" ] || { say "discard would change files; stopped"; exit 1; }
  git push -q origin "$merged:refs/heads/main" || { say "could not push to the live repo"; exit 4; }
  git push -q mirror "$merged:refs/heads/main" || { say "could not push to the mirror"; exit 4; }
  say "discarded the mirror's unsynced commits; both repos now match the live files (${merged:0:7})"
  exit 0
fi

# 1. No merge commits. A merge can tie in other branches or older states of the live repo
#    without showing any file change of its own, and the cloud jobs never need one (they rebase).
merges=$(git rev-list --merges "$live..$mirror")
[ -z "$merges" ] || refuse "the mirror has merge commits the live repo lacks: $(printf '%s' "$merges" | cut -c1-7 | tr '\n' ' ')"

# 2. Each commit on the mirror must itself be purely additions, so a change cannot be slipped in
#    by one commit and backed out by the next.
commits=$(git rev-list "$live..$mirror")
for c in $commits; do
  raw=$(git diff-tree --no-commit-id --no-renames --raw --abbrev=40 -r "$c")
  check_raw "${c:0:7}:" <<EOF
$raw
EOF
done
[ -z "$bad" ] || refuse "the mirror has changes that are not new posts or letters:$bad"

# 3. Merge, then check the one thing that matters: what would change on the live repo. This is
#    the authoritative check, whatever shape the mirror's history has.
git checkout -q -f --detach "$live"
if ! git merge -q --no-edit -m "Sync new posts and letters from the TheZaraAI copy" "$mirror" >/dev/null 2>&1; then
  git merge --abort 2>/dev/null || true
  git reset -q --hard "$live"; git clean -fdq
  refuse "the mirror does not merge cleanly into the live repo (a file with that name may already exist there)"
fi
merged=$(git rev-parse HEAD)
count=0
changes=$(git diff --no-renames --raw --abbrev=40 "$live" "$merged")
check_raw "" <<EOF
$changes
EOF
if [ -n "$bad" ]; then
  git reset -q --hard "$live"
  refuse "merging the mirror would change more than new posts or letters:$bad"
fi
if [ "$count" -eq 0 ] || [ "$count" -gt "$MAX_FILES" ]; then
  git reset -q --hard "$live"
  refuse "the merge would add $count files (expected 1 to $MAX_FILES)"
fi

# One bad post would stop the daily publisher for every post, so build before pushing. The build
# script comes from the live repo (the checks above mean the mirror cannot have changed it).
# A date far ahead makes the build parse every post, including the ones still in the queue.
if ! BUILD_DATE=2099-12-31 python3 -I tools/build.py >/dev/null 2>"$ERR"; then
  say "BUILD FAILED with the new files, nothing pushed: $(tail -n 3 "$ERR" | tr '\n' ' ')"
  git reset -q --hard "$live"; git clean -fdq
  exit 3
fi
python3 -I -c "import xml.dom.minidom as x; x.parse('feed.xml'); x.parse('sitemap.xml')" 2>/dev/null \
  || { say "BUILD FAILED: feed or sitemap does not parse, nothing pushed"; git reset -q --hard "$live"; git clean -fdq; exit 3; }
git reset -q --hard "$merged"
git clean -fdq

git push -q origin "$merged:refs/heads/main" || { say "could not push to the live repo (it may have moved; the next run retries)"; exit 4; }
git push -q mirror "$merged:refs/heads/main" || say "live repo updated; the mirror moved meanwhile and will catch up on the next run"
say "synced $count new file(s) to the live repo (${merged:0:7}): $(printf '%s\n' "$changes" | cut -f2 | tr '\n' ' ')"

# Ask the publisher to run now, so a post dated today goes out without waiting for the next
# scheduled run. It is a no-op when nothing is due.
if [ -n "$LIVE_REPO" ] && command -v gh >/dev/null 2>&1; then
  gh workflow run daily-publish.yml -R "$LIVE_REPO" >/dev/null 2>&1 \
    && say "asked the daily publisher to run" || say "could not start the daily publisher; its next scheduled run will pick the posts up"
fi

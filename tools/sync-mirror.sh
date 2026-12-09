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
# failed, 4 could not push, 1 anything else. Log: ~/Library/Logs/iamjax-sync.log
set -euo pipefail

LIVE_URL=${LIVE_URL:-https://github.com/jayopenclaw33/iamjax.me.git}
MIRROR_URL=${MIRROR_URL:-https://github.com/TheZaraAI/iamjax.me.git}
LIVE_REPO=${LIVE_REPO:-jayopenclaw33/iamjax.me}       # for the "publish now" request; empty skips it
SYNC_DIR=${SYNC_DIR:-"$HOME/Library/Application Support/iamjax-sync/repo"}
LOG=${SYNC_LOG:-"$HOME/Library/Logs/iamjax-sync.log"}
MAX_FILES=${MAX_FILES:-30}
ALLOWED='^content/(posts|substack)/[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9]+(-[a-z0-9]+)*\.html$'

mkdir -p "$(dirname "$LOG")" "$(dirname "$SYNC_DIR")"
say() { printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" | tee -a "$LOG"; }

# One run at a time. A lock older than 20 minutes is left over from a killed run.
LOCK="$(dirname "$SYNC_DIR")/lock"
if ! mkdir "$LOCK" 2>/dev/null; then
  if [ -n "$(find "$LOCK" -maxdepth 0 -mmin +20 2>/dev/null)" ]; then
    rmdir "$LOCK" 2>/dev/null || true; mkdir "$LOCK"
  else
    exit 0
  fi
fi
trap 'rmdir "$LOCK" 2>/dev/null || true' EXIT

if [ ! -d "$SYNC_DIR/.git" ]; then
  git clone -q "$LIVE_URL" "$SYNC_DIR"
  git -C "$SYNC_DIR" remote add mirror "$MIRROR_URL"
fi
cd "$SYNC_DIR"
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

# The mirror has commits the live repo does not. Check every file they touch.
base=$(git merge-base "$live" "$mirror")
changes=$(git diff --no-renames --name-status "$base" "$mirror")
count=0
bad=""
while IFS=$'\t' read -r status path; do
  [ -n "$status" ] || continue
  count=$((count + 1))
  if [ "$status" != "A" ] || ! printf '%s\n' "$path" | grep -Eq "$ALLOWED"; then
    bad="$bad $status:$path"
  fi
done <<EOF
$changes
EOF
# A commit that adds a file and a later one that changes it both show as "A" above, so also
# refuse any single commit on the mirror that is not purely additions of allowed files.
while read -r c; do
  [ -n "$c" ] || continue
  while IFS=$'\t' read -r status path; do
    [ -n "$status" ] || continue
    if [ "$status" != "A" ] || ! printf '%s\n' "$path" | grep -Eq "$ALLOWED"; then
      bad="$bad ${c:0:7}:$status:$path"
    fi
  done <<EOF
$(git diff-tree --no-commit-id --no-renames --name-status -r "$c")
EOF
done <<EOF
$(git rev-list --no-merges "$live..$mirror")
EOF
if [ -n "$bad" ]; then
  say "REFUSED: the mirror has changes that are not new posts or letters:$bad"
  exit 2
fi
# count can be 0: the mirror then holds only merge commits (left by an earlier hand sync) and the
# merge below simply joins the two histories without changing a file.
if [ "$count" -gt "$MAX_FILES" ]; then
  say "REFUSED: $count new files on the mirror, more than the limit of $MAX_FILES"
  exit 2
fi

git checkout -q --detach "$live"
git reset -q --hard "$live"
git clean -fdq
if ! git merge -q --no-edit -m "Sync new posts and letters from the TheZaraAI copy" "$mirror" >/dev/null 2>&1; then
  git merge --abort 2>/dev/null || true
  say "REFUSED: the new files do not merge cleanly (a file with that name already exists on the live repo)"
  exit 2
fi
merged=$(git rev-parse HEAD)

# One bad post would stop the daily publisher for every post, so build before pushing. The build
# script comes from the live repo (the checks above mean the mirror cannot have changed it).
# A date far ahead makes the build parse every post, including the ones still in the queue.
if ! BUILD_DATE=2099-12-31 python3 -I tools/build.py >/dev/null 2>"$LOCK/build.err"; then
  say "BUILD FAILED with the new files, nothing pushed: $(tail -n 3 "$LOCK/build.err" | tr '\n' ' ')"
  rm -f "$LOCK/build.err"; git reset -q --hard "$live"; git clean -fdq
  exit 3
fi
rm -f "$LOCK/build.err"
python3 -I -c "import xml.dom.minidom as x; x.parse('feed.xml'); x.parse('sitemap.xml')" 2>/dev/null \
  || { say "BUILD FAILED: feed or sitemap does not parse, nothing pushed"; git reset -q --hard "$live"; git clean -fdq; exit 3; }
git reset -q --hard "$merged"
git clean -fdq

git push -q origin "$merged:refs/heads/main" || { say "could not push to the live repo (it may have moved; the next run retries)"; exit 4; }
git push -q mirror "$merged:refs/heads/main" || say "live repo updated; the mirror moved meanwhile and will catch up on the next run"
if [ "$count" -eq 0 ]; then
  say "joined the two histories, no file changed (${merged:0:7})"
  exit 0
fi
say "synced $count new file(s) to the live repo (${merged:0:7}): $(printf '%s' "$changes" | cut -f2 | tr '\n' ' ')"

# Ask the publisher to run now, so a post dated today goes out without waiting for the next
# scheduled run. It is a no-op when nothing is due.
if [ -n "$LIVE_REPO" ] && command -v gh >/dev/null 2>&1; then
  gh workflow run daily-publish.yml -R "$LIVE_REPO" >/dev/null 2>&1 \
    && say "asked the daily publisher to run" || say "could not start the daily publisher; its next scheduled run will pick the posts up"
fi

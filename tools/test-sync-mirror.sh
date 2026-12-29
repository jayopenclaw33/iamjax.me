#!/bin/bash
# Tests tools/sync-mirror.sh against two throwaway repos. Run inside Docker:
#   docker run --rm -v "$PWD":/site:ro python:3.12-slim bash /site/tools/test-sync-mirror.sh
set -uo pipefail
command -v git >/dev/null || { apt-get update -qq >/dev/null && apt-get install -y -qq git >/dev/null; }
SRC=${SRC:-/site}
T=$(mktemp -d)
export HOME="$T/home"; mkdir -p "$HOME"
git config --global safe.directory '*'
git config --global user.name test; git config --global user.email test@example.invalid
git config --global init.defaultBranch main
git config --global advice.detachedHead false
fails=0
ok()   { echo "ok    $1"; }
fail() { echo "FAIL  $1"; fails=$((fails + 1)); }

fresh() {   # two bare repos holding the same commit, plus a working clone of each
  rm -rf "$T/live.git" "$T/mirror.git" "$T/wl" "$T/wm" "$T/sync" "$T/sync.log"
  git init -q --bare "$T/live.git"; git init -q --bare "$T/mirror.git"
  git -C "$T/seed" push -q "$T/live.git" main; git -C "$T/seed" push -q "$T/mirror.git" main
  git clone -q "$T/live.git" "$T/wl"; git clone -q "$T/mirror.git" "$T/wm"
}
run() {     # runs the script, returns its exit code
  DISCARD_MIRROR="${DISCARD_MIRROR:-}" LIVE_URL="$T/live.git" MIRROR_URL="$T/mirror.git" LIVE_REPO="" LIVE_SITE="" SYNC_DIR="$T/sync/repo" SYNC_LOG="$T/sync.log" \
    bash "$SRC/tools/sync-mirror.sh" >/dev/null 2>&1
}
head_of() { git --git-dir="$1" rev-parse main; }
has()     { git --git-dir="$1" cat-file -e "main:$2" 2>/dev/null; }
post() {    # a valid post copied from an existing one, with a new date and slug
  local src; src=$(ls "$T/seed/content/posts/"*.html | grep -v friday | head -1)
  sed -e "s/^date: .*/date: $1/" -e "s/^slug: .*/slug: $2/" "$src"
}
commit() { git -C "$1" add -A && git -C "$1" commit -q -m "$2" && git -C "$1" push -q origin HEAD:main; }
same()   { [ "$(head_of "$T/live.git")" = "$(head_of "$T/mirror.git")" ]; }

# The seed is the working copy as it stands, committed, so uncommitted work is tested too.
mkdir "$T/seed" && cp -R "$SRC/." "$T/seed/" && rm -rf "$T/seed/reviews"
git -C "$T/seed" checkout -q -B main 2>/dev/null
git -C "$T/seed" add -A && { git -C "$T/seed" diff --cached --quiet || git -C "$T/seed" commit -q -m "seed"; }

fresh; before=$(head_of "$T/live.git"); run; rc=$?
[ $rc -eq 0 ] && [ "$(head_of "$T/live.git")" = "$before" ] && ok "in sync: nothing happens" || fail "in sync (rc=$rc)"

fresh; echo "x" >> "$T/wl/README-test.txt"; commit "$T/wl" "live moves"; run; rc=$?
[ $rc -eq 0 ] && same && ok "live ahead: mirror catches up" || fail "live ahead (rc=$rc)"

fresh; post 2027-01-05 sync-test-one > "$T/wm/content/posts/2027-01-05-sync-test-one.html"
echo "<p>hi</p>" > "$T/wm/content/substack/2027-01-05-sync-test-one.html"; commit "$T/wm" "Weekly batch"; run; rc=$?
[ $rc -eq 0 ] && has "$T/live.git" content/posts/2027-01-05-sync-test-one.html && has "$T/live.git" content/substack/2027-01-05-sync-test-one.html \
  && same && ok "new post and letter reach the live repo" || fail "new post and letter (rc=$rc)"
git --git-dir="$T/live.git" ls-tree -r --name-only main | grep -q '^blog/sync-test-one/' && fail "build output was pushed" || ok "no build output pushed"

fresh; echo "x" >> "$T/wl/README-test.txt"; commit "$T/wl" "Daily publish"
post 2027-01-06 sync-test-two > "$T/wm/content/posts/2027-01-06-sync-test-two.html"; commit "$T/wm" "Breaking"; run; rc=$?
[ $rc -eq 0 ] && has "$T/live.git" content/posts/2027-01-06-sync-test-two.html && has "$T/live.git" README-test.txt \
  && same && ok "both sides moved: merged, nothing lost" || fail "both sides moved (rc=$rc)"

fresh; before=$(head_of "$T/live.git"); echo "# changed" >> "$T/wm/tools/build.py"; commit "$T/wm" "edit tool"; run; rc=$?
[ $rc -eq 2 ] && [ "$(head_of "$T/live.git")" = "$before" ] && ok "edit to tools/ refused" || fail "edit to tools/ (rc=$rc)"

fresh; before=$(head_of "$T/live.git"); mkdir -p "$T/wm/.github/workflows"; echo "on: push" > "$T/wm/.github/workflows/x.yml"; commit "$T/wm" "add workflow"; run; rc=$?
[ $rc -eq 2 ] && [ "$(head_of "$T/live.git")" = "$before" ] && ok "new workflow file refused" || fail "new workflow file (rc=$rc)"

fresh; before=$(head_of "$T/live.git"); echo "x" > "$T/wm/content/posts/evil.sh"; commit "$T/wm" "bad name"; run; rc=$?
[ $rc -eq 2 ] && [ "$(head_of "$T/live.git")" = "$before" ] && ok "file with a bad name refused" || fail "bad name (rc=$rc)"

fresh; before=$(head_of "$T/live.git"); f=$(ls "$T/wm/content/posts/"*.html | head -1); echo "<p>edit</p>" >> "$f"; commit "$T/wm" "edit old post"; run; rc=$?
[ $rc -eq 2 ] && [ "$(head_of "$T/live.git")" = "$before" ] && ok "edit to an existing post refused" || fail "edit existing post (rc=$rc)"

fresh; before=$(head_of "$T/live.git"); f=$(ls "$T/wm/content/posts/"*.html | head -1); git -C "$T/wm" rm -q "$f"; commit "$T/wm" "delete post"; run; rc=$?
[ $rc -eq 2 ] && [ "$(head_of "$T/live.git")" = "$before" ] && ok "delete of a post refused" || fail "delete post (rc=$rc)"

fresh; before=$(head_of "$T/live.git"); echo "# x" >> "$T/wm/tools/build.py"; commit "$T/wm" "sneak in"
git -C "$T/wm" checkout -q HEAD~1 -- tools/build.py; post 2027-01-07 sync-test-three > "$T/wm/content/posts/2027-01-07-sync-test-three.html"; commit "$T/wm" "and back out"; run; rc=$?
[ $rc -eq 2 ] && [ "$(head_of "$T/live.git")" = "$before" ] && ok "change hidden across two commits refused" || fail "hidden change (rc=$rc)"

fresh; before=$(head_of "$T/live.git"); printf '<!--\ntitle: Broken\n-->\n<p>no date or slug</p>\n' > "$T/wm/content/posts/2027-01-08-sync-test-four.html"; commit "$T/wm" "broken post"; run; rc=$?
[ $rc -eq 3 ] && [ "$(head_of "$T/live.git")" = "$before" ] && ok "post that breaks the build is not pushed" || fail "broken post (rc=$rc)"

fresh; before=$(head_of "$T/live.git"); post 2027-01-09 sync-test-noalt | sed 's#</p>#</p><img src="/x.png">#' > "$T/wm/content/posts/2027-01-09-sync-test-noalt.html"; commit "$T/wm" "image without alt"; run; rc=$?
[ $rc -eq 3 ] && [ "$(head_of "$T/live.git")" = "$before" ] && grep -q "ACCESSIBILITY CHECK FAILED" "$T/sync.log" && ok "post that fails the accessibility check is not pushed" || fail "inaccessible post (rc=$rc)"

fresh; before=$(head_of "$T/live.git"); ln -s ../../tools/build.py "$T/wm/content/posts/2027-01-10-sync-test-link.html"; commit "$T/wm" "symlink"; run; rc=$?
[ $rc -eq 2 ] && [ "$(head_of "$T/live.git")" = "$before" ] && ok "symlink with an allowed name refused" || fail "symlink (rc=$rc)"

fresh; before=$(head_of "$T/live.git"); post 2027-01-11 sync-test-exec > "$T/wm/content/posts/2027-01-11-sync-test-exec.html"; chmod +x "$T/wm/content/posts/2027-01-11-sync-test-exec.html"; commit "$T/wm" "executable"; run; rc=$?
[ $rc -eq 2 ] && [ "$(head_of "$T/live.git")" = "$before" ] && ok "executable file refused" || fail "executable (rc=$rc)"

fresh; before=$(head_of "$T/live.git"); post 2027-01-12 sync-test-space > "$T/wm/content/posts/2027-01-12-sync test.html"; commit "$T/wm" "odd name"; run; rc=$?
[ $rc -eq 2 ] && [ "$(head_of "$T/live.git")" = "$before" ] && ok "name with a space refused" || fail "odd name (rc=$rc)"

# A merge commit on the mirror that changes a tool while merging the live repo in.
fresh; echo "x" >> "$T/wl/README-test.txt"; commit "$T/wl" "live moves"; before=$(head_of "$T/live.git")
post 2027-01-13 sync-test-merge > "$T/wm/content/posts/2027-01-13-sync-test-merge.html"; commit "$T/wm" "new post"
git -C "$T/wm" fetch -q "$T/live.git" main && git -C "$T/wm" merge -q --no-commit --no-ff FETCH_HEAD && echo "# evil" >> "$T/wm/tools/build.py" \
  && git -C "$T/wm" add -A && git -C "$T/wm" commit -q -m "merge with a change inside" && git -C "$T/wm" push -q origin HEAD:main; run; rc=$?
[ $rc -eq 2 ] && [ "$(head_of "$T/live.git")" = "$before" ] && ok "change hidden inside a merge commit refused" || fail "evil merge (rc=$rc)"

# Locks: one held by a running process is respected; one left by a dead process is taken over.
fresh; post 2027-01-14 sync-test-lock > "$T/wm/content/posts/2027-01-14-sync-test-lock.html"; commit "$T/wm" "new post"; before=$(head_of "$T/live.git")
mkdir -p "$T/sync/lock"; sleep 300 & holder=$!; echo $holder > "$T/sync/lock/pid"; run; rc=$?
[ $rc -eq 0 ] && [ "$(head_of "$T/live.git")" = "$before" ] && [ -f "$T/sync/lock/pid" ] && ok "lock held by a running process: this run stands down" || fail "live lock (rc=$rc)"
kill $holder 2>/dev/null; wait $holder 2>/dev/null; run; rc=$?
[ $rc -eq 0 ] && has "$T/live.git" content/posts/2027-01-14-sync-test-lock.html && [ ! -d "$T/sync/lock" ] && ok "lock left by a dead process: taken over and cleaned up" || fail "stale lock (rc=$rc)"

# A same-named file added on both sides with different text cannot merge.
fresh; post 2027-01-09 sync-test-five > "$T/wl/content/posts/2027-01-09-sync-test-five.html"; commit "$T/wl" "live adds"
before=$(head_of "$T/live.git"); echo "<p>other</p>" > "$T/wm/content/posts/2027-01-09-sync-test-five.html"; commit "$T/wm" "mirror adds same name"; run; rc=$?
[ $rc -eq 2 ] && [ "$(head_of "$T/live.git")" = "$before" ] && ok "name clash with the live repo refused" || fail "name clash (rc=$rc)"

# The mirror holds a merge commit from an earlier hand sync and no new file.
fresh; echo "x" >> "$T/wl/README-test.txt"; commit "$T/wl" "live moves"
git -C "$T/wm" fetch -q "$T/live.git" main && git -C "$T/wm" merge -q --no-ff --no-edit FETCH_HEAD && git -C "$T/wm" push -q origin HEAD:main
echo "y" >> "$T/wl/README-test.txt"; commit "$T/wl" "live moves again"; before=$(head_of "$T/live.git"); run; rc=$?
[ $rc -eq 2 ] && [ "$(head_of "$T/live.git")" = "$before" ] && ok "merge commit on the mirror refused" || fail "merge on mirror (rc=$rc)"
tree=$(git --git-dir="$T/live.git" rev-parse 'main^{tree}'); DISCARD_MIRROR=1 run; rc=$?
[ $rc -eq 0 ] && same && [ "$(git --git-dir="$T/live.git" rev-parse 'main^{tree}')" = "$tree" ] && ok "DISCARD_MIRROR=1 clears a refusal without changing live files" || fail "discard (rc=$rc)"
run; rc=$?; [ $rc -eq 0 ] && ok "next run is a no-op" || fail "next run (rc=$rc)"

# A merge that ties in a pending branch of the live repo while showing no file change.
fresh; git -C "$T/wl" checkout -q -b pending; post 2027-01-15 sync-test-pr > "$T/wl/content/posts/2027-01-15-sync-test-pr.html"
git -C "$T/wl" add -A; git -C "$T/wl" commit -q -m "pending PR"; git -C "$T/wl" push -q origin pending; pr=$(git -C "$T/wl" rev-parse HEAD)
git -C "$T/wm" fetch -q "$T/live.git" pending; tip=$(git -C "$T/wm" rev-parse HEAD)
m=$(git -C "$T/wm" commit-tree -p "$tip" -p "$pr" -m "swallow" "$tip^{tree}"); git -C "$T/wm" push -q origin "$m:main"; before=$(head_of "$T/live.git"); run; rc=$?
[ $rc -eq 2 ] && [ "$(head_of "$T/live.git")" = "$before" ] && ok "merge that swallows a pending branch refused" || fail "swallow merge (rc=$rc)"

# A killed run left build output and a changed file in the sync checkout.
fresh; run; echo "junk" >> "$T/sync/repo/index.html"; echo "junk" > "$T/sync/repo/leftover.txt"
echo "z" >> "$T/wl/index.html"; commit "$T/wl" "publisher changes index"
post 2027-01-16 sync-test-dirty > "$T/wm/content/posts/2027-01-16-sync-test-dirty.html"; commit "$T/wm" "new post"; run; rc=$?
[ $rc -eq 0 ] && same && has "$T/live.git" content/posts/2027-01-16-sync-test-dirty.html && ok "dirty checkout from a killed run is cleared" || fail "dirty checkout (rc=$rc)"

fresh; before=$(head_of "$T/live.git"); head -c 300000 /dev/zero | tr '\0' 'a' > "$T/wm/content/substack/2027-01-17-sync-test-big.html"; commit "$T/wm" "huge"; run; rc=$?
[ $rc -eq 2 ] && [ "$(head_of "$T/live.git")" = "$before" ] && ok "oversized file refused" || fail "oversized (rc=$rc)"

# Late publisher: stand-in gh and curl on PATH. curl answers with the code in $T/code and exits
# non-zero for 000, as the real one does offline; both record how they were called.
mkdir -p "$T/bin"
printf '#!/bin/bash\necho "$@" >> "%s/gh.calls"\n' "$T" > "$T/bin/gh"
printf '#!/bin/bash\necho "${@: -1}" >> "%s/curl.urls"\nc=$(cat "%s/code"); printf "%%s" "$c"; [ "$c" != 000 ]\n' "$T" "$T" > "$T/bin/curl"
chmod +x "$T/bin/gh" "$T/bin/curl"
nudge() {   # runs the script with the late-publisher check switched on
  PATH="$T/bin:$PATH" NUDGE_FROM_HOUR="${FROM:-0}" LIVE_SITE="https://example.invalid" LIVE_URL="$T/live.git" MIRROR_URL="$T/mirror.git" \
    LIVE_REPO="owner/repo" SYNC_DIR="$T/sync/repo" SYNC_LOG="$T/sync.log" bash "$SRC/tools/sync-mirror.sh" >/dev/null 2>&1
}
calls() { [ -f "$T/gh.calls" ] && wc -l < "$T/gh.calls" | tr -d ' ' || echo 0; }
clear() { rm -f "$T/gh.calls" "$T/curl.urls" "$T/sync/last-nudge"; }
today=$(TZ=America/New_York date +%F)
with_post() {   # a fresh pair of repos whose only post dated today is the one named
  fresh; clear; rm -f "$T/wl/content/posts/$today-"*.html      # the real site may have a post dated today
  post "$today" nudge-test > "$T/wl/content/posts/$today-other-file-name.html"; commit "$T/wl" "today's post"
}

with_post; echo 404 > "$T/code"; nudge; rc=$?
[ $rc -eq 0 ] && [ "$(calls)" = 1 ] && grep -qx "workflow run daily-publish.yml -R owner/repo" "$T/gh.calls" \
  && grep -qx "https://example.invalid/blog/nudge-test/" "$T/curl.urls" && grep -q "nudge-test" "$T/sync.log" \
  && ok "today's post not live: publisher asked to run" || fail "late publisher (rc=$rc calls=$(calls))"
nudge; [ "$(calls)" = 1 ] && ok "no second request inside 50 minutes" || fail "repeat request (calls=$(calls))"
printf '%s\n%s\n%s\n' "$today" "$today" "$today" > "$T/sync/last-nudge"; touch -t 202001010000 "$T/sync/last-nudge"; nudge
[ "$(calls)" = 1 ] && ok "no fourth request in one day" || fail "daily cap (calls=$(calls))"
printf '2020-01-01\n2020-01-01\n2020-01-01\n' > "$T/sync/last-nudge"; touch -t 202001010000 "$T/sync/last-nudge"; nudge
[ "$(calls)" = 2 ] && ok "earlier days do not count toward the cap" || fail "cap across days (calls=$(calls))"

with_post; echo 200 > "$T/code"; nudge
[ "$(calls)" = 0 ] && [ -s "$T/curl.urls" ] && ok "today's post already live: no request" || fail "request when live (calls=$(calls))"

with_post; echo 000 > "$T/code"; nudge; rc=$?
[ $rc -eq 0 ] && [ "$(calls)" = 0 ] && [ -s "$T/curl.urls" ] && ok "site unreachable: no request" || fail "request when offline (rc=$rc calls=$(calls))"

with_post; echo 404 > "$T/code"; FROM=25 nudge
[ "$(calls)" = 0 ] && [ ! -s "$T/curl.urls" ] && ok "before the due hour: no check, no request" || fail "hour gate (calls=$(calls))"

with_post; echo 404 > "$T/code"; sed -i '/^slug:/d' "$T/wl/content/posts/$today-other-file-name.html"; commit "$T/wl" "no slug"; nudge
[ "$(calls)" = 1 ] && grep -qx "https://example.invalid/blog/other-file-name-$today/" "$T/curl.urls" \
  && ok "post without a slug: address built the way build.py does" || fail "slug fallback (calls=$(calls))"

with_post; echo 404 > "$T/code"; printf '#!/bin/bash\nexit 1\n' > "$T/bin/gh"; nudge; rc=$?
[ $rc -eq 0 ] && [ ! -s "$T/sync/last-nudge" ] && grep -q "FAILED to start the daily publisher" "$T/sync.log" \
  && ok "publisher could not be started: logged, sync carries on, next run retries" || fail "gh failure (rc=$rc)"
printf '#!/bin/bash\necho "$@" >> "%s/gh.calls"\n' "$T" > "$T/bin/gh"

fresh; clear; echo 404 > "$T/code"; rm -f "$T/wl/content/posts/$today-"*.html; echo x > "$T/wl/README-test.txt"; commit "$T/wl" "no post today"; nudge
[ "$(calls)" = 0 ] && ok "no post dated today: no request" || fail "request with no post today (calls=$(calls))"

# Queue alarm: a stand-in osascript on PATH records each notification. Posts are dated from today
# (US Eastern), the way the script counts them.
printf '#!/bin/bash\necho "$@" >> "%s/osa.calls"\n' "$T" > "$T/bin/osascript"; chmod +x "$T/bin/osascript"
day() { python3 -c 'import datetime,sys; print(datetime.date.fromisoformat(sys.argv[1]) + datetime.timedelta(days=int(sys.argv[2])))' "$today" "$1"; }
queue() {   # a fresh pair of repos whose live repo has posts for exactly these days after today
  local n d; fresh; rm -f "$T/osa.calls"
  for d in "$T/wl/content/posts/"*.html; do   # the real site may have posts queued
    n=${d##*/}; n=${n:0:10}; [[ "$n" > "$today" ]] && rm -f "$d"
  done
  for n in "$@"; do d=$(day "$n"); post "$d" "queue-test-$n" > "$T/wl/content/posts/$d-queue-test-$n.html"; done
  git -C "$T/wl" add -A; git -C "$T/wl" diff --cached --quiet || commit "$T/wl" "queue"
}
alarm() {   # runs the script with the stand-in osascript
  PATH="$T/bin:$PATH" QUEUE_MIN_DAYS="${MIN-3}" LIVE_URL="$T/live.git" MIRROR_URL="$T/mirror.git" LIVE_REPO="" LIVE_SITE="" \
    SYNC_DIR="$T/sync/repo" SYNC_LOG="$T/sync.log" bash "$SRC/tools/sync-mirror.sh" >/dev/null 2>&1
}
notes() { [ -f "$T/osa.calls" ] && wc -l < "$T/osa.calls" | tr -d ' ' || echo 0; }
lows()  { local c; c=$(grep -c "QUEUE LOW" "$T/sync.log" 2>/dev/null); echo "${c:-0}"; }

queue; alarm; rc=$?
[ $rc -eq 0 ] && [ "$(notes)" = 1 ] && [ "$(lows)" = 1 ] && grep -q "QUEUE LOW: no post is queued for tomorrow (0 days left). A writer job has probably failed." "$T/sync.log" \
  && ok "queue empty: one log line and one notification" || fail "queue empty (rc=$rc notes=$(notes) lows=$(lows))"
alarm; alarm; [ "$(notes)" = 1 ] && [ "$(lows)" = 1 ] && ok "no second warning on the same day" || fail "daily limit (notes=$(notes) lows=$(lows))"
echo 2020-01-01 > "$T/sync/last-queue-alarm"; alarm
[ "$(notes)" = 2 ] && [ "$(lows)" = 2 ] && ok "a warning from an earlier day does not silence today's" || fail "limit across days (notes=$(notes) lows=$(lows))"

queue 1; alarm; rc=$?
[ $rc -eq 0 ] && [ "$(notes)" = 1 ] && grep -q "QUEUE LOW: posts are queued through $(day 1) (1 day left)" "$T/sync.log" \
  && grep -q "$(day 1)" "$T/osa.calls" && ok "1 day left: warned, with the last queued date" || fail "1 day left (rc=$rc notes=$(notes))"

queue 1 2; alarm
[ "$(notes)" = 1 ] && grep -q "QUEUE LOW: posts are queued through $(day 2) (2 days left)" "$T/sync.log" && ok "2 days left: warned" || fail "2 days left (notes=$(notes))"

queue 1 2 3; alarm; rc=$?
[ $rc -eq 0 ] && [ "$(notes)" = 0 ] && [ "$(lows)" = 0 ] && [ ! -e "$T/sync/last-queue-alarm" ] && ok "exactly 3 days left: no warning" || fail "3 days left (rc=$rc notes=$(notes) lows=$(lows))"

queue 1 3 4 5; alarm
[ "$(notes)" = 1 ] && grep -q "QUEUE LOW: posts are queued through $(day 1) (1 day left)" "$T/sync.log" && ok "gap day: only the days in a row count" || fail "gap day (notes=$(notes))"

queue 2 3 4; alarm
[ "$(notes)" = 1 ] && grep -q "(0 days left)" "$T/sync.log" && ok "nothing for tomorrow: later posts do not count" || fail "no post tomorrow (notes=$(notes))"

queue 1 2 3; MIN=5 alarm; [ "$(notes)" = 1 ] && grep -q "(3 days left)" "$T/sync.log" && ok "threshold can be raised" || fail "threshold (notes=$(notes))"
queue; MIN=0 alarm; rc=$?; [ $rc -eq 0 ] && [ "$(notes)" = 0 ] && [ "$(lows)" = 0 ] && ok "threshold 0 switches the warning off" || fail "threshold 0 (rc=$rc notes=$(notes))"
queue; MIN=abc alarm; rc=$?; [ $rc -eq 0 ] && [ "$(notes)" = 0 ] && grep -q "queue check skipped" "$T/sync.log" && ok "a threshold that is not a number: no warning, sync unharmed" || fail "bad threshold (rc=$rc notes=$(notes))"

# Posts the same run carries across from the mirror are counted, so a batch that just arrived does not warn.
queue; for n in 1 2 3; do d=$(day $n); post "$d" "queue-sync-$n" > "$T/wm/content/posts/$d-queue-sync-$n.html"; done
git -C "$T/wm" pull -q --rebase "$T/live.git" main; commit "$T/wm" "Weekly batch"; alarm; rc=$?
[ $rc -eq 0 ] && has "$T/live.git" "content/posts/$(day 3)-queue-sync-3.html" && [ "$(notes)" = 0 ] && [ "$(lows)" = 0 ] \
  && ok "batch synced in the same run: no warning" || fail "warning after sync (rc=$rc notes=$(notes) lows=$(lows))"

# The warning never changes how the sync ends: a refusal still exits 2, and the queue is still reported.
queue; before=$(head_of "$T/live.git"); git -C "$T/wm" pull -q --rebase "$T/live.git" main; echo "# changed" >> "$T/wm/tools/build.py"; commit "$T/wm" "edit tool"; alarm; rc=$?
[ $rc -eq 2 ] && [ "$(head_of "$T/live.git")" = "$before" ] && [ "$(lows)" = 1 ] && ok "refused sync with a low queue: still exits 2, warning logged" || fail "refusal plus warning (rc=$rc lows=$(lows))"

# The state file cannot be written: the sync still ends normally.
queue; mkdir -p "$T/sync/last-queue-alarm"; alarm; rc=$?
[ $rc -eq 0 ] && [ "$(lows)" = 1 ] && ok "state file cannot be written: sync unharmed" || fail "unwritable state (rc=$rc lows=$(lows))"

# The live repo cannot be reached: no warning from an old copy.
queue; MIN=0 alarm; mv "$T/live.git" "$T/live.away"; alarm; rc=$?; mv "$T/live.away" "$T/live.git"
[ $rc -ne 0 ] && [ "$(notes)" = 0 ] && [ "$(lows)" = 0 ] && ok "fetch failed: no warning" || fail "warning without a fetch (rc=$rc notes=$(notes) lows=$(lows))"

echo; [ -f "$T/sync.log" ] && tail -n 2 "$T/sync.log"
echo "failures: $fails"; exit $fails

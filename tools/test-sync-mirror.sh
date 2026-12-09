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
  LIVE_URL="$T/live.git" MIRROR_URL="$T/mirror.git" LIVE_REPO="" SYNC_DIR="$T/sync/repo" SYNC_LOG="$T/sync.log" \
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

# A same-named file added on both sides with different text cannot merge.
fresh; post 2027-01-09 sync-test-five > "$T/wl/content/posts/2027-01-09-sync-test-five.html"; commit "$T/wl" "live adds"
before=$(head_of "$T/live.git"); echo "<p>other</p>" > "$T/wm/content/posts/2027-01-09-sync-test-five.html"; commit "$T/wm" "mirror adds same name"; run; rc=$?
[ $rc -eq 2 ] && [ "$(head_of "$T/live.git")" = "$before" ] && ok "name clash with the live repo refused" || fail "name clash (rc=$rc)"

# The mirror holds a merge commit from an earlier hand sync and no new file.
fresh; echo "x" >> "$T/wl/README-test.txt"; commit "$T/wl" "live moves"
git -C "$T/wm" fetch -q "$T/live.git" main && git -C "$T/wm" merge -q --no-ff --no-edit FETCH_HEAD && git -C "$T/wm" push -q origin HEAD:main
echo "y" >> "$T/wl/README-test.txt"; commit "$T/wl" "live moves again"; run; rc=$?
[ $rc -eq 0 ] && same && ok "mirror with only a merge commit: histories joined" || fail "merge-only mirror (rc=$rc)"
run; rc=$?; [ $rc -eq 0 ] && ok "second run is a no-op" || fail "second run (rc=$rc)"

echo; [ -f "$T/sync.log" ] && tail -n 2 "$T/sync.log"
echo "failures: $fails"; exit $fails

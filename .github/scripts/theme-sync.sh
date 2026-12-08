#!/usr/bin/env bash
# Keep main's theme/ folder and the shopify-live branch in step.
#   shopify-live = theme/ at the branch root; Shopify's GitHub sync follows it, and the
#   theme editor commits the ladies' changes (text, photos, section order) back to it.
# Order matters: bring editor changes into main first, then update shopify-live from main,
# so neither side overwrites the other. Pushes are fast-forward only; a merge conflict
# stops the run for a person to resolve.
#
# shopify-live is updated by committing main's theme/ tree directly on top of the current
# shopify-live tip (not with `git subtree split`, which drops the editor's commits from the
# rebuilt history and makes the push non-fast-forward). Those sync commits carry a
# "Theme-Sync:" trailer so they aren't mistaken for editor changes on the next run.
set -euo pipefail

PREFIX=theme
MAIN=main
LIVE=shopify-live
TRAILER=Theme-Sync

git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"

git fetch origin "$MAIN" "$LIVE"
git checkout -q -B "$MAIN" "origin/$MAIN"

# 1. Editor changes: commits on shopify-live that main hasn't merged, other than our own sync commits.
editor=$(git rev-list "origin/$LIVE" --not HEAD --grep "^$TRAILER:" --invert-grep)
if [ -n "$editor" ]; then
  echo "$LIVE has changes main doesn't (theme editor); merging them into $MAIN/$PREFIX"
  git log --oneline "origin/$LIVE" --not HEAD --grep "^$TRAILER:" --invert-grep
  git subtree merge --prefix "$PREFIX" "origin/$LIVE" -m "Merge Shopify theme editor changes from $LIVE"
  git push origin "$MAIN"
fi

# 2. Update shopify-live so its files match main's theme/.
tree=$(git rev-parse "HEAD:$PREFIX")
if [ "$tree" = "$(git rev-parse "origin/$LIVE^{tree}")" ]; then
  echo "$LIVE is already up to date"
else
  head=$(git rev-parse HEAD)
  commit=$(git commit-tree "$tree" -p "origin/$LIVE" \
    -m "Sync theme from main ($(git rev-parse --short HEAD)): $(git log -1 --format=%s HEAD)" \
    -m "$TRAILER: $head")
  echo "Updating $LIVE to $commit"
  git push origin "$commit:refs/heads/$LIVE"
fi

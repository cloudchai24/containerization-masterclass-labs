#!/bin/sh
# Make a Git repository of Chai Counter, with one commit and one tag for each version (m01, m08 ...).
# Usage:  sh make.sh [NEW-FOLDER]      Without a name it makes "chai-counter" beside the labs folder.
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
NEW=${1:-"$HERE/../../chai-counter"}
[ ! -e "$NEW" ] || { echo "There is already something at $NEW. Nothing was changed."; exit 1; }
mkdir -p "$NEW"; cd "$NEW"
git init -q .; git symbolic-ref HEAD refs/heads/main
for version in "$HERE"/m[0-9][0-9]; do
  git rm -rqf --ignore-unmatch . >/dev/null
  cp -R "$version/." .
  message=$(cat .message); rm .message
  git add -A
  git diff --cached --quiet HEAD 2>/dev/null ||   # the same app as before? Then only a new tag
    git -c user.name="Chai Counter" -c user.email=chai@example.com -c commit.gpgsign=false commit -q -m "$message"
  git -c tag.gpgsign=false tag "$(basename "$version")"
done
echo "Chai Counter is ready in $(pwd)"
echo "Versions: $(git tag | tr '\n' ' ')"

#!/bin/zsh
# Met le cask Homebrew (dalex160/homebrew-budget-guard) à la version publiée : version + sha256 du DMG.
# Usage : scripts/bump-cask.sh VERSION DMG   (DRY_RUN=1 : affiche la différence sans rien publier)
set -euo pipefail

TAP="dalex160/homebrew-budget-guard"
CASK="Casks/budget-guard.rb"
VERSION="$1"
DMG="$2"
[[ -f "$DMG" ]] || { echo "DMG introuvable : $DMG" >&2; exit 1; }
SHA=$(shasum -a 256 "$DMG" | cut -d' ' -f1)

FILE_SHA=$(gh api "repos/$TAP/contents/$CASK" -q .sha)
OLD=$(gh api "repos/$TAP/contents/$CASK" -q .content | base64 -d)
NEW=$(print -r -- "$OLD" | sed -E -e "s/^(  version )\"[^\"]*\"/\1\"$VERSION\"/" -e "s/^(  sha256 )\"[^\"]*\"/\1\"$SHA\"/")
grep -q "version \"$VERSION\"" <<< "$NEW" && grep -q "sha256 \"$SHA\"" <<< "$NEW" \
    || { echo "le cask n'a pas la forme attendue (lignes version/sha256)." >&2; exit 1; }

if [[ "$NEW" == "$OLD" ]]; then
    echo "Cask Homebrew déjà à $VERSION."
    exit 0
fi
if [[ -n "${DRY_RUN:-}" ]]; then
    diff <(print -r -- "$OLD") <(print -r -- "$NEW") || true
    exit 0
fi
gh api -X PUT "repos/$TAP/contents/$CASK" \
    -f message="budget-guard $VERSION" \
    -f content="$(print -r -- "$NEW" | base64)" \
    -f sha="$FILE_SHA" >/dev/null
echo "OK : cask Homebrew passé à $VERSION."

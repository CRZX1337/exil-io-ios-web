#!/usr/bin/env bash
# Copy the built offline game from an exil-io-web checkout into the iOS app.
# Fails before copying if the source is the old page, so a stale web main cannot
# silently ship an IPA without the current UI.
set -euo pipefail

SRC="${1:-web/offline.html}"
DST="${2:-exil-io-ios-web/offline.html}"

test -s "$SRC" || { echo "missing $SRC: check out CRZX1337/exil-io-web first" >&2; exit 1; }

bytes=$(wc -c < "$SRC" | tr -d ' ')
test "$bytes" -ge 195000 || {
  echo "offline.html is stale: $bytes bytes, expected at least 195000" >&2
  exit 1
}
for marker in 'id="careerHud"' 'id="tut"' 'id="snd"' 'id="daily"' 'id="overTitle"' 'id="share"' 'window.CAREER_CONFIG'; do
  grep -q "$marker" "$SRC" || {
    echo "offline.html is stale: missing $marker" >&2
    exit 1
  }
done

cp "$SRC" "$DST"
echo "offline game synced: $bytes bytes -> $DST"

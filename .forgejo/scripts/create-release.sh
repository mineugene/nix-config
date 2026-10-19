#!/bin/sh
set -eu

: "${FORGEJO_URL:?}" "${FORGEJO_REPOSITORY:?}" "${TAG:?}" "${TARGET:?}" "${RELEASE_TOKEN:?}"

payload=$(mktemp)
trap 'rm -f "$payload"' 0
trap 'exit 1' HUP INT TERM
jq -n \
    --arg tag "$TAG" \
    --arg target "$TARGET" \
    --arg name "$TAG" \
    --arg body "Release $TAG" \
    '{tag_name: $tag, target_commitish: $target, name: $name, body: $body, draft: false, prerelease: false}' \
    > "$payload"
curl -fsS \
    -X POST \
    -H "Authorization: token $RELEASE_TOKEN" \
    -H "Content-Type: application/json" \
    --data "@$payload" \
    "$FORGEJO_URL/api/v1/repos/$FORGEJO_REPOSITORY/releases" >/dev/null

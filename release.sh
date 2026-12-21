#!/usr/bin/env bash
set -euo pipefail

usage() {
  echo "Usage: ./release.sh <version> \"notes with \\n for new lines\" [force]" >&2
  echo "       ./release.sh test" >&2
  echo "Example: ./release.sh 1.2.1 \"Bug fixes\\nFaster app\" [force]" >&2
}

if [ "${1:-}" = "" ]; then
  usage
  echo "Error: argument required." >&2
  exit 1
fi

# Test mode: trigger the self-cleaning publish pipeline test.
if [ "${1:-}" = "test" ]; then
  echo "Triggering publish pipeline test..."
  gh workflow run test-publish.yml
  echo "Waiting 10 seconds for the run to start..."
  sleep 10
  RUN_ID="$(gh run list --workflow=test-publish.yml --limit 1 --json databaseId -q '.[0].databaseId' 2>/dev/null || true)"
  if [ -z "$RUN_ID" ] || [ "$RUN_ID" = "null" ]; then
    echo "Pipeline test FAILED - could not find the workflow run." >&2
    exit 1
  fi
  echo "Watching run $RUN_ID..."
  if gh run watch "$RUN_ID" --exit-status; then
    echo "Pipeline test passed"
    exit 0
  else
    echo "Pipeline test FAILED - see the log above" >&2
    exit 1
  fi
fi

if [ "${2:-}" = "" ]; then
  usage
  echo "Error: version and notes are required." >&2
  exit 1
fi

VERSION="$1"
NOTES="$2"
FORCE_ARG="${3:-}"

if ! [[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Error: version must look like 1.2.3 (got '$VERSION')." >&2
  exit 1
fi

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT_DIR"

PROJECT_YML="project.yml"
if [ ! -f "$PROJECT_YML" ]; then
  echo "Error: $PROJECT_YML not found." >&2
  exit 1
fi

CURRENT_CODE="$(grep -E 'CURRENT_PROJECT_VERSION:' "$PROJECT_YML" | head -1 | sed -E 's/.*CURRENT_PROJECT_VERSION:[[:space:]]*"?([0-9]+)"?.*/\1/')"
if ! [[ "$CURRENT_CODE" =~ ^[0-9]+$ ]]; then
  echo "Error: could not read CURRENT_PROJECT_VERSION from $PROJECT_YML." >&2
  exit 1
fi

NEW_CODE=$((CURRENT_CODE + 1))

echo "Current build number: $CURRENT_CODE -> $NEW_CODE"
echo "New version: $VERSION"

# Update version name and code in project.yml (macOS sed)
sed -i '' -E "s/(MARKETING_VERSION:[[:space:]]*\")([^\"]+)(\")/\\1${VERSION}\\3/" "$PROJECT_YML"
sed -i '' -E "s/(CURRENT_PROJECT_VERSION:[[:space:]]*\")([0-9]+)(\")/\\1${NEW_CODE}\\3/" "$PROJECT_YML"

# Verify the update took effect
if ! grep -q "MARKETING_VERSION: \"${VERSION}\"" "$PROJECT_YML"; then
  echo "Error: failed to update MARKETING_VERSION in $PROJECT_YML." >&2
  exit 1
fi
if ! grep -q "CURRENT_PROJECT_VERSION: \"${NEW_CODE}\"" "$PROJECT_YML"; then
  echo "Error: failed to update CURRENT_PROJECT_VERSION in $PROJECT_YML." >&2
  exit 1
fi

# Write release notes
printf '%b\n' "$NOTES" > RELEASE_NOTES.md
echo "Wrote RELEASE_NOTES.md"

# Force update flag
if [ "$FORCE_ARG" = "force" ]; then
  : > FORCE_UPDATE
  echo "FORCE_UPDATE enabled (min_version will be set to $VERSION)."
else
  rm -f FORCE_UPDATE
  echo "FORCE_UPDATE not set."
fi

echo "Committing and pushing..."
git add -A
git commit -m "Release $VERSION"
git push

echo "Tagging v$VERSION..."
git tag "v$VERSION"
git push origin "v$VERSION"

echo "Waiting for GitHub Actions run for tag v$VERSION..."
RUN_ID=""
for i in $(seq 1 30); do
  RUN_ID="$(gh run list --branch "v$VERSION" --limit 1 --json databaseId -q '.[0].databaseId' 2>/dev/null || true)"
  if [ -n "$RUN_ID" ] && [ "$RUN_ID" != "null" ]; then
    echo "Found run: $RUN_ID"
    break
  fi
  echo "  waiting... ($i/30)"
  sleep 2
done

if [ -z "$RUN_ID" ] || [ "$RUN_ID" = "null" ]; then
  echo "Error: could not find a GitHub Actions run for tag v$VERSION within 60 seconds." >&2
  echo "Check manually: gh run list --branch v$VERSION" >&2
  exit 1
fi

gh run watch "$RUN_ID" --exit-status

echo "Done! Version $VERSION is published and users will see the update popup."

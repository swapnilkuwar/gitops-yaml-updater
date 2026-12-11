#!/bin/bash
set -e

REPO="$1"
BRANCH="$2"
FILE="$3"
KEY="$4"
VALUE="$5"
TOKEN="$6"

echo "📦 GitOps Repo: $REPO"
echo "📄 File: $FILE"
echo "🔑 Key: $KEY"
echo "🆕 Value: $VALUE"

OWNER=$(echo "$REPO" | cut -d'/' -f1)
REPO_NAME=$(echo "$REPO" | cut -d'/' -f2)

echo "🔍 Validating write permissions..."

PERM_JSON=$(curl -s -H "Authorization: token ${TOKEN}" \
  "https://api.github.com/repos/${OWNER}/${REPO_NAME}")

HAS_PUSH=$(echo "$PERM_JSON" | grep -o '"push": true' || true)

if [[ -z "$HAS_PUSH" ]]; then
  echo "❌ ERROR: Token does NOT have write permission to ${OWNER}/${REPO_NAME}."
  echo "🔐 Provide a PAT with repo write access."
  exit 1
fi

echo "✅ Write permission OK"

# Use a unique temporary directory so repeated invocations in the same
# GitHub Actions workspace do not collide with an existing clone.
WORK_DIR="$(mktemp -d "${RUNNER_TEMP:-/tmp}/gitops-yml-updater.XXXXXX")"
trap 'rm -rf "$WORK_DIR"' EXIT

echo "🔄 Cloning repository into temporary workspace..."
git clone "https://x-access-token:${TOKEN}@github.com/${REPO}.git" "$WORK_DIR"
cd "$WORK_DIR"

# Ensure file exists
if [[ ! -f "$FILE" ]]; then
  echo "❌ ERROR: File '$FILE' not found"
  exit 1
fi

echo "📝 Updating YAML key..."

# Extract final key if nested
KEY_LEAF=$(echo "$KEY" | awk -F'.' '{print $NF}')

echo "Updating key: $KEY_LEAF"

# For nested key inside a block (like image.tag)
if [[ "$KEY" == *"."* ]]; then
  TOP_KEY=$(echo "$KEY" | cut -d'.' -f1)
  sed -i "/${TOP_KEY}:/,/^[^ ]/ s/${KEY_LEAF}:.*/${KEY_LEAF}: ${VALUE}/" "$FILE"
else
  sed -i "s/${KEY_LEAF}:.*/${KEY_LEAF}: ${VALUE}/" "$FILE"
fi

echo "📌 Updated $KEY → $VALUE"

echo "📦 Committing changes..."
git config user.email "github-actions@github.com"
git config user.name "GitHub Actions"

git add "$FILE"
git commit -m "Update $KEY to $VALUE"

echo "🚀 Pushing to $BRANCH"
git push origin "$BRANCH"

echo "✅ GitOps update complete!"

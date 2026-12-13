#!/usr/bin/env bash
set -euo pipefail

REPO="${1:?Missing repository}"
BRANCH="${2:-main}"
FILE="${3:?Missing YAML file}"
KEY="${4:?Missing YAML key}"
VALUE="${5:?Missing YAML value}"
TOKEN="${6:?Missing GitHub token}"

if ! [[ "$REPO" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]]; then
  echo "::error::Invalid owner/repo"
  exit 1
fi
if ! [[ "$KEY" =~ ^[A-Za-z_][A-Za-z0-9_-]*(\.[A-Za-z_][A-Za-z0-9_-]*)*$ ]]; then
  echo "::error::Expected dot-separated YAML property key"
  exit 1
fi
echo "::add-mask::$TOKEN"
if ! command -v yq >/dev/null; then
  echo "::error::yq v4 is required"
  exit 1
fi

OWNER="${REPO%%/*}"
NAME="${REPO#*/}"
PERM="$(curl -fsSL -H "Authorization: Bearer $TOKEN" \
  -H "Accept: application/vnd.github+json" \
  "https://api.github.com/repos/$OWNER/$NAME" | yq -r '.permissions.push // false')"
if [[ "$PERM" != true ]]; then
  echo "::error::Token cannot push to $REPO"
  exit 1
fi

WORK_DIR="$(mktemp -d "${RUNNER_TEMP:-/tmp}/gitops-yaml-updater.XXXXXX")"
trap 'rm -rf "$WORK_DIR"' EXIT
AUTH_HEADER="AUTHORIZATION: basic $(printf 'x-access-token:%s' "$TOKEN" | base64 | tr -d '\n')"
export GIT_CONFIG_COUNT=1
export GIT_CONFIG_KEY_0="http.https://github.com/.extraheader"
export GIT_CONFIG_VALUE_0="$AUTH_HEADER"

git clone --quiet --branch "$BRANCH" "https://github.com/$REPO.git" "$WORK_DIR"
cd "$WORK_DIR"
if [[ ! -f "$FILE" ]]; then
  echo "::error::YAML file $FILE not found"
  exit 1
fi

export GITOPS_KEY="$KEY" GITOPS_VALUE="$VALUE"
# Resolve each property segment exactly. No sed escaping or ambiguous key matching.
yq -e 'getpath(split(strenv(GITOPS_KEY); ".")) != null' "$FILE" >/dev/null || {
  echo "::error::YAML property $KEY is absent from $FILE"
  exit 1
}
yq -i 'setpath(split(strenv(GITOPS_KEY); "."); strenv(GITOPS_VALUE))' "$FILE"
git add -- "$FILE"
if git diff --cached --quiet; then
  echo "No change in GitOps YAML"
  exit 0
fi

git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
git commit -m "Update $KEY for GitOps deployment"
git pull --rebase origin "$BRANCH"
git push origin "HEAD:$BRANCH"
echo "GitOps YAML updated"

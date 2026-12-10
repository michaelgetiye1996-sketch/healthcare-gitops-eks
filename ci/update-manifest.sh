#!/usr/bin/env bash
# GitOps step: record the new image tag in Git.
# ArgoCD (inside the cluster) deploys whatever Git says.
set -euo pipefail
SERVICE="$1"; TAG="$2"; REGISTRY="$3"
git config --global user.name "proj2-codebuild"
git config --global user.email "codebuild@proj2.invalid"
rm -rf /tmp/gitops
URL="https://x-access-token:${GITHUB_TOKEN}@github.com/${GITHUB_REPO}.git"
git clone --depth 1 "$URL" /tmp/gitops
cd /tmp/gitops
FILE="k8s/${SERVICE}.yaml"
sed -i -E "s#image: .*/${SERVICE}:.*#image: ${REGISTRY}/${SERVICE}:${TAG}#" "$FILE"
grep -n "image:" "$FILE"
if git diff --quiet; then echo "Already at ${TAG}"; exit 0; fi

git add "$FILE"
git commit -m "ci: deploy ${SERVICE}:${TAG}"
git push origin main
echo "GitOps: pushed ${FILE} -> ${SERVICE}:${TAG}"

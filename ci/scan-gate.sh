#!/usr/bin/env bash
# DevSecOps gate: block deploy if Inspector finds CRITICAL vulnerabilities
set -euo pipefail
REPO="$1"; TAG="$2"
scan() {
  aws ecr describe-image-scan-findings \
    --repository-name "$REPO" --image-id imageTag="$TAG" --no-paginate "$@"
}
echo "== Waiting for Amazon Inspector scan of $REPO:$TAG =="
STATUS=PENDING
for i in $(seq 1 40); do
  STATUS=$(scan --query imageScanStatus.status --output text 2>/dev/null || echo PENDING)
  echo "  [$i] status: $STATUS"
  if [ "$STATUS" = COMPLETE ] || [ "$STATUS" = ACTIVE ]; then break; fi
  if [ "$STATUS" = FAILED ]; then echo "Scan failed - blocking"; exit 1; fi

  sleep 15
done
if [ "$STATUS" != COMPLETE ] && [ "$STATUS" != ACTIVE ]; then
  echo "Scan timed out - failing safe"; exit 1
fi
Q='imageScanFindings.enhancedFindings[?severity==`CRITICAL`]'
CRIT=$(scan --query imageScanFindings.findingSeverityCounts.CRITICAL --output text)
if [ "$CRIT" = "None" ]; then CRIT=0; fi
echo "CRITICAL findings: $CRIT"
if [ "$CRIT" -gt 0 ]; then
  scan --query "$Q[].packageVulnerabilityDetails.vulnerabilityId" --output text | head -5
  echo "SECURITY GATE FAILED - deployment BLOCKED"; exit 1
fi
echo "SECURITY GATE PASSED"

#!/usr/bin/env bash
set -euo pipefail

IMAGE="${1:?Usage: $0 IMAGE}"
TRIVY="aquasec/trivy@sha256:6c905f47039ccead7e05e9c452b9a880e02d5a410d7eb6b70fa71fd9f7f54a36"

WORK_DIR=$(mktemp -d)
trap 'rm -f "$WORK_DIR/image.tar"; rmdir "$WORK_DIR"' EXIT

docker save -o "$WORK_DIR/image.tar" "$IMAGE"

scan() {
    docker run --rm \
        -v "$WORK_DIR:/scan:ro" \
        -v wisecow-trivy-cache:/root/.cache/trivy \
        "$TRIVY" image \
        --input /scan/image.tar \
        --scanners vuln \
        --no-progress \
        "$@"
}

echo "=== Full HIGH and CRITICAL report ==="
scan --severity HIGH,CRITICAL --exit-code 0

echo "=== Critical vulnerability gate ==="
scan --skip-db-update \
     --severity CRITICAL --exit-code 1

echo "=== Fixable high vulnerability gate ==="
scan --skip-db-update \
     --severity HIGH --ignore-unfixed --exit-code 1

echo "SUCCESS: Security policy passed."

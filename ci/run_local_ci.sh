#!/usr/bin/env bash
# Local CI gate — replacement for .github/workflows/ci.yml (see Issue #9).
#
# Usage (from repo root, on any machine that has Docker):
#   ci/run_local_ci.sh
#
# Builds ci/Dockerfile.ci (python:3.12) and runs, in order:
#   1. flake8 . --count --select=E9,F63,F7,F82 --show-source --statistics  (0 errors tolerance)
#   2. python -m pytest tests/ -v                                          (must pass 100%)
#   3. bandit -r app/ -ll
#
# Exits non-zero if any gate fails or the build fails.

set -euo pipefail

# Resolve the repo root (parent of this script's directory)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "${REPO_ROOT}"

IMAGE_NAME="issuetrack-ci:local"

echo "==> Building CI image ${IMAGE_NAME} from ci/Dockerfile.ci ..."
docker build -f ci/Dockerfile.ci -t "${IMAGE_NAME}" .

echo "==> Running local CI gates (flake8 -> pytest -> bandit) ..."
docker run --rm "${IMAGE_NAME}"
exit_code=$?

if [ ${exit_code} -ne 0 ]; then
  echo "==> Local CI gate FAILED (exit ${exit_code})" >&2
  exit ${exit_code}
fi

echo "==> Local CI gate PASSED"
exit 0

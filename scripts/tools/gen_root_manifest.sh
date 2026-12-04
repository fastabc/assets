#!/usr/bin/env bash
# Regenerate the repository root manifest.json index from all sub-manifests.

set -euo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

# shellcheck source=./gh_release_lib.sh
. "$(dirname "$0")/gh_release_lib.sh"

write_root_manifest_json "${REPO_ROOT}"

#!/usr/bin/env bash
# Download latest (or pinned) Xray-core binaries into bin/xray/<os>-<arch>/xray.
#
# Usage:
#   ./update.sh                        # latest prerelease (or release fallback), default arches
#   ./update.sh v25.3.6                # pinned tag
#   USE_STABLE=1 ./update.sh           # query latest stable release instead of prerelease
#   ARCHES="linux-amd64 linux-arm64" ./update.sh

set -euo pipefail
cd "$(dirname "$0")"

PROJECT="XTLS/Xray-core"
BIN_NAME="xray"
FILE_NAME_PATTERN="Xray-linux-{file_arch}.zip"

# shellcheck source=../../scripts/tools/gh_release_lib.sh
. ../../scripts/tools/gh_release_lib.sh

DEFAULT_ARCHES="linux-amd64 linux-arm64 linux-armv7 linux-armv5"

update_arch() {
    local arch="$1"
    case "${arch}" in
        linux-amd64)
            download_release_bin "64" "linux-amd64"
            ;;
        linux-arm64)
            download_release_bin "arm64-v8a" "linux-arm64"
            ;;
        linux-armv7)
            download_release_bin "arm32-v7a" "linux-armv7" --lzma
            ;;
        linux-armv5)
            # armv5 uses upx-4.2.4 + --lzma for a working 32-bit ARM LZMA decompression stub
            UPX_BIN=upx-4.2.4 download_release_bin "arm32-v5" "linux-armv5" --lzma
            ;;
        *)
            _die "Unsupported arch '${arch}' (supported: linux-amd64, linux-arm64, linux-armv7, linux-armv5)"
            ;;
    esac
}

main() {
    if [ "${USE_STABLE:-0}" = "1" ]; then
        resolve_release_version "${1:-}"
    else
        resolve_prerelease_version "${1:-}"
    fi
    reset_bin_manifest
    local arch
    for arch in ${ARCHES:-${DEFAULT_ARCHES}}; do
        update_arch "${arch}"
    done
    checksum_binaries
    write_latest_version
    write_bin_manifest_json "bin/xray"
    write_root_manifest_json "$(cd ../.. && pwd)"
}

main "$@"

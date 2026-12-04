#!/usr/bin/env bash
# Download latest (or pinned) NaiveProxy binaries into bin/naive/<os>-<arch>/naive.
#
# Usage:
#   ./update.sh                        # latest release, default arches
#   ./update.sh v134.0.6998.165-1      # pinned tag
#   ARCHES="linux-arm64 linux-amd64" ./update.sh

set -euo pipefail
cd "$(dirname "$0")"

PROJECT="klzgrad/naiveproxy"
BIN_NAME="naive"
FILE_NAME_PATTERN="naiveproxy-v{version}-{file_arch}.tar.xz"

# shellcheck source=../../scripts/tools/gh_release_lib.sh
. ../../scripts/tools/gh_release_lib.sh

DEFAULT_ARCHES="linux-amd64 linux-arm64 linux-armv7 linux-armv5"

update_arch() {
    local arch="$1"
    case "${arch}" in
        linux-amd64)
            download_release_bin "linux-x64" "linux-amd64"
            ;;
        linux-arm64)
            download_release_bin "openwrt-aarch64_cortex-a53-static" "linux-arm64"
            ;;
        linux-armv7)
            download_release_bin "openwrt-arm_cortex-a9-static" "linux-armv7" --lzma
            ;;
        linux-armv5)
            # armv5 uses upx-4.2.4 + --lzma for a working 32-bit ARM LZMA decompression stub
            UPX_BIN=upx-4.2.4 download_release_bin "openwrt-arm_cortex-a9-static" "linux-armv5" --lzma
            ;;
        *)
            _die "Unsupported arch '${arch}' (supported: linux-amd64, linux-arm64, linux-armv7, linux-armv5)"
            ;;
    esac
}

main() {
    resolve_release_version "${1:-}"
    reset_bin_manifest
    local arch
    for arch in ${ARCHES:-${DEFAULT_ARCHES}}; do
        update_arch "${arch}"
    done
    checksum_binaries
    write_latest_version
    write_bin_manifest_json "bin/naive"
    write_root_manifest_json "$(cd ../.. && pwd)"
}

main "$@"

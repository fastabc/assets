#!/usr/bin/env bash
# Download latest (or pinned) Zashboard release archives into archives/zashboard/.
#
# Usage:
#   ./get_latest.sh                                  # default: dist-no-fonts.zip
#   ./get_latest.sh no-fonts full                    # download multiple variants
#   ./get_latest.sh dist-no-fonts.zip dist.zip       # exact upstream filenames also accepted
#   ./get_latest.sh all                              # download all official dist-*.zip variants
#   VERSION=v3.30.0 ./get_latest.sh no-fonts         # pin a specific release tag
#   ASSETS="no-fonts pingfang" ./get_latest.sh       # select variants via env var
#
# Supported variant shorthands:
#   no-fonts  -> dist-no-fonts.zip      (default, system fonts only)
#   full      -> dist.zip               (all bundled fonts)
#   cdn-fonts -> dist-cdn-fonts.zip     (fonts via CDN)
#   firasans  -> dist-firasans-only.zip
#   misans    -> dist-misans-only.zip
#   pingfang  -> dist-pingfang-only.zip
#   sarasa    -> dist-sarasa-only.zip
#   all       -> all 7 variants above

set -euo pipefail
cd "$(dirname "$0")"

PROJECT="Zephyruso/zashboard"

# shellcheck source=../../scripts/tools/gh_release_lib.sh
. ../../scripts/tools/gh_release_lib.sh

ALL_ASSETS=(
    "dist-no-fonts.zip"
    "dist.zip"
    "dist-cdn-fonts.zip"
    "dist-firasans-only.zip"
    "dist-misans-only.zip"
    "dist-pingfang-only.zip"
    "dist-sarasa-only.zip"
)

resolve_asset_name() {
    case "$1" in
        no-fonts|dist-no-fonts.zip)   printf 'dist-no-fonts.zip' ;;
        full|default|dist.zip)        printf 'dist.zip' ;;
        cdn-fonts|dist-cdn-fonts.zip) printf 'dist-cdn-fonts.zip' ;;
        firasans|dist-firasans-only.zip) printf 'dist-firasans-only.zip' ;;
        misans|dist-misans-only.zip)  printf 'dist-misans-only.zip' ;;
        pingfang|dist-pingfang-only.zip) printf 'dist-pingfang-only.zip' ;;
        sarasa|dist-sarasa-only.zip)  printf 'dist-sarasa-only.zip' ;;
        *.zip)                        printf '%s' "$1" ;;
        *)
            _die "Unknown zashboard variant '$1' (supported: no-fonts, full, cdn-fonts, firasans, misans, pingfang, sarasa, all, or exact *.zip)"
            ;;
    esac
}

main() {
    local requested=()
    if [ "$#" -gt 0 ]; then
        requested=("$@")
    elif [ -n "${ASSETS:-}" ]; then
        # shellcheck disable=SC2206
        requested=(${ASSETS})
    else
        requested=("no-fonts")
    fi

    local assets=()
    local item resolved
    for item in "${requested[@]}"; do
        if [ "${item}" = "all" ]; then
            assets=("${ALL_ASSETS[@]}")
            break
        fi
        resolved="$(resolve_asset_name "${item}")"
        assets+=("${resolved}")
    done

    resolve_release_version "${VERSION:-}"

    local asset
    for asset in "${assets[@]}"; do
        download_release_asset "${asset}" "${asset}" verify_zip
    done

    local zip_files=()
    local f
    while IFS= read -r f; do
        [ -n "${f}" ] && zip_files+=("${f#./}")
    done < <(find . -maxdepth 1 -type f -name '*.zip' | sort)
    write_checksums "${zip_files[@]}"
    write_latest_version
    write_archive_manifest_json "zashboard" "archives/zashboard" "${zip_files[@]}"
    write_root_manifest_json "$(cd ../.. && pwd)"
}

main "$@"

# shellcheck shell=bash
# Common helper library for downloading GitHub Release binaries/assets and
# CDN/HTTP resources into this repository.
#
# Usage:
#   source "$(dirname "$0")/../../scripts/tools/gh_release_lib.sh"
#
# Caller variables (for GitHub Release helpers):
#   PROJECT                     - GitHub repository in "owner/repo" format
#   BIN_NAME                    - Executable basename (for download_release_bin)
#   BIN_NAME_IN_ARCHIVE_PATTERN - Optional filename inside archive (defaults to BIN_NAME)
#   FILE_NAME_PATTERN           - Archive template supporting {tag}, {version}, {file_arch}
#   extract_archive()           - Optional custom extractor: extract_archive <archive> <bin_in_archive>
#                                 (defaults to built-in extract_archive_auto)
#
# Optional environment overrides:
#   VERSION                     - Pin a specific version/tag (e.g. v25.3.6) instead of API lookup
#   GITHUB_TOKEN                - GitHub token to avoid anonymous API rate limits
#   GH_API                      - GitHub API base URL (default: https://api.github.com)
#   CURL                        - Custom curl command and flags
#   UPX_BIN                     - Explicit UPX binary (e.g. upx-4.2.4)
#   SKIP_UPX                    - Set to 1 to skip UPX compression
#   REQUIRE_UPX                 - Set to 1 to fail if UPX is missing or compression fails
#   JSDELIVR_MAX_BYTES          - Size warning threshold in bytes (default: 20971520 = 20 MiB)

set -euo pipefail

: "${GH_API:=https://api.github.com}"
: "${CURL:=curl -fSL --retry 3 --retry-delay 2 --connect-timeout 15}"
: "${JSDELIVR_MAX_BYTES:=20971520}"

_have() { command -v "$1" >/dev/null 2>&1; }

_log()  { printf '[%s] %s\n' "$(date +%H:%M:%S)" "$*" >&2; }
_warn() { printf '[%s] WARN: %s\n' "$(date +%H:%M:%S)" "$*" >&2; }
_die()  { printf '[%s] ERROR: %s\n' "$(date +%H:%M:%S)" "$*" >&2; exit 1; }

_file_size() {
    wc -c < "$1" | tr -d ' '
}

warn_if_over_jsdelivr_limit() {
    local file="$1"
    local size
    size="$(_file_size "${file}")"
    if [ "${size}" -gt "${JSDELIVR_MAX_BYTES}" ]; then
        _warn "${file} is ${size} bytes (> 20 MiB jsDelivr limit); use raw.githubusercontent.com or compress it"
    fi
}

_gh_curl() {
    if [ -n "${GITHUB_TOKEN:-}" ]; then
        $CURL -H "Authorization: Bearer ${GITHUB_TOKEN}" -H "Accept: application/vnd.github+json" "$@"
    else
        $CURL -H "Accept: application/vnd.github+json" "$@"
    fi
}

_extract_tag() {
    if _have jq; then
        jq -r '.tag_name // empty'
    elif _have python3; then
        python3 -c 'import json, sys; print(json.load(sys.stdin).get("tag_name") or "")'
    else
        sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n1
    fi
}

_extract_first_prerelease_tag() {
    if _have jq; then
        jq -r 'map(select(.prerelease==true)) | .[0].tag_name // empty'
    elif _have python3; then
        python3 -c '
import json, sys
for r in json.load(sys.stdin):
    if r.get("prerelease"):
        print(r.get("tag_name") or "")
        break
'
    else
        awk '
            /"tag_name"[[:space:]]*:/ {
                s = $0
                sub(/.*"tag_name"[[:space:]]*:[[:space:]]*"/, "", s)
                sub(/".*/, "", s)
                tag = s
            }
            /"prerelease"[[:space:]]*:[[:space:]]*true/ && tag != "" {
                print tag
                exit
            }
        '
    fi
}

_set_resolved_tag() {
    local tag="$1"
    [ -n "${tag}" ] || _die "Resolved empty tag for ${PROJECT:-unknown}"
    LATEST_TAG="${tag}"
    LATEST_VERSION="${tag#v}"
}

set_latest_release_version() {
    [ -n "${PROJECT:-}" ] || _die "PROJECT not set"
    _log "Querying latest release of ${PROJECT}..."
    local tag
    tag="$(_gh_curl "${GH_API}/repos/${PROJECT}/releases/latest" | _extract_tag)"
    [ -n "${tag}" ] || _die "Could not determine latest release for ${PROJECT}"
    _set_resolved_tag "${tag}"
    _log "Latest release: ${LATEST_TAG}"
}

set_latest_prerelease_version() {
    [ -n "${PROJECT:-}" ] || _die "PROJECT not set"
    _log "Querying latest prerelease of ${PROJECT}..."
    local tag
    tag="$(_gh_curl "${GH_API}/repos/${PROJECT}/releases?per_page=20" | _extract_first_prerelease_tag)"
    if [ -z "${tag}" ]; then
        _warn "No prerelease found for ${PROJECT}, falling back to latest release"
        set_latest_release_version
        return
    fi
    _set_resolved_tag "${tag}"
    _log "Latest prerelease: ${LATEST_TAG}"
}

resolve_release_version() {
    local pinned="${1:-${VERSION:-}}"
    if [ -n "${pinned}" ]; then
        _set_resolved_tag "${pinned}"
        _log "Using pinned version: ${LATEST_TAG}"
    else
        set_latest_release_version
    fi
}

resolve_prerelease_version() {
    local pinned="${1:-${VERSION:-}}"
    if [ -n "${pinned}" ]; then
        _set_resolved_tag "${pinned}"
        _log "Using pinned version: ${LATEST_TAG}"
    else
        set_latest_prerelease_version
    fi
}

_release_download_url() {
    local asset="$1"
    [ -n "${PROJECT:-}" ] || _die "PROJECT not set"
    [ -n "${LATEST_TAG:-}" ] || _die "LATEST_TAG not set; call resolve_*_version first"
    printf 'https://github.com/%s/releases/download/%s/%s' "${PROJECT}" "${LATEST_TAG}" "${asset}"
}

# Built-in verifiers
verify_nonempty() {
    [ -s "$1" ]
}

verify_min_size() {
    local min_bytes="$1"
    local file="$2"
    local size
    size="$(_file_size "${file}")"
    [ "${size}" -ge "${min_bytes}" ]
}

verify_zip() {
    verify_nonempty "$1" || return 1
    if _have unzip; then
        unzip -tq "$1" >/dev/null
    fi
}

# download_url <dest_path> <verify_fn_or_empty> <url1> [url2 ...]
#   Tries each URL in order and atomically installs into dest_path on success.
download_url() {
    local dest="$1"
    local verify_fn="$2"
    shift 2
    [ "$#" -gt 0 ] || _die "download_url requires at least one URL"

    local dest_dir
    dest_dir="$(dirname "${dest}")"
    mkdir -p "${dest_dir}"

    local tmp_file
    tmp_file="$(mktemp "${dest}.XXXXXX.tmp")"
    # shellcheck disable=SC2064
    trap "rm -f '${tmp_file}'" RETURN

    local url ok=0
    for url in "$@"; do
        _log "Downloading ${url}"
        if $CURL -o "${tmp_file}" "${url}"; then
            if [ -n "${verify_fn}" ]; then
                if "${verify_fn}" "${tmp_file}"; then
                    ok=1
                    break
                else
                    _warn "Verification failed for ${url}, trying next mirror if available"
                fi
            elif [ -s "${tmp_file}" ]; then
                ok=1
                break
            fi
        else
            _warn "Download failed for ${url}, trying next mirror if available"
        fi
    done

    [ "${ok}" -eq 1 ] || _die "All download URLs failed for ${dest}"

    mv -f "${tmp_file}" "${dest}"
    trap - RETURN

    local size
    size="$(_file_size "${dest}")"
    _log "Installed ${dest} (${size} bytes)"
    warn_if_over_jsdelivr_limit "${dest}"
}

# download_release_asset <asset_name> <dest_path> [verify_fn]
download_release_asset() {
    local asset="$1"
    local dest="$2"
    local verify_fn="${3:-verify_nonempty}"
    local url
    url="$(_release_download_url "${asset}")"
    download_url "${dest}" "${verify_fn}" "${url}"
}

# Default archive extractor; callers may define extract_archive() to override.
extract_archive_auto() {
    local archive="$1"
    local bin_in_archive="${2:-}"
    case "${archive}" in
        *.zip)
            if [ -n "${bin_in_archive}" ]; then
                unzip -o "${archive}" "${bin_in_archive}" >/dev/null 2>&1 || unzip -o "${archive}" >/dev/null
            else
                unzip -o "${archive}" >/dev/null
            fi
            ;;
        *.tar.xz|*.txz|*.tar.gz|*.tgz|*.tar.bz2|*.tar)
            tar -xf "${archive}"
            ;;
        *.gz)
            gunzip -f "${archive}"
            ;;
        *)
            _die "Unsupported archive format: ${archive}"
            ;;
    esac
}

reset_bin_manifest() {
    printf '# path\tsize_bytes\traw_bytes\tupx\n' > manifest.txt
}

_append_bin_manifest() {
    local path="$1" size="$2" raw_size="$3" upx_note="$4"
    if [ -f manifest.txt ]; then
        printf '%s\t%s\t%s\t%s\n' "${path}" "${size}" "${raw_size}" "${upx_note}" >> manifest.txt
    fi
}

_compress_with_upx() {
    local target="$1"
    local label="$2"
    local out_dir="$3"
    shift 3 || true

    LAST_UPX_NOTE="none"

    case "${out_dir}" in
        darwin-*)
            _log "Skipping UPX for macOS target ${label} (preserves Mach-O signature)"
            LAST_UPX_NOTE="skipped(darwin)"
            return 0
            ;;
    esac

    if [ "${SKIP_UPX:-0}" = "1" ]; then
        _log "SKIP_UPX=1; skipping UPX compression for ${label}"
        LAST_UPX_NOTE="skipped(env)"
        return 0
    fi

    local upx_bin=""
    if [ -n "${UPX_BIN:-}" ]; then
        if _have "${UPX_BIN}"; then
            upx_bin="${UPX_BIN}"
        else
            if [ "${REQUIRE_UPX:-0}" = "1" ]; then
                _die "REQUIRE_UPX=1 but ${UPX_BIN} not found in PATH for ${label}"
            fi
            _warn "${UPX_BIN} not found in PATH; skipping compression for ${label}"
            LAST_UPX_NOTE="missing(${UPX_BIN})"
            return 0
        fi
    elif _have upx-5.0.2; then
        upx_bin="upx-5.0.2"
    elif _have upx; then
        upx_bin="upx"
    else
        if [ "${REQUIRE_UPX:-0}" = "1" ]; then
            _die "REQUIRE_UPX=1 but no upx binary found in PATH for ${label}"
        fi
        _warn "upx not found in PATH; skipping compression for ${label}"
        LAST_UPX_NOTE="missing(upx)"
        return 0
    fi

    _log "Compressing ${label} with ${upx_bin} --ultra-brute $*..."
    if "${upx_bin}" -q --ultra-brute "$@" "${target}" >/dev/null 2>&1; then
        if [ "$#" -gt 0 ]; then
            LAST_UPX_NOTE="${upx_bin} --ultra-brute $*"
        else
            LAST_UPX_NOTE="${upx_bin} --ultra-brute"
        fi
    else
        if [ "${REQUIRE_UPX:-0}" = "1" ]; then
            _die "REQUIRE_UPX=1 and ${upx_bin} compression failed for ${label}"
        fi
        _warn "${upx_bin} compression failed for ${label}, keeping uncompressed binary"
        LAST_UPX_NOTE="failed(${upx_bin})"
    fi
}

# download_release_bin <file_arch> <out_dir> [extra_upx_flags...]
#   Downloads release archive, extracts BIN_NAME, optionally runs UPX, and
#   installs to <out_dir>/<BIN_NAME>.
download_release_bin() {
    local file_arch="$1"
    local out_dir="$2"
    shift 2 || true

    [ -n "${BIN_NAME:-}" ] || _die "BIN_NAME not set"
    [ -n "${FILE_NAME_PATTERN:-}" ] || _die "FILE_NAME_PATTERN not set"

    local archive
    archive="${FILE_NAME_PATTERN//\{tag\}/${LATEST_TAG}}"
    archive="${archive//\{version\}/${LATEST_VERSION}}"
    archive="${archive//\{file_arch\}/${file_arch}}"

    local url
    url="$(_release_download_url "${archive}")"
    local bin_in_archive="${BIN_NAME_IN_ARCHIVE_PATTERN:-${BIN_NAME}}"

    local tmp raw_size final_size
    tmp="$(mktemp -d)"
    # shellcheck disable=SC2064
    trap "rm -rf '${tmp}'" RETURN

    _log "Downloading ${url}"
    ( cd "${tmp}" && $CURL -o "${archive}" "${url}" )

    if declare -F extract_archive >/dev/null 2>&1; then
        ( cd "${tmp}" && extract_archive "${archive}" "${bin_in_archive}" )
    else
        ( cd "${tmp}" && extract_archive_auto "${archive}" "${bin_in_archive}" )
    fi

    local extracted
    extracted="$(find "${tmp}" -type f -name "${BIN_NAME}" ! -name '*.tar*' ! -name '*.zip' | head -n1)"
    [ -n "${extracted}" ] || _die "Extracted binary '${BIN_NAME}' not found in ${archive}"

    chmod +x "${extracted}"
    raw_size="$(_file_size "${extracted}")"
    _compress_with_upx "${extracted}" "${out_dir}/${BIN_NAME}" "${out_dir}" "$@"

    mkdir -p "${out_dir}"
    mv -f "${extracted}" "${out_dir}/${BIN_NAME}"

    local dest="${out_dir}/${BIN_NAME}"
    final_size="$(_file_size "${dest}")"
    _log "Installed ${dest} (${raw_size} -> ${final_size} bytes, upx: ${LAST_UPX_NOTE})"
    _append_bin_manifest "${dest}" "${final_size}" "${raw_size}" "${LAST_UPX_NOTE}"
    warn_if_over_jsdelivr_limit "${dest}"
}

write_sha256sum() {
    local out="sha256sum.txt"
    : > "${out}"
    local f
    for f in "$@"; do
        [ -f "${f}" ] || continue
        if _have sha256sum; then
            sha256sum "${f}" >> "${out}"
        elif _have shasum; then
            shasum -a 256 "${f}" >> "${out}"
        else
            _warn "Neither sha256sum nor shasum found; skipping ${out}"
            rm -f "${out}"
            return 0
        fi
    done
    _log "Wrote ${out}"
}

write_md5sum() {
    local out="md5sum.txt"
    : > "${out}"
    local f
    for f in "$@"; do
        [ -f "${f}" ] || continue
        if _have md5sum; then
            md5sum "${f}" >> "${out}"
        elif _have md5; then
            printf '%s  %s\n' "$(md5 -q "${f}")" "${f}" >> "${out}"
        else
            _warn "Neither md5sum nor md5 found; skipping ${out}"
            rm -f "${out}"
            return 0
        fi
    done
    _log "Wrote ${out}"
}

write_checksums() {
    write_sha256sum "$@"
    write_md5sum "$@"
}

checksum_binaries() {
    [ -n "${BIN_NAME:-}" ] || _die "BIN_NAME not set"
    local files=()
    local f
    while IFS= read -r f; do
        [ -n "${f}" ] && files+=("${f#./}")
    done < <(find . -mindepth 2 -maxdepth 2 -type f -name "${BIN_NAME}" | sort)
    write_checksums "${files[@]}"
}

write_latest_version() {
    [ -n "${LATEST_TAG:-}" ] || _die "LATEST_TAG not set"
    printf '%s\n' "${LATEST_TAG}" > latest.txt
    _log "Wrote latest.txt (${LATEST_TAG})"
}

write_updated_timestamp() {
    local ts
    ts="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    printf '%s\n' "${ts}" > updated.txt
    _log "Wrote updated.txt (${ts})"
}

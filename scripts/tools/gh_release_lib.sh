# shellcheck shell=bash
# Common helper library for downloading GitHub Release binaries/assets and
# CDN/HTTP resources into this repository, plus unified manifest.json (SSOT)
# generation.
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
#   ASSETS_REPO                 - Public repo slug for root manifest (default: fastabc/assets)
#   VERSION                     - Pin a specific version/tag (e.g. v25.3.6) instead of API lookup
#   GITHUB_TOKEN                - GitHub token to avoid anonymous API rate limits
#   GH_API                      - GitHub API base URL (default: https://api.github.com)
#   CURL                        - Custom curl command and flags
#   ARCHIVE_BIN                 - 1 (default): store binaries as .tar.gz; 0: store bare executables
#   UPX_BIN                     - Explicit UPX binary (e.g. upx-4.2.4)
#   UPX_LEVEL                   - UPX compression level flag (default: -9; e.g. --best or --ultra-brute)
#   SKIP_UPX                    - Set to 1 to skip producing the -upx variant
#   REQUIRE_UPX                 - Set to 1 to fail if UPX is missing or compression fails
#   JSDELIVR_MAX_BYTES          - Size warning threshold in bytes (default: 20971520 = 20 MiB)

set -euo pipefail

: "${ASSETS_REPO:=fastabc/assets}"
: "${GH_API:=https://api.github.com}"
: "${CURL:=curl -fSL --retry 3 --retry-delay 2 --connect-timeout 15}"
: "${ARCHIVE_BIN:=1}"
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
        _warn "${file} is ${size} bytes (> 20 MiB jsDelivr limit); use raw.githubusercontent.com or -upx variant"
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

# pack_bin_targz <src_bin> <inner_name> <dest_targz>
#   Packs src_bin as <inner_name> (mode 0755) into a clean .tar.gz without macOS xattrs.
pack_bin_targz() {
    local src_bin="$1" inner_name="$2" dest_targz="$3"
    local stage
    stage="$(mktemp -d)"
    # shellcheck disable=SC2064
    trap "rm -rf '${stage}'" RETURN

    cp -f "${src_bin}" "${stage}/${inner_name}"
    chmod 0755 "${stage}/${inner_name}"
    mkdir -p "$(dirname "${dest_targz}")"

    local abs_dest
    abs_dest="$(cd "$(dirname "${dest_targz}")" && pwd)/$(basename "${dest_targz}")"
    COPYFILE_DISABLE=1 tar -czf "${abs_dest}" -C "${stage}" "${inner_name}"
}

reset_bin_manifest() {
    BIN_UPX_NOTES_FILE="$(mktemp)"
    trap 'rm -f "${BIN_UPX_NOTES_FILE:-}"' EXIT
}

_record_upx_note() {
    local arch="$1" note="$2"
    if [ -n "${BIN_UPX_NOTES_FILE:-}" ]; then
        printf '%s\t%s\n' "${arch}" "${note}" >> "${BIN_UPX_NOTES_FILE}"
    fi
}

_compress_with_upx() {
    local target="$1"
    local label="$2"
    local out_dir="$3"
    shift 3 || true

    LAST_UPX_OK=0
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
            _warn "${UPX_BIN} not found in PATH; skipping ${label}"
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
        _warn "upx not found in PATH; skipping ${label}"
        LAST_UPX_NOTE="missing(upx)"
        return 0
    fi

    local level="${UPX_LEVEL:--9}"
    _log "Compressing ${label} with ${upx_bin} ${level} $*..."
    if "${upx_bin}" -q "${level}" "$@" "${target}" >/dev/null 2>&1; then
        LAST_UPX_OK=1
        if [ "$#" -gt 0 ]; then
            LAST_UPX_NOTE="${upx_bin} ${level} $*"
        else
            LAST_UPX_NOTE="${upx_bin} ${level}"
        fi
    else
        if [ "${REQUIRE_UPX:-0}" = "1" ]; then
            _die "REQUIRE_UPX=1 and ${upx_bin} compression failed for ${label}"
        fi
        _warn "${upx_bin} compression failed for ${label}; skipping -upx variant"
        LAST_UPX_NOTE="failed(${upx_bin})"
    fi
}

# download_release_bin <file_arch> <out_dir> [extra_upx_flags...]
#   Downloads release archive, extracts BIN_NAME, installs both raw and UPX
#   variants into <out_dir>/:
#     ARCHIVE_BIN=1 (default): <BIN_NAME>.tar.gz & <BIN_NAME>-upx.tar.gz (inner file: <BIN_NAME>)
#     ARCHIVE_BIN=0          : <BIN_NAME>        & <BIN_NAME>-upx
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

    local tmp raw_size out_size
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

    chmod 0755 "${extracted}"
    raw_size="$(_file_size "${extracted}")"
    mkdir -p "${out_dir}"

    # 1. Install raw (non-UPX) variant
    if [ "${ARCHIVE_BIN}" = "1" ]; then
        local raw_dest="${out_dir}/${BIN_NAME}.tar.gz"
        pack_bin_targz "${extracted}" "${BIN_NAME}" "${raw_dest}"
        rm -f "${out_dir}/${BIN_NAME}"
        out_size="$(_file_size "${raw_dest}")"
        _log "Installed ${raw_dest} (${raw_size} -> ${out_size} bytes, tar.gz raw)"
        warn_if_over_jsdelivr_limit "${raw_dest}"
    else
        local raw_dest="${out_dir}/${BIN_NAME}"
        cp -f "${extracted}" "${raw_dest}"
        rm -f "${out_dir}/${BIN_NAME}.tar.gz"
        _log "Installed ${raw_dest} (${raw_size} bytes, raw)"
        warn_if_over_jsdelivr_limit "${raw_dest}"
    fi

    # 2. Produce UPX-compressed variant
    local upx_label="${out_dir}/${BIN_NAME}-upx"
    _compress_with_upx "${extracted}" "${upx_label}" "${out_dir}" "$@"
    if [ "${LAST_UPX_OK}" -eq 1 ]; then
        _record_upx_note "${out_dir}" "${LAST_UPX_NOTE}"
        if [ "${ARCHIVE_BIN}" = "1" ]; then
            local upx_dest="${out_dir}/${BIN_NAME}-upx.tar.gz"
            pack_bin_targz "${extracted}" "${BIN_NAME}" "${upx_dest}"
            rm -f "${out_dir}/${BIN_NAME}-upx"
            out_size="$(_file_size "${upx_dest}")"
            _log "Installed ${upx_dest} (${raw_size} -> ${out_size} bytes, tar.gz upx: ${LAST_UPX_NOTE})"
            warn_if_over_jsdelivr_limit "${upx_dest}"
        else
            local upx_dest="${out_dir}/${BIN_NAME}-upx"
            mv -f "${extracted}" "${upx_dest}"
            rm -f "${out_dir}/${BIN_NAME}-upx.tar.gz"
            out_size="$(_file_size "${upx_dest}")"
            _log "Installed ${upx_dest} (${raw_size} -> ${out_size} bytes, upx: ${LAST_UPX_NOTE})"
            warn_if_over_jsdelivr_limit "${upx_dest}"
        fi
    fi
}

# Unified schema v1: bin/<tool>/manifest.json
write_bin_manifest_json() {
    local base_path="${1:-bin/${BIN_NAME}}"
    [ -n "${BIN_NAME:-}" ] || _die "BIN_NAME not set"
    [ -n "${PROJECT:-}" ] || _die "PROJECT not set"
    [ -n "${LATEST_TAG:-}" ] || _die "LATEST_TAG not set"
    _have python3 || _die "python3 is required to generate manifest.json"

    local updated_at
    updated_at="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

    python3 - "${BIN_NAME}" "${PROJECT}" "${LATEST_TAG}" "${updated_at}" "${base_path}" "${JSDELIVR_MAX_BYTES}" "${BIN_UPX_NOTES_FILE:-}" <<'PY' > manifest.json
import hashlib
import json
import os
import sys
import tarfile

bin_name, project, version, updated_at, base_path, max_bytes_str, notes_file = sys.argv[1:8]
max_bytes = int(max_bytes_str)

upx_notes = {}
if notes_file and os.path.isfile(notes_file):
    with open(notes_file, "r", encoding="utf-8") as fh:
        for line in fh:
            line = line.rstrip("\n")
            if "\t" in line:
                k, v = line.split("\t", 1)
                upx_notes[k] = v

def hash_stream(stream):
    h_sha256 = hashlib.sha256()
    h_md5 = hashlib.md5()
    size = 0
    for chunk in iter(lambda: stream.read(1024 * 1024), b""):
        size += len(chunk)
        h_sha256.update(chunk)
        h_md5.update(chunk)
    return size, h_sha256.hexdigest(), h_md5.hexdigest()

def file_entry(rel_path, fmt, os_name, arch_name, variant, upx_note=None):
    with open(rel_path, "rb") as f:
        size, sha256_hex, md5_hex = hash_stream(f)
    entry = {
        "path": rel_path,
        "format": fmt,
        "os": os_name,
        "arch": arch_name,
        "variant": variant,
        "size": size,
        "sha256": sha256_hex,
        "md5": md5_hex,
        "jsdelivr_ok": size <= max_bytes,
    }
    if upx_note is not None:
        entry["upx"] = upx_note
    if fmt == "tar.gz":
        with tarfile.open(rel_path, "r:gz") as tf:
            for member in tf.getmembers():
                if member.isfile():
                    inner_f = tf.extractfile(member)
                    if inner_f is not None:
                        inner_size, inner_sha256, inner_md5 = hash_stream(inner_f)
                        entry["inner_file"] = os.path.basename(member.name)
                        entry["inner_size"] = inner_size
                        entry["inner_sha256"] = inner_sha256
                        entry["inner_md5"] = inner_md5
                        break
    return entry

files = []
for d in sorted(os.listdir(".")):
    if not os.path.isdir(d) or d.startswith("."):
        continue
    if "-" in d:
        os_name, arch_name = d.split("-", 1)
    else:
        os_name, arch_name = "linux", d

    candidates = [
        (os.path.join(d, f"{bin_name}.tar.gz"),     "tar.gz", "raw", None),
        (os.path.join(d, f"{bin_name}-upx.tar.gz"), "tar.gz", "upx", upx_notes.get(d, "upx")),
        (os.path.join(d, bin_name),                 "raw",    "raw", None),
        (os.path.join(d, f"{bin_name}-upx"),        "raw",    "upx", upx_notes.get(d, "upx")),
    ]
    for path, fmt, variant, note in candidates:
        if os.path.isfile(path):
            files.append(file_entry(path, fmt, os_name, arch_name, variant, note))

manifest = {
    "schema_version": 1,
    "name": bin_name,
    "kind": "bin",
    "project": project,
    "version": version,
    "updated_at": updated_at,
    "base_path": base_path,
    "files": files,
}
print(json.dumps(manifest, indent=2, ensure_ascii=False))
PY
    _log "Wrote manifest.json (${BIN_NAME} ${LATEST_TAG})"
}

# Unified schema v1: archives/<name>/manifest.json
# write_archive_manifest_json <name> <base_path> <file1> [file2 ...]
write_archive_manifest_json() {
    local name="$1" base_path="$2"
    shift 2
    [ -n "${PROJECT:-}" ] || _die "PROJECT not set"
    [ -n "${LATEST_TAG:-}" ] || _die "LATEST_TAG not set"
    _have python3 || _die "python3 is required to generate manifest.json"

    local updated_at
    updated_at="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

    python3 - "${name}" "${PROJECT}" "${LATEST_TAG}" "${updated_at}" "${base_path}" "${JSDELIVR_MAX_BYTES}" "$@" <<'PY' > manifest.json
import hashlib
import json
import os
import sys

name, project, version, updated_at, base_path, max_bytes_str = sys.argv[1:7]
rel_files = sys.argv[7:]
max_bytes = int(max_bytes_str)

VARIANT_MAP = {
    "dist-no-fonts.zip": "no-fonts",
    "dist.zip": "full",
    "dist-cdn-fonts.zip": "cdn-fonts",
    "dist-firasans-only.zip": "firasans",
    "dist-misans-only.zip": "misans",
    "dist-pingfang-only.zip": "pingfang",
    "dist-sarasa-only.zip": "sarasa",
}

files = []
for rel_path in sorted(rel_files):
    if not os.path.isfile(rel_path):
        continue
    h_sha256 = hashlib.sha256()
    h_md5 = hashlib.md5()
    size = 0
    with open(rel_path, "rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            size += len(chunk)
            h_sha256.update(chunk)
            h_md5.update(chunk)
    base = os.path.basename(rel_path)
    fmt = "tar.gz" if base.endswith(".tar.gz") else ("zip" if base.endswith(".zip") else "raw")
    variant = VARIANT_MAP.get(base, os.path.splitext(base)[0])
    files.append({
        "path": rel_path,
        "format": fmt,
        "variant": variant,
        "size": size,
        "sha256": h_sha256.hexdigest(),
        "md5": h_md5.hexdigest(),
        "jsdelivr_ok": size <= max_bytes,
    })

manifest = {
    "schema_version": 1,
    "name": name,
    "kind": "archive",
    "project": project,
    "version": version,
    "updated_at": updated_at,
    "base_path": base_path,
    "files": files,
}
print(json.dumps(manifest, indent=2, ensure_ascii=False))
PY
    _log "Wrote manifest.json (${name} ${LATEST_TAG})"
}

# Unified schema v1: rules/geo/manifest.json
# write_geo_manifest_json <base_path> <file1> [file2 ...]
write_geo_manifest_json() {
    local base_path="$1"
    shift 1
    _have python3 || _die "python3 is required to generate manifest.json"

    local updated_at
    updated_at="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

    python3 - "${updated_at}" "${base_path}" "${JSDELIVR_MAX_BYTES}" "$@" <<'PY' > manifest.json
import hashlib
import json
import os
import sys

updated_at, base_path, max_bytes_str = sys.argv[1:4]
rel_files = sys.argv[4:]
max_bytes = int(max_bytes_str)

GEO_META = {
    "meta/geoip-lite.dat":                 ("lite",         "MetaCubeX/meta-rules-dat"),
    "meta/geosite-lite.dat":               ("lite",         "MetaCubeX/meta-rules-dat"),
    "meta/geoip.dat":                      ("meta",         "MetaCubeX/meta-rules-dat"),
    "meta/geosite.dat":                    ("meta",         "MetaCubeX/meta-rules-dat"),
    "loyalsoldier/geoip.dat":              ("loyalsoldier", "Loyalsoldier/v2ray-rules-dat"),
    "loyalsoldier/geosite.dat":            ("loyalsoldier", "Loyalsoldier/v2ray-rules-dat"),
    "mmdb/GeoLite2-Country.mmdb":          ("mmdb",         "P3TERX/GeoLite.mmdb"),
    "mmdb/GeoLite2-ASN.mmdb":              ("mmdb",         "P3TERX/GeoLite.mmdb"),
    "lists/chnroutes.txt":                 ("lists",        "misakaio/chnroutes2"),
    "lists/chn-cidr-ipv4.yaml":            ("lists",        "fernvenue/chn-cidr-list"),
    "lists/chn-cidr-ipv6.yaml":            ("lists",        "fernvenue/chn-cidr-list"),
    "lists/china_ip_list.txt":             ("lists",        "17mon/china_ip_list"),
    "lists/accelerated-domains.china.conf":("lists",        "felixonmars/dnsmasq-china-list"),
}

files = []
for rel_path in sorted(rel_files):
    if not os.path.isfile(rel_path):
        continue
    h_sha256 = hashlib.sha256()
    h_md5 = hashlib.md5()
    size = 0
    with open(rel_path, "rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            size += len(chunk)
            h_sha256.update(chunk)
            h_md5.update(chunk)
    group, project = GEO_META.get(rel_path, (os.path.dirname(rel_path) or "other", ""))
    entry = {
        "path": rel_path,
        "format": "raw",
        "group": group,
        "size": size,
        "sha256": h_sha256.hexdigest(),
        "md5": h_md5.hexdigest(),
        "jsdelivr_ok": size <= max_bytes,
    }
    if project:
        entry["project"] = project
    files.append(entry)

manifest = {
    "schema_version": 1,
    "name": "geo",
    "kind": "geo",
    "updated_at": updated_at,
    "base_path": base_path,
    "files": files,
}
print(json.dumps(manifest, indent=2, ensure_ascii=False))
PY
    _log "Wrote manifest.json (geo)"
}

# Root index manifest.json aggregating all sub-package manifest.json files.
# write_root_manifest_json [repo_root]
write_root_manifest_json() {
    local repo_root="${1:-.}"
    _have python3 || _die "python3 is required to generate root manifest.json"

    local updated_at
    updated_at="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

    python3 - "${repo_root}" "${ASSETS_REPO}" "${updated_at}" <<'PY' > "${repo_root}/manifest.json"
import glob
import json
import os
import sys

repo_root, repo_slug, updated_at = sys.argv[1:4]
repo_root = os.path.abspath(repo_root)

packages = {}
patterns = [
    os.path.join(repo_root, "bin", "*", "manifest.json"),
    os.path.join(repo_root, "archives", "*", "manifest.json"),
    os.path.join(repo_root, "rules", "*", "manifest.json"),
]

found = []
for pat in patterns:
    found.extend(glob.glob(pat))

for abs_path in sorted(set(found)):
    rel_manifest = os.path.relpath(abs_path, repo_root).replace(os.sep, "/")
    with open(abs_path, "r", encoding="utf-8") as fh:
        data = json.load(fh)
    name = data.get("name") or os.path.basename(os.path.dirname(abs_path))
    pkg = {
        "kind": data.get("kind", ""),
        "version": data.get("version", ""),
        "updated_at": data.get("updated_at", ""),
        "manifest": rel_manifest,
    }
    if data.get("project"):
        pkg["project"] = data["project"]
    packages[name] = pkg

root_manifest = {
    "schema_version": 1,
    "repo": repo_slug,
    "updated_at": updated_at,
    "cdn_templates": {
        "testingcf": f"https://testingcf.jsdelivr.net/gh/{repo_slug}@{{ref}}/{{path}}",
        "fastly": f"https://fastly.jsdelivr.net/gh/{repo_slug}@{{ref}}/{{path}}",
        "jsdelivr": f"https://cdn.jsdelivr.net/gh/{repo_slug}@{{ref}}/{{path}}",
        "raw": f"https://raw.githubusercontent.com/{repo_slug}/{{ref}}/{{path}}",
    },
    "packages": dict(sorted(packages.items())),
}
print(json.dumps(root_manifest, indent=2, ensure_ascii=False))
PY
    _log "Wrote root ${repo_root}/manifest.json"
    render_readme_tables "${repo_root}"
}

# Auto-render current package versions, sizes, and clickable CDN links into
# {bin,rules,archives}/README.md between <!-- ASSETS_TABLE:START --> and
# <!-- ASSETS_TABLE:END --> markers.
render_readme_tables() {
    local repo_root="${1:-.}"
    local ref="${ASSETS_REF:-main}"
    _have python3 || return 0

    python3 - "${repo_root}" "${ref}" <<'PY'
import glob
import json
import os
import sys

repo_root = os.path.abspath(sys.argv[1])
ref = sys.argv[2]
start_marker = "<!-- ASSETS_TABLE:START -->"
end_marker = "<!-- ASSETS_TABLE:END -->"

root_manifest_path = os.path.join(repo_root, "manifest.json")
cdn_templates = {}
if os.path.isfile(root_manifest_path):
    with open(root_manifest_path, "r", encoding="utf-8") as fh:
        cdn_templates = json.load(fh).get("cdn_templates", {})

CDN_COLS = [
    ("testingcf", "testingcf", "CF"),
    ("fastly",    "fastly",    "Fastly"),
    ("jsdelivr",  "jsDelivr",  "CDN"),
    ("raw",       "Raw",       "Raw"),
]

def fmt_size(n):
    if n is None:
        return "-"
    if n >= 1024 * 1024:
        return f"{n / (1024 * 1024):.2f} MiB"
    if n >= 1024:
        return f"{n / 1024:.1f} KiB"
    return f"{n} B"

def cdn_cells(base_path, rel_path, jsdelivr_ok):
    full_path = f"{base_path}/{rel_path}" if base_path else rel_path
    cells = []
    for key, _, label in CDN_COLS:
        tpl = cdn_templates.get(key)
        if not tpl:
            cells.append("-")
            continue
        if key != "raw" and not jsdelivr_ok:
            cells.append("-")
            continue
        url = tpl.format(ref=ref, path=full_path)
        cells.append(f"[{label}]({url})")
    return " | ".join(cells)

def render_manifest_block(data, fallback_name):
    name = data.get("name", fallback_name)
    kind = data.get("kind", "")
    project = data.get("project", "")
    ver = data.get("version", "")
    updated = data.get("updated_at", "")
    base_path = data.get("base_path", "")

    if project:
        name_part = f"[`{name}`](https://github.com/{project})"
        ver_part = f" ([{ver}](https://github.com/{project}/releases/tag/{ver}))" if ver else ""
    else:
        name_part = f"`{name}`"
        ver_part = f" ({ver})" if ver else ""

    header = f"### {name_part}{ver_part}"
    lines = [header]
    if updated:
        lines.extend(["", f"更新于 `{updated}`"])

    cdn_headers = " | ".join(col[1] for col in CDN_COLS)
    cdn_align = " | ".join(":---:" for _ in CDN_COLS)

    if kind == "bin":
        lines.extend([
            "",
            f"| 文件 | 变体 | 归档体积 | 解压后体积 | {cdn_headers} |",
            f"| :--- | :--- | ---: | ---: | {cdn_align} |",
        ])
        for item in data.get("files", []):
            path = item.get("path", "")
            variant = item.get("variant", "")
            upx = item.get("upx")
            variant_label = f"`upx` ({upx})" if (variant == "upx" and upx) else f"`{variant}`"
            arch_sz = fmt_size(item.get("size"))
            inner_sz = fmt_size(item.get("inner_size")) if item.get("format") == "tar.gz" else arch_sz
            links = cdn_cells(base_path, path, item.get("jsdelivr_ok", True))
            lines.append(f"| `{path}` | {variant_label} | {arch_sz} | {inner_sz} | {links} |")
    elif kind == "geo":
        lines.extend([
            "",
            f"| 文件 | 分组 | 上游来源 | 体积 | {cdn_headers} |",
            f"| :--- | :--- | :--- | ---: | {cdn_align} |",
        ])
        for item in data.get("files", []):
            path = item.get("path", "")
            group = item.get("group", "")
            proj = item.get("project", "")
            proj_label = f"[`{proj}`](https://github.com/{proj})" if proj else "-"
            sz = fmt_size(item.get("size"))
            links = cdn_cells(base_path, path, item.get("jsdelivr_ok", True))
            lines.append(f"| `{path}` | `{group}` | {proj_label} | {sz} | {links} |")
    else:
        lines.extend([
            "",
            f"| 文件 | 变体 | 体积 | {cdn_headers} |",
            f"| :--- | :--- | ---: | {cdn_align} |",
        ])
        for item in data.get("files", []):
            path = item.get("path", "")
            variant = item.get("variant", "")
            sz = fmt_size(item.get("size"))
            links = cdn_cells(base_path, path, item.get("jsdelivr_ok", True))
            lines.append(f"| `{path}` | `{variant}` | {sz} | {links} |")
    return "\n".join(lines)

sections = [
    ("bin",      "_暂无已生成的二进制清单，运行更新脚本后会自动同步。_"),
    ("rules",    "_暂无已生成的 Geo 清单，运行更新脚本后会自动同步。_"),
    ("archives", "_暂无已生成的归档清单，运行更新脚本后会自动同步。_"),
]

for sec, empty_msg in sections:
    readme_path = os.path.join(repo_root, sec, "README.md")
    if not os.path.isfile(readme_path):
        continue
    with open(readme_path, "r", encoding="utf-8") as fh:
        content = fh.read()
    if start_marker not in content or end_marker not in content:
        continue

    manifests = sorted(glob.glob(os.path.join(repo_root, sec, "*", "manifest.json")))
    blocks = []
    for mpath in manifests:
        with open(mpath, "r", encoding="utf-8") as fh:
            data = json.load(fh)
        blocks.append(render_manifest_block(data, os.path.basename(os.path.dirname(mpath))))

    body = "\n\n".join(blocks) if blocks else empty_msg
    before, rest = content.split(start_marker, 1)
    _, after = rest.split(end_marker, 1)
    new_content = f"{before}{start_marker}\n{body}\n{end_marker}{after}"
    if new_content != content:
        with open(readme_path, "w", encoding="utf-8") as fh:
            fh.write(new_content)
        print(f"Synced {sec}/README.md", file=sys.stderr)
PY
}

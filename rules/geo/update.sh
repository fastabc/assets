#!/usr/bin/env bash
# Update Geo databases (GeoIP/GeoSite/MMDB) and CIDR/domain lists into rules/geo/.
#
# Usage:
#   ./update.sh                         # default: lite (MetaCubeX geoip-lite + geosite-lite)
#   ./update.sh lite                    # MetaCubeX geoip-lite.dat & geosite-lite.dat
#   ./update.sh meta                    # MetaCubeX full geoip.dat & geosite.dat
#   ./update.sh loyalsoldier            # Loyalsoldier v2ray-rules-dat geoip.dat & geosite.dat
#   ./update.sh mmdb                    # P3TERX GeoLite2-Country.mmdb & GeoLite2-ASN.mmdb
#   ./update.sh lists                   # chnroutes2, chn-cidr-list, china_ip_list, dnsmasq-china-list
#   ./update.sh lite mmdb lists         # combine multiple groups
#   ./update.sh all                     # update all groups

set -euo pipefail
cd "$(dirname "$0")"

# shellcheck source=../../scripts/tools/gh_release_lib.sh
. ../../scripts/tools/gh_release_lib.sh

: "${CDN_CF:=https://testingcf.jsdelivr.net/gh}"
: "${CDN_FASTLY:=https://fastly.jsdelivr.net/gh}"
: "${GH_RAW:=https://raw.githubusercontent.com}"
: "${GH_BASE:=https://github.com}"

verify_geo_dat() { verify_min_size 10240 "$1"; }
verify_mmdb()    { verify_min_size 10240 "$1"; }
verify_list()    { verify_min_size 1024 "$1"; }

# fetch_gh_branch <dest> <verify_fn> <owner/repo> <branch> <path>
fetch_gh_branch() {
    local dest="$1" verify_fn="$2" repo="$3" branch="$4" path="$5"
    download_url "${dest}" "${verify_fn}" \
        "${CDN_CF}/${repo}@${branch}/${path}" \
        "${CDN_FASTLY}/${repo}@${branch}/${path}" \
        "${GH_RAW}/${repo}/${branch}/${path}"
}

# fetch_gh_release_or_branch <dest> <verify_fn> <owner/repo> <branch> <file> <release_path>
fetch_gh_release_or_branch() {
    local dest="$1" verify_fn="$2" repo="$3" branch="$4" file="$5" rel_path="$6"
    download_url "${dest}" "${verify_fn}" \
        "${CDN_CF}/${repo}@${branch}/${file}" \
        "${CDN_FASTLY}/${repo}@${branch}/${file}" \
        "${GH_BASE}/${repo}/releases/${rel_path}/${file}"
}

update_meta_lite() {
    _log "=== Updating MetaCubeX Geo Lite ==="
    fetch_gh_release_or_branch "meta/geoip-lite.dat" verify_geo_dat \
        "MetaCubeX/meta-rules-dat" "release" "geoip-lite.dat" "download/latest"
    fetch_gh_release_or_branch "meta/geosite-lite.dat" verify_geo_dat \
        "MetaCubeX/meta-rules-dat" "release" "geosite-lite.dat" "download/latest"
}

update_meta_full() {
    _log "=== Updating MetaCubeX Geo Full ==="
    fetch_gh_release_or_branch "meta/geoip.dat" verify_geo_dat \
        "MetaCubeX/meta-rules-dat" "release" "geoip.dat" "download/latest"
    fetch_gh_release_or_branch "meta/geosite.dat" verify_geo_dat \
        "MetaCubeX/meta-rules-dat" "release" "geosite.dat" "download/latest"
}

update_loyalsoldier() {
    _log "=== Updating Loyalsoldier v2ray-rules-dat ==="
    fetch_gh_release_or_branch "loyalsoldier/geoip.dat" verify_geo_dat \
        "Loyalsoldier/v2ray-rules-dat" "release" "geoip.dat" "latest/download"
    fetch_gh_release_or_branch "loyalsoldier/geosite.dat" verify_geo_dat \
        "Loyalsoldier/v2ray-rules-dat" "release" "geosite.dat" "latest/download"
}

update_mmdb() {
    _log "=== Updating P3TERX GeoLite.mmdb ==="
    fetch_gh_release_or_branch "mmdb/GeoLite2-Country.mmdb" verify_mmdb \
        "P3TERX/GeoLite.mmdb" "download" "GeoLite2-Country.mmdb" "latest/download"
    fetch_gh_release_or_branch "mmdb/GeoLite2-ASN.mmdb" verify_mmdb \
        "P3TERX/GeoLite.mmdb" "download" "GeoLite2-ASN.mmdb" "latest/download"
}

update_lists() {
    _log "=== Updating CIDR & Domain Lists ==="
    fetch_gh_branch "lists/chnroutes.txt" verify_list \
        "misakaio/chnroutes2" "master" "chnroutes.txt"
    fetch_gh_branch "lists/chn-cidr-ipv4.yaml" verify_list \
        "fernvenue/chn-cidr-list" "master" "ipv4.yaml"
    fetch_gh_branch "lists/chn-cidr-ipv6.yaml" verify_list \
        "fernvenue/chn-cidr-list" "master" "ipv6.yaml"
    fetch_gh_branch "lists/china_ip_list.txt" verify_list \
        "17mon/china_ip_list" "master" "china_ip_list.txt"
    fetch_gh_branch "lists/accelerated-domains.china.conf" verify_list \
        "felixonmars/dnsmasq-china-list" "master" "accelerated-domains.china.conf"
}

checksum_geo_files() {
    local files=()
    local f
    while IFS= read -r f; do
        [ -n "${f}" ] && files+=("${f#./}")
    done < <(find . -mindepth 2 -maxdepth 2 -type f \( -name '*.dat' -o -name '*.mmdb' -o -name '*.txt' -o -name '*.yaml' -o -name '*.conf' \) | sort)
    if [ "${#files[@]}" -gt 0 ]; then
        write_checksums "${files[@]}"
        write_geo_manifest_json "rules/geo" "${files[@]}"
        write_root_manifest_json "$(cd ../.. && pwd)"
    fi
}

main() {
    local targets=("$@")
    if [ "${#targets[@]}" -eq 0 ]; then
        targets=("lite")
    fi

    local t
    for t in "${targets[@]}"; do
        case "${t}" in
            lite)         update_meta_lite ;;
            meta)         update_meta_full ;;
            loyalsoldier) update_loyalsoldier ;;
            mmdb)         update_mmdb ;;
            lists)        update_lists ;;
            all)
                update_meta_lite
                update_meta_full
                update_loyalsoldier
                update_mmdb
                update_lists
                ;;
            *)
                _die "Unknown geo group '${t}' (supported: lite, meta, loyalsoldier, mmdb, lists, all)"
                ;;
        esac
    done

    checksum_geo_files
    write_updated_timestamp
}

main "$@"

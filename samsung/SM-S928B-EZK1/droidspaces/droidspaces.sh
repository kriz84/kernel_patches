#!/usr/bin/env bash
# Samsung SM-S928B EZK1, Android 14 GKI 6.1.162
set -euo pipefail

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
kabi="$here/../../../common/droidspaces/fix_sysvipc_kabi_6_7_8.patch"
config="$here/0001-enable-droidspaces-gki.patch"

usage() {
    echo "Usage: $0 {check|apply} SAMSUNG_ROOT" >&2
    echo "       $0 verify-config FILE.config" >&2
    echo "       $0 verify-image SAMSUNG_ROOT Image" >&2
    exit 2
}

verify_config() {
    local option failed=0
    for option in SYSVIPC POSIX_MQUEUE NAMESPACES PID_NS IPC_NS USER_NS UTS_NS NET_NS \
                  DEVTMPFS CGROUPS EXT4_FS BLK_DEV_LOOP VETH BRIDGE NETFILTER \
                  NF_CONNTRACK NF_NAT IP_NF_IPTABLES IP_NF_FILTER IP_NF_NAT \
                  IP_NF_TARGET_MASQUERADE NETFILTER_XT_MATCH_ADDRTYPE; do
        if ! grep -Fxq "CONFIG_$option=y" <<< "$1"; then
            echo "Droidspaces requires CONFIG_$option=y in the final kernel" >&2
            failed=1
        fi
    done
    if (( failed )); then exit 1; fi
    echo "Droidspaces config OK (unprivileged, IPv4 NAT, ext4 image)"
}

patch_tree() {
    local tree=$1
    shift
    local args=(-d "$tree" -p1 --batch --forward --fuzz=0 --no-backup-if-mismatch)
    patch "${args[@]}" "$@" < "$kabi"
    patch "${args[@]}" "$@" < "$config"
}

case "${1:-}" in
    check|apply)
        [[ $# == 2 ]] || usage
        trees=("$2/kernel_platform/common" "$2/kernel_platform/msm-kernel")
        # Check both copies before touching either kernel or its module headers.
        for tree in "${trees[@]}"; do
            echo "Checking $tree"
            if ! grep -Fxq 'VERSION = 6' "$tree/Makefile" ||
               ! grep -Fxq 'PATCHLEVEL = 1' "$tree/Makefile" ||
               ! grep -Fxq 'SUBLEVEL = 162' "$tree/Makefile"; then
                echo "Expected the Samsung EZK1 6.1.162 source layout" >&2
                exit 1
            fi
            patch_tree "$tree" --dry-run
        done
        if [[ $1 == apply ]]; then
            for tree in "${trees[@]}"; do
                patch_tree "$tree"
            done
        fi
        ;;
    verify-config)
        [[ $# == 2 ]] || usage
        cfg=$(< "$2")
        verify_config "$cfg"
        ;;
    verify-image)
        [[ $# == 3 ]] || usage
        cfg=$("$2/kernel_platform/common/scripts/extract-ikconfig" "$3")
        verify_config "$cfg"
        ;;
    *) usage ;;
esac

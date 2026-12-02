#!/usr/bin/env bash
set -eu
scripts="$(cd "$(dirname "$0")" && pwd -P)"
gds="${1:?Pass the filled Rakshak GDS}"
cdl="${2:?Pass the exported Rakshak schematic CDL}"
output="${3:?Pass a fresh directory for LVS evidence}"
top="${4:-rakshak_chip}"
case "$top" in
    rakshak_chip|rakshak_bench) ;;
    *) echo "Unsupported LVS top $top" >&2; exit 2 ;;
esac
gds_dir="$(cd "$(dirname "$gds")" && pwd -P)"
cdl_dir="$(cd "$(dirname "$cdl")" && pwd -P)"
pdk="$(cd "${G5_PDK_ROOT:?Set G5_PDK_ROOT to the staged Ciel PDK root}" && pwd -P)"
test -s "$gds"
test -s "$cdl"
test "$(cat "$pdk/ciel/ihp-sg13/current")" = 89d42ee6d2fd9b50b86a1aada6fee6673c3e6008
mkdir "$output"
output="$(cd "$output" && pwd -P)"
image='ghcr.io/librelane/librelane@sha256:32244c826f512166840284332874bd9c26e5fd780b11cf23076c5dae8e2c3e04'
docker run --rm --platform linux/arm64 --cpus 1 --memory 3500m --memory-swap 4524m \
    --mount "type=bind,source=$pdk,target=/pdk,readonly" \
    --mount "type=bind,source=$gds_dir,target=/gds,readonly" \
    --mount "type=bind,source=$cdl_dir,target=/cdl,readonly" \
    --mount "type=bind,source=$scripts,target=/scripts,readonly" \
    --mount "type=bind,source=$output,target=/out" "$image" \
    bash -c '
        set -eu
        deck=/pdk/ihp-sg13g2/libs.tech/klayout/tech/lvs/sg13g2.lvs
        sha256sum "/gds/$1" "/cdl/$2" "$deck"
        klayout -b -zz -r "$deck" -rd "input=/gds/$1" -rd "schematic=/cdl/$2" \
            -rd "topcell=$3" -rd run_mode=deep -rd net_only=false \
            -rd disable_tap_extraction=false -rd report=/out/mask.lvsdb \
            -rd log=/out/deck.log -rd target_netlist=/out/rakshak_chip_extracted.cir
        test -s /out/mask.lvsdb
        python3 /scripts/summarize-lvs.py /out/mask.lvsdb --require-top "$3" > /out/circuits.csv
        grep -F "INFO : Congratulations! Netlists match." /out/deck.log
    ' bash "$(basename "$gds")" "$(basename "$cdl")" "$top"

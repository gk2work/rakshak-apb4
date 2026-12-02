#!/usr/bin/env bash
set -eu
root="$(cd "$(dirname "$0")/../.." && pwd -P)"
pdk="$(cd "${G5_PDK_ROOT:?Set G5_PDK_ROOT to the staged Ciel PDK root}" && pwd -P)"
test "$(cat "$pdk/ciel/ihp-sg13/current")" = 89d42ee6d2fd9b50b86a1aada6fee6673c3e6008
mkdir -p "$root/build/g5"
image='ghcr.io/librelane/librelane@sha256:32244c826f512166840284332874bd9c26e5fd780b11cf23076c5dae8e2c3e04'
docker run --rm --platform linux/arm64 --cpus 1 --memory 1500m \
    --mount "type=bind,source=$pdk,target=/pdk,readonly" \
    --mount "type=bind,source=$root/physical/g5,target=/fixture,readonly" \
    --mount "type=bind,source=$root/build/g5,target=/work" "$image" bash -c '
        set -eu
        python3 /fixture/stage-lvs-leaves.py
        cd /work/pdk-lvs-leaves
        for cell in sg13g2_inv_1 sg13g2_DCNDiode sg13g2_DCPDiode; do
            status=0
            klayout -b -zz -r /pdk/ihp-sg13g2/libs.tech/klayout/tech/lvs/sg13g2.lvs \
                -rd "input=$cell.gds" -rd "topcell=$cell" -rd run_mode=deep \
                -rd net_only=false -rd disable_tap_extraction=false \
                -rd "schematic=$cell.cir" -rd "report=$cell.lvsdb" \
                -rd "log=$cell.deck.log" -rd "target_netlist=$cell.extracted.cir" \
                > "$cell.stdout.log" 2>&1 || status=$?
            printf "%s\n" "$status" > "$cell.exit"
            printf "%s tool exit %s\n" "$cell" "$status"
            tail -8 "$cell.stdout.log"
        done
    '

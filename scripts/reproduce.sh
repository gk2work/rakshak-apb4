#!/usr/bin/env bash
# Re-run digital verification and physical checks on the archived final mask.
set -euo pipefail
cd "$(dirname "$0")/.."
run="${G6_RUN_DIR:-build/g6/replay}"
: "${G5_PDK_ROOT:?Set G5_PDK_ROOT to the pinned Ciel staging directory}"
: "${G5_AMS_TEMPLATE:?Set G5_AMS_TEMPLATE to the JKU helper checkout}"
test "$(cat "$G5_PDK_ROOT/ciel/ihp-sg13/current")" = 89d42ee6d2fd9b50b86a1aada6fee6673c3e6008
git -C "$G5_AMS_TEMPLATE" cat-file -e 'd85f5a09d9d1c93fca8788373433848cca4e6d81:scripts/lvs_top.py'
mkdir -p "$(dirname "$run")"
mkdir "$run"
printf 'Source revision: '
git rev-parse HEAD
for gate in g3 g4 g5; do
    (cd "results/$gate" && shasum -a 256 -c SHA256SUMS)
done
make g4-check
physical/g5/check-context-lvs.sh "$run/device" magic
physical/g5/check-context-mutations.sh "$run/device" "$run/mutations"
physical/g5/check-mask-connectivity.sh "$run/metal"
physical/g5/check-drc.sh "$run/device/layout/rakshak_chip.gds"
printf '%s\n' 'PASS: digital verification, archived-mask device LVS, negative controls, metal connectivity and main DRC.'

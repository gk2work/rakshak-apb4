#!/usr/bin/env bash
set -eu
root="$(cd "$(dirname "$0")/../.." && pwd -P)"
pdk="$(cd "${G5_PDK_ROOT:?Set the pinned Ciel PDK root}" && pwd -P)"
test "$(cat "$pdk/ciel/ihp-sg13/current")" = 89d42ee6d2fd9b50b86a1aada6fee6673c3e6008
template="$(cd "${G5_AMS_TEMPLATE:?Set the checkout with the pinned JKU LVS helper}" && pwd -P)"
revision=d85f5a09d9d1c93fca8788373433848cca4e6d81
output="${1:?Pass a fresh output directory}"
engine="${2:?Pass klayout, klayout-taps or magic}"
case "$engine" in
    klayout|klayout-taps|magic) ;;
    *) exit 2 ;;
esac
plant="${3:-}"
mkdir -p "$(dirname "$output")"
mkdir "$output"
output="$(cd "$output" && pwd -P)"
mkdir -p "$output"/{layout,flow/lvs,scripts,netlist/schematic}
git -C "$template" show "$revision:scripts/lvs_top.py" > "$output/scripts/lvs_top.py"
cp "$root/physical/g5/context-lvs.yaml" "$output/flow/lvs/config.yaml"
cp "$root/results/g5/chip/rakshak_chip.pnl.v" "$output/netlist/"
cp "$root/results/g5/chip/rakshak_chip.gds.gz" "$output/layout/"
gzip -dc "$output/layout/rakshak_chip.gds.gz" > "$output/layout/rakshak_chip.gds"
(cd "$output/layout" && shasum -a 256 -c "$root/results/g5/chip/GDS-SHA256")
shasum -a 256 "$output/scripts/lvs_top.py" "$output/flow/lvs/config.yaml"
image='ghcr.io/librelane/librelane@sha256:32244c826f512166840284332874bd9c26e5fd780b11cf23076c5dae8e2c3e04'
docker run --rm -i --platform linux/arm64 --cpus 1 --memory 3200m \
    -e PDK_ROOT=/pdk -e PDK=ihp-sg13g2 \
    --mount "type=bind,source=$pdk,target=/pdk,readonly" \
    --mount "type=bind,source=$root/physical/g5,target=/scripts,readonly" \
    --mount "type=bind,source=$output,target=/work" "$image" bash -s -- "$engine" "$plant" <<'CONTAINER'
set -eu
cd /work
engine="$1"
mode="$engine"
taps_disabled=true
builder=scripts/lvs_top.py
if [ "$mode" = klayout-taps ]; then
    engine=klayout
    taps_disabled=false
    builder=/scripts/context-lvs-keep-taps.py
fi
case "$engine" in
    magic) ref=/work/netlist/schematic/rakshak_chip_magic.spice ;;
    klayout) ref=/work/netlist/schematic/rakshak_chip_klayout.cdl ;;
esac
plant=()
if [ -n "$2" ]; then
    plant=(--plant "$2")
fi
python3 "$builder" netlist --top rakshak_chip --cell rakshak_chip \
    --engine "$engine" -o "$ref" "${plant[@]}"
if [ "$engine" = magic ]; then
    python3 scripts/lvs_top.py magic --top rakshak_chip --cell rakshak_chip \
        --ref "$ref" --work /work/magic
else
    mkdir /work/klayout
    klayout -b -zz -r /pdk/ihp-sg13g2/libs.tech/klayout/tech/lvs/sg13g2.lvs \
        -rd input=/work/layout/rakshak_chip.gds -rd topcell=rakshak_chip \
        -rd "schematic=$ref" -rd run_mode=deep -rd net_only=false \
        -rd "disable_tap_extraction=$taps_disabled" -rd report=/work/klayout/rakshak_chip.lvsdb \
        -rd log=/work/klayout/deck.log -rd target_netlist=/work/klayout/extracted.cir
    python3 /scripts/summarize-lvs.py /work/klayout/rakshak_chip.lvsdb > /work/klayout/circuits.csv
    if [ "$mode" = klayout-taps ]; then
        python3 /scripts/summarize-lvs.py /work/klayout/rakshak_chip.lvsdb --require-top rakshak_chip > /dev/null
        grep -F "INFO : Congratulations! Netlists match." /work/klayout/deck.log
    else
        python3 scripts/lvs_top.py check --engine klayout --top rakshak_chip \
            --cell rakshak_chip --work /work/klayout
    fi
fi
CONTAINER

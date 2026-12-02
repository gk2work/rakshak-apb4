#!/usr/bin/env bash
set -eu
root="$(cd "$(dirname "$0")/../.." && pwd -P)"
work="$root/build/g5"
tag="${1:?Pass the completed chip run tag}"
m3="${2:?Pass the M3 removal percentage}"
m4="${3:?Pass the M4 removal percentage}"
m5="${4:?Pass the M5 removal percentage}"
output="$work/$tag-fill-$m3-$m4-$m5"
image='ghcr.io/librelane/librelane@sha256:32244c826f512166840284332874bd9c26e5fd780b11cf23076c5dae8e2c3e04'
seal=("$work/runs/$tag/"*-klayout-sealring/rakshak_chip.gds)
fill=("$work/runs/$tag/"*-magic-filler/rakshak_chip_fill.gds)
test "${#seal[@]}" -eq 1
test "${#fill[@]}" -eq 1
test -s "${seal[0]}"
test -s "${fill[0]}"
mkdir -p "$output"
docker run --rm --platform linux/arm64 --cpus 1 --memory 2500m \
    --mount "type=bind,source=$root/physical/g5,target=/fixture,readonly" \
    --mount "type=bind,source=$work,target=/work" "$image" bash -c '
        set -eu
        insert=$(python3 -c "from pathlib import Path; import librelane; print(Path(librelane.__file__).parent / \"scripts/klayout/insert_cell.py\")")
        klayout -b -zz -r /fixture/thin-fill.py -rd input_file="$1" \
            -rd output_file="$3/fill.gds" -rd m3="$4" -rd m4="$5" -rd m5="$6"
        klayout -b -zz -r "$insert" -rd input="$2" \
            -rd insert="$3/fill.gds" -rd output="$3/rakshak_chip.gds"
        sha256sum "$1" "$2" "$3/fill.gds" "$3/rakshak_chip.gds"
    ' bash "/work/${fill[0]#"$work/"}" "/work/${seal[0]#"$work/"}" "/work/${output#"$work/"}" "$m3" "$m4" "$m5"

seal_state="${seal[0]%/*}/state_out.json"
G5_RUN_TAG="$tag-density-$m3-$m4-$m5" "$root/physical/g5/run.sh" chip \
    --with-initial-state "/work/${seal_state#"$work/"}" \
    --initial-state-element-override "gds=/work/${output#"$work/"}/rakshak_chip.gds" \
    --from KLayout.Density --to Checker.KLayoutDensity --hide-progress-bar

#!/usr/bin/env bash
set -eu
root="$(cd "$(dirname "$0")/../.." && pwd -P)"
pdk="$(cd "${G5_PDK_ROOT:?Set the pinned Ciel PDK root}" && pwd -P)"
test "$(cat "$pdk/ciel/ihp-sg13/current")" = 89d42ee6d2fd9b50b86a1aada6fee6673c3e6008
output="${1:?Pass a fresh output directory}"
mode="${2:-all}"
hierarchy="${3:-deep}"
case "$hierarchy" in
    deep|flat) ;;
    *) exit 2 ;;
esac
case "$mode" in
    all|cells|chip) ;;
    *) exit 2 ;;
esac
mkdir -p "$(dirname "$output")"
mkdir "$output"
output="$(cd "$output" && pwd -P)"
gzip -dc "$root/results/g5/chip/rakshak_chip.gds.gz" > "$output/chip.gds"
(cd "$output" && shasum -a 256 -c <(sed 's/rakshak_chip.gds/chip.gds/' "$root/results/g5/chip/GDS-SHA256"))
python3 "$root/physical/g5/export-schematic.py" "$root/results/g5/chip/rakshak_chip.pnl.v" "$output/chip-stock.cdl"
image='ghcr.io/librelane/librelane@sha256:32244c826f512166840284332874bd9c26e5fd780b11cf23076c5dae8e2c3e04'
docker run --rm -i --platform linux/arm64 --cpus 1 --memory 3500m --memory-swap 4524m \
    --mount "type=bind,source=$pdk,target=/pdk,readonly" \
    --mount "type=bind,source=$root/physical/g5,target=/scripts,readonly" \
    --mount "type=bind,source=$output,target=/work" "$image" bash -s -- "$mode" "$hierarchy" <<'CONTAINER'
set -eu
cd /work
hierarchy="$2"
deck=/pdk/ihp-sg13g2/libs.tech/klayout/tech/lvs/sg13g2.lvs
sha256sum "$deck" chip.gds chip-stock.cdl
python3 /scripts/lvs-io-reference-trial.py
printf 'cell,reference,tool_exit,verdict\n' > verdicts.csv
run_case() {
    local cell="$1" reference="$2" layout="$3" run="$4" exit_code=0 verdict
    mkdir "$run"
    klayout -b -zz -r "$deck" -rd "input=/work/$layout" -rd "topcell=$cell" \
        -rd "run_mode=$hierarchy" -rd net_only=false -rd disable_tap_extraction=false \
        -rd "schematic=/work/$cell/$reference.cdl" -rd "report=/work/$run/mask.lvsdb" \
        -rd "log=/work/$run/deck.log" -rd "target_netlist=/work/$run/extracted.cir" \
        > "$run/tool.log" 2>&1 || exit_code=$?
    if [ "$exit_code" -eq 0 ] && [ -s "$run/mask.lvsdb" ]; then
        if grep -Fq 'INFO : Congratulations! Netlists match.' "$run/deck.log"; then
            verdict=MATCH
        elif grep -Fq "ERROR : Netlists don't match" "$run/deck.log"; then
            verdict=MISMATCH
        else
            verdict=ERROR
        fi
        python3 /scripts/summarize-lvs.py "$run/mask.lvsdb" > "$run/circuits.csv"
    else
        verdict=ERROR
    fi
    printf '%s,%s,%s,%s\n' "$cell" "$reference" "$exit_code" "$verdict" | tee -a verdicts.csv
    test "$verdict" != ERROR
}
if [ "$1" != chip ]; then
    while IFS= read -r cell; do
        for ref in stock normalized; do
            run_case "$cell" "$ref" "$cell/layout.gds" "$cell/$ref"
        done
    done < cells.txt
fi
if [ "$1" != cells ]; then
    run_case rakshak_chip normalized chip.gds rakshak_chip/normalized
fi
CONTAINER

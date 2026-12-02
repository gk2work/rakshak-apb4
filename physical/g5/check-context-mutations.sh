#!/usr/bin/env bash
set -eu
pdk="$(cd "${G5_PDK_ROOT:?Set the pinned Ciel PDK root}" && pwd -P)"
test "$(cat "$pdk/ciel/ihp-sg13/current")" = 89d42ee6d2fd9b50b86a1aada6fee6673c3e6008
baseline="$(cd "${1:?Pass a completed contextual Magic run directory}" && pwd -P)"
output="${2:?Pass a fresh output directory}"
mkdir "$output"
output="$(cd "$output" && pwd -P)"
image='ghcr.io/librelane/librelane@sha256:32244c826f512166840284332874bd9c26e5fd780b11cf23076c5dae8e2c3e04'
docker run --rm -i --platform linux/arm64 --cpus 1 --memory 1800m \
    -e PDK_ROOT=/pdk -e PDK=ihp-sg13g2 -e MAGIC_EXT_USE_GDS=1 \
    --mount "type=bind,source=$pdk,target=/pdk,readonly" \
    --mount "type=bind,source=$baseline,target=/work,readonly" \
    --mount "type=bind,source=$output,target=/controls" "$image" bash -s <<'CONTAINER'
set -eu
cd /work
mask=magic/rakshak_chip.ext.spc
setup=magic/netgen_setup_rakshak_chip.tcl
test -s "$mask"
test -s "$setup"
grep -Fxq 'top-level LVS of rakshak_chip, magic: PASS' magic/rakshak_chip.lvs.summary
sha256sum "$mask" "$setup"
run_control() {
    local name="$1" plant="$2" result=0 work
    work="/controls/$name"
    mkdir "$work"
    python3 scripts/lvs_top.py netlist --top rakshak_chip --cell rakshak_chip --engine magic \
        --plant "$plant" -o "$work/reference.spice"
    netgen -batch lvs "$mask rakshak_chip" "$work/reference.spice rakshak_chip" \
        "$setup" "$work/rakshak_chip.lvs.out" > "$work/netgen.log" 2>&1
    python3 scripts/lvs_top.py check --engine magic --top rakshak_chip --cell rakshak_chip \
        --work "$work" || result=$?
    grep -Fx 'Final result: Netlists do not match.' "$work/rakshak_chip.lvs.out"
    test "$result" -eq 1
    printf 'Confirmed %s mismatch and exit %s\n' "$name" "$result"
}
run_control flip-flop 'rakshak_chip/_2450_:D,RESET_B'
run_control bidirectional-pad 'rakshak_chip/data[0].pad:c2p,p2c'
CONTAINER

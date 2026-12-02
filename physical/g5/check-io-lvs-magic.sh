#!/usr/bin/env bash
set -eu
pdk="$(cd "${G5_PDK_ROOT:?Set the pinned Ciel PDK root}" && pwd -P)"
test "$(cat "$pdk/ciel/ihp-sg13/current")" = 89d42ee6d2fd9b50b86a1aada6fee6673c3e6008
staged="$(cd "${1:?Pass a completed I/O reference trial directory}" && pwd -P)"
output="${2:?Pass a fresh output directory}"
mkdir "$output"
output="$(cd "$output" && pwd -P)"
image='ghcr.io/librelane/librelane@sha256:32244c826f512166840284332874bd9c26e5fd780b11cf23076c5dae8e2c3e04'
docker run --rm -i --platform linux/arm64 --cpus 1 --memory 1800m \
    --mount "type=bind,source=$pdk,target=/pdk,readonly" \
    --mount "type=bind,source=$staged,target=/staged,readonly" \
    --mount "type=bind,source=$output,target=/work" "$image" bash -s <<'CONTAINER'
set -eu
pdk=/pdk/ihp-sg13g2
printf 'cell,netgen_exit,verdict\n' > /work/verdicts.csv
while IFS= read -r cell; do
    mkdir "/work/$cell"
    cd "/work/$cell"
    magic -dnull -noconsole -rcfile "$pdk/libs.tech/magic/ihp-sg13g2.magicrc" > magic.log 2>&1 <<MAGIC
gds readonly true
gds read /staged/$cell/layout.gds
load $cell
extract all
ext2spice lvs
ext2spice -o extracted.spice $cell
quit -noprompt
MAGIC
    test -s extracted.spice
    library=sg13g2_io
    if [ "$cell" = sg13g2_inv_1 ]; then
        library=sg13g2_stdcell
    fi
    spi="$pdk/libs.ref/$library/spice/$library.spice"
    code=0
    netgen -batch lvs "extracted.spice $cell" "$spi $cell" \
        "$pdk/libs.tech/netgen/ihp-sg13g2_setup.tcl" compare.rpt > netgen.log 2>&1 || code=$?
    test -s compare.rpt
    if grep -Fq 'Final result: Circuits match uniquely.' compare.rpt; then
        verdict=MATCH
    elif grep -Fq 'Final result:' compare.rpt; then
        verdict=MISMATCH
    else
        verdict=ERROR
    fi
    printf '%s,%s,%s\n' "$cell" "$code" "$verdict" | tee -a /work/verdicts.csv
    test "$verdict" != ERROR
done < /staged/cells.txt
CONTAINER

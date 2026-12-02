#!/usr/bin/env bash
set -eu
root="$(cd "$(dirname "$0")/../.." && pwd -P)"
pdk="$(cd "${G5_PDK_ROOT:?Set the pinned Ciel PDK root}" && pwd -P)"
test "$(cat "$pdk/ciel/ihp-sg13/current")" = 89d42ee6d2fd9b50b86a1aada6fee6673c3e6008
output="${1:?Pass a fresh output directory}"
mkdir -p "$(dirname "$output")"
mkdir "$output"
output="$(cd "$output" && pwd -P)"
gzip -dc "$root/results/g5/chip/rakshak_chip.gds.gz" > "$output/rakshak_chip.gds"
gzip -dc "$root/results/g5/mask-connectivity/rakshak_chip.odb.gz" > "$output/rakshak_chip.odb"
(cd "$output" && shasum -a 256 -c "$root/results/g5/chip/GDS-SHA256")
(cd "$output" && shasum -a 256 -c "$root/results/g5/mask-connectivity/ODB-SHA256")
image='ghcr.io/librelane/librelane@sha256:32244c826f512166840284332874bd9c26e5fd780b11cf23076c5dae8e2c3e04'
docker run --rm -i --platform linux/arm64 --cpus 2 --memory 3200m \
    --mount "type=bind,source=$pdk,target=/pdk,readonly" \
    --mount "type=bind,source=$root/physical/g5,target=/scripts,readonly" \
    --mount "type=bind,source=$output,target=/work" "$image" bash -s <<'CONTAINER'
set -eu
cd /work
library=/pdk/ihp-sg13g2/libs.ref/sg13g2_io/gds/sg13g2_io.gds
python3 /scripts/compare-io-geometry.py rakshak_chip.gds "$library" > io-geometry.csv
openroad -exit -python /scripts/export-mask-probes.py
baseline_exit=0
python3 /scripts/compare-mask-probes.py rakshak_chip.gds probes.json baseline.csv || baseline_exit=$?
for control in open short ground-short; do
    control_exit=0
    python3 /scripts/compare-mask-probes.py rakshak_chip.gds probes.json "$control.csv" \
        --control "$control" > "$control.log" 2>&1 || control_exit=$?
    cat "$control.log"
    printf '%s control exit %s\n' "$control" "$control_exit"
    test "$control_exit" -eq 1
    grep -Fqx "Confirmed the intended $control control" "$control.log"
done
exit "$baseline_exit"
CONTAINER

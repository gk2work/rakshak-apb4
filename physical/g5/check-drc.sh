#!/usr/bin/env bash
set -eu
root="$(cd "$(dirname "$0")/../.." && pwd -P)"
pdk="$(cd "${G5_PDK_ROOT:?Set G5_PDK_ROOT to the staged Ciel PDK root}" && pwd -P)"
stream="${1:?Pass the final filled Rakshak GDS}"
input="$(cd "$(dirname "$stream")" && pwd -P)"
test -s "$stream"
test "$(cat "$pdk/ciel/ihp-sg13/current")" = 89d42ee6d2fd9b50b86a1aada6fee6673c3e6008
image='ghcr.io/librelane/librelane@sha256:32244c826f512166840284332874bd9c26e5fd780b11cf23076c5dae8e2c3e04'
reports="$root/build/g5/gds-checks"
mkdir -p "$reports"
docker run --rm --platform linux/arm64 --cpus 1 --memory 3500m --memory-swap 4524m \
    --mount "type=bind,source=$pdk,target=/pdk,readonly" \
    --mount "type=bind,source=$input,target=/stream,readonly" \
    --mount "type=bind,source=$reports,target=/reports" \
    "$image" bash -c '
        set -eu
        gds="/stream/$1"
        deck=/pdk/ihp-sg13g2/libs.tech/klayout/tech/drc/ihp-sg13g2.drc
        sha256sum "$gds" "$deck"
        rm -f /reports/drc.klayout.lyrdb
        klayout -b -zz -r "$deck" -rd input="$gds" -rd topcell=rakshak_chip \
            -rd report=/reports/drc.klayout.lyrdb -rd threads=1 -rd no_recommended=true -rd run_mode=deep
        python3 -c "import sys, xml.etree.ElementTree as ET; n = len(ET.parse(sys.argv[1]).findall(\"./items/item\")); print(f\"DRC markers: {n}\"); sys.exit(2 if n else 0)" /reports/drc.klayout.lyrdb
    ' bash "$(basename "$stream")"

#!/usr/bin/env bash
set -eu
root="$(cd "$(dirname "$0")/../.." && pwd -P)"
output="${1:?Pass an output directory}"
mkdir -p "$output"
output="$(cd "$output" && pwd -P)"
image='ghcr.io/librelane/librelane@sha256:32244c826f512166840284332874bd9c26e5fd780b11cf23076c5dae8e2c3e04'
docker run --rm --platform linux/arm64 --cpus 1 --memory 3500m --memory-swap 4524m \
    -v "$root/physical/g5:/scripts:ro" -v "$root/results/g5/chip:/inputs:ro" \
    -v "$output:/out" "$image" bash -c '
      set -eu
      python3 /scripts/summarize-lvs.py /inputs/mask-klayout-cdl.lvsdb.gz > /out/mask-lvs-circuits.csv
      python3 /scripts/test-pad-metal.py /tmp/fixtures
      {
        klayout -b -zz -r /scripts/check-pad-metal.lvs -rd input=/tmp/fixtures/distinct.gds
        rc=0
        klayout -b -zz -r /scripts/check-pad-metal.lvs -rd input=/tmp/fixtures/ground-short.gds || rc=$?
        test "$rc" -ne 0
        printf "Cross-layer short control exit %s\n" "$rc"
      } > /out/pad-metal-controls.log 2>&1
      grep -Fq "External metal short found" /out/pad-metal-controls.log
      grep -Eq "Merged external-label groups: .*VSS.*IOVSS|Merged external-label groups: .*IOVSS.*VSS" /out/pad-metal-controls.log
      cd /tmp
      gzip -dc /inputs/rakshak_chip.gds.gz > rakshak_chip.gds
      {
        sha256sum -c /inputs/GDS-SHA256
        klayout -b -zz -r /scripts/check-pad-metal.lvs -rd input=/tmp/rakshak_chip.gds
      } > /out/pad-metal.log 2>&1
    '

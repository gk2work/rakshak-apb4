#!/usr/bin/env bash
set -eu
root="$(cd "$(dirname "$0")/../.." && pwd -P)"
pdk="$(cd "${G5_PDK_ROOT:?Set G5_PDK_ROOT to the staged Ciel PDK root}" && pwd -P)"
test "$(cat "$pdk/ciel/ihp-sg13/current")" = 89d42ee6d2fd9b50b86a1aada6fee6673c3e6008
image='ghcr.io/librelane/librelane@sha256:32244c826f512166840284332874bd9c26e5fd780b11cf23076c5dae8e2c3e04'
docker run --rm --platform linux/arm64 --cpus 1 --memory 1500m \
    --mount "type=bind,source=$pdk,target=/pdk,readonly" \
    --mount "type=bind,source=$root/physical/g5,target=/fixture,readonly" \
    --mount "type=bind,source=$root/build/g5,target=/work,readonly" \
    "$image" bash -c '
      set -eu
      for variant in baseline uniform tmr split compact; do
        readarray -t paths < <(python3 -c "import json, pathlib, sys; f, = pathlib.Path(sys.argv[1]).glob(\"*-openroad-stapostpnr/state_out.json\"); s = json.loads(f.read_text()); print(s[\"odb\"], s[\"sdc\"], s[\"spef\"][\"nom_*\"], sep=\"\n\")" "/work/runs/core-$variant")
        test "${#paths[@]}" -eq 3
        printf "\nVariant %s\n" "$variant"
        G5_READ_ODB="${paths[0]}" G5_READ_SDC="${paths[1]}" G5_READ_SPEF="${paths[2]}" \
            openroad -exit -no_init /fixture/read-paths.tcl
      done
    '

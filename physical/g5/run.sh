#!/usr/bin/env bash
set -eu
root="$(cd "$(dirname "$0")/../.." && pwd -P)"
pdk="$(cd "${G5_PDK_ROOT:?Set G5_PDK_ROOT to the staged Ciel PDK root}" && pwd -P)"
image='ghcr.io/librelane/librelane@sha256:32244c826f512166840284332874bd9c26e5fd780b11cf23076c5dae8e2c3e04'
test "$(cat "$pdk/ciel/ihp-sg13/current")" = 89d42ee6d2fd9b50b86a1aada6fee6673c3e6008
work="$root/build/g5"
mkdir -p "$work"
mode="${1:-}"
case "$mode" in
    baseline) design=0 ;;
    uniform) design=1 ;;
    tmr) design=2 ;;
    split) design=3 ;;
    compact) design=4 ;;
    chip) ;;
    *) echo 'Usage: run.sh baseline|uniform|tmr|split|compact|chip [LibreLane options]' >&2; exit 2 ;;
esac
shift
mounts=()
settings=()
if [ "$mode" = chip ]; then
    template="$(cd "${G5_TEMPLATE_ROOT:?Set G5_TEMPLATE_ROOT to the pinned IHP template checkout}" && pwd -P)"
    test "$(git -C "$template" rev-parse HEAD)" = 2c7d3b39580f9d165306a008608b8fb28c616a02
    git -C "$template" diff --quiet HEAD -- ip/sg13g2_bondpad_70x70_novias
    mounts+=(--mount "type=bind,source=$template,target=/template,readonly")
    config=chip
    tag=chip-split
else
    config=bench
    tag="core-$mode"
    settings+=(-c "SYNTH_PARAMETERS=DESIGN=$design")
fi
docker run --rm --platform linux/arm64 --cpus 2 --memory 3500m --memory-swap 4524m \
    --mount "type=bind,source=$root,target=/src,readonly" \
    --mount "type=bind,source=$pdk,target=/pdk,readonly" \
    --mount "type=bind,source=$work,target=/work" \
    ${mounts[@]+"${mounts[@]}"} --workdir /work "$image" \
    librelane "/src/physical/g5/$config.yaml" --design-dir /work \
        --pdk ihp-sg13g2 --pdk-root /pdk --manual-pdk --jobs 2 \
        --run-tag "${G5_RUN_TAG:-$tag}" ${settings[@]+"${settings[@]}"} "$@"

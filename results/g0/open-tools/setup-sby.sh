#!/usr/bin/env bash
set -eu

base="$(cd "$(dirname "$0")" && pwd)"
setup_dir="${1:-$base/.tool-env}"
sby_commit='6424d15aaece44db1135a268152c226e9ef57562'

mkdir -p "$setup_dir"
python3.12 -m venv "$setup_dir/venv"
"$setup_dir/venv/bin/python" -m pip install --only-binary=:all: --require-hashes -r "$base/requirements-smoke.txt"
if [ ! -e "$setup_dir/sby-v0.64/.git" ]; then
    git clone --depth 1 --branch v0.64 https://github.com/YosysHQ/sby.git "$setup_dir/sby-v0.64"
fi
test "$(git -C "$setup_dir/sby-v0.64" rev-parse HEAD)" = "$sby_commit"
# Apple ships GNU Make 3.81, which lacks upstream's $(file) version inference.
make -C "$setup_dir/sby-v0.64" PREFIX="$setup_dir/venv" YOSYS_RELEASE_VERSION='SBY v0.64' install
"$setup_dir/venv/bin/python" "$setup_dir/venv/bin/sby" --version

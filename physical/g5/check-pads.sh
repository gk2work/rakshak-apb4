#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/../.."
pdk="${G5_PDK_ROOT:?Set G5_PDK_ROOT to the staged Ciel PDK root}"
test "$(cat "$pdk/ciel/ihp-sg13/current")" = 89d42ee6d2fd9b50b86a1aada6fee6673c3e6008
mkdir -p build/g5

liberty="$pdk/ihp-sg13g2/libs.ref/sg13g2_stdcell/lib/sg13g2_stdcell_typ_1p20V_25C.lib"
yosys -Q -q -p "read_liberty -ignore_miss_func \"$liberty\"; write_verilog -noattr build/g5/pad_stdcell_models.v"
if [ "$#" -eq 0 ]; then
    # Convert the parameterized SEC cores to plain Verilog for Icarus.
    yosys -Q -q -p 'read_verilog -sv rtl/rakshak_*.sv physical/g5/rakshak_bench.sv; hierarchy -top rakshak_bench; proc; flatten; opt; write_verilog -noattr build/g5/chip_sim_core.v'
    implementation=(build/g5/chip_sim_core.v physical/g5/rakshak_chip.sv)
elif [ "$#" -eq 1 ]; then
    implementation=("$1")
else
    echo 'Usage: check-pads.sh [mapped chip Verilog netlist]' >&2
    exit 2
fi

iverilog -g2012 -s chip_tb -o build/g5/chip_tb \
    "$pdk/ihp-sg13g2/libs.ref/sg13g2_io/verilog/sg13g2_io.v" \
    build/g5/pad_stdcell_models.v "${implementation[@]}" physical/g5/chip_tb.sv
vvp build/g5/chip_tb

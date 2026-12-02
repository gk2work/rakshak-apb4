#!/bin/sh
set -eu

root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
mkdir -p "$root/build"
work=$(mktemp -d "$root/build/g4-mutation.XXXXXX")
mkdir "$work/rtl" "$work/formal"
cp "$root"/rtl/rakshak_*.sv "$work/rtl/"
cp "$root/formal/protected.sby" "$root/formal/protected_formal.sv" "$work/formal/"

line=$("${PYTHON:-python3}" - "$work" <<'PY'
from pathlib import Path
import sys

work = Path(sys.argv[1])
rtl = work / "rtl/rakshak_apb_protected.sv"
original = rtl.read_text()
guard = "if (current_data[95:64] != 32'hffffffff)"
assert original.count(guard) == 1
rtl.write_text(original.replace(guard, "if (1'b0)"))
harness = (work / "formal/protected_formal.sv").read_text().splitlines()
print(harness.index("            assert (observed_storage == canonical_storage);") + 1)
PY
)

cd "$work"
rc=0
"${SBY:-sby}" -d proof formal/protected.sby split_prove || rc=$?
test "$rc" -eq 2
grep -q "Assert failed in protected_formal: protected_formal.sv:$line[.]" proof/logfile.txt
test -s proof/engine_0/trace.vcd
printf 'Expected dropped-repair mutation counterexample in %s/proof/engine_0/trace.vcd\n' "$work"

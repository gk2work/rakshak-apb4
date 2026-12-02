#!/bin/sh
set -eu

root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
mkdir -p "$root/build"
work=$(mktemp -d "$root/build/g3-mutation.XXXXXX")
mkdir "$work/rtl" "$work/formal"
cp "$root/rtl/rakshak_apb_baseline.sv" "$work/rtl/"
cp "$root/formal/baseline.sby" "$root/formal/baseline_formal.sv" "$work/formal/"
"${PYTHON:-python3}" - "$root" "$work" <<'PY'
from pathlib import Path
import sys

root, work = map(Path, sys.argv[1:])
file = Path("rtl/rakshak_apb_access.sv")
original = (root / file).read_text()
source = "PREADY && !PSLVERR && PWRITE && PADDR == EVENT_ADDR"
early = "(PREADY && !PSLVERR || (PRESETn && PSEL && !PENABLE && (&PSTRB)))"
assert original.count(source) == 1
(work / file).write_text(original.replace(source, early + " && PWRITE && PADDR == EVENT_ADDR"))
PY

cd "$work"
rc=0
"${SBY:-sby}" -d proof formal/baseline.sby prove || rc=$?
test "$rc" -eq 2
grep -q 'Assert failed in baseline_formal:' proof/logfile.txt
test -s proof/engine_0/trace.vcd
printf 'Expected early-commit mutation counterexample in %s/proof/engine_0/trace.vcd\n' "$work"

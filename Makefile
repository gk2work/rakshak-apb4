PYTHON ?= python3
SBY ?= sby
G4_JOBS ?= 2

.PHONY: status g3-check g4-check g5-matrix reproduce
status:
	@echo "See docs/01-roadmap.md for gate status and results/manifest.csv for evidence."

g3-check:
	$(PYTHON) sim/run_baseline.py verilator
	$(PYTHON) sim/run_baseline.py icarus
	mkdir -p build
	$(SBY) -f --prefix build/g3-formal formal/baseline.sby
	PYTHON="$(PYTHON)" SBY="$(SBY)" ./formal/check_baseline_mutation.sh

g4-check: g3-check
	for variant in uniform tmr split compact; do $(PYTHON) sim/run_protected.py "$$variant" || exit; done
	$(SBY) -f -j$(G4_JOBS) --prefix build/g4-code formal/state_code.sby
	$(SBY) -f -j$(G4_JOBS) --prefix build/g4-formal formal/protected.sby
	PYTHON="$(PYTHON)" SBY="$(SBY)" ./formal/check_protected_mutation.sh
	$(PYTHON) formal/audit_protected_state.py

g5-matrix:
	for variant in baseline uniform tmr split compact; do ./physical/g5/run.sh "$$variant" --to OpenROAD.STAPostPNR --hide-progress-bar || exit; done
	$(PYTHON) physical/g5/check-mapped.py
	$(PYTHON) physical/g5/collect-matrix.py > build/g5/core-matrix.csv

reproduce:
	bash scripts/reproduce.sh

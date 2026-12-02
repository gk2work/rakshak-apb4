# G3 baseline gate record

**VERIFIED** for source commit `e913de8e2cf6419bdae1d41bc1739f74575ecc3a`. Human G2 approval is in the [decision log](../../docs/02-architecture.md). The gate covers the unprotected APB4 reference. Fault-injection coverage, protected recovery and comparative PPA remain open for their respective gates.

| Check | Observed result | Evidence |
|---|---|---|
| Verilator 5.052 and Icarus 12.0 via cocotb 2.0.1 | Both simulators passed two tests. The scoreboard checked 1,109 transfers with seed 20261201. The wrap test checked three more transfers starting from a backdoor preload of `0xffffffff`. | [Verilator](verilator.xml), [Icarus](icarus.xml), [commands and outputs](g3-check.log) |
| SBY v0.64, Yosys 0.64 and Z3 5.1.0 | Fault-free assertions passed the base case and induction with depth 12. The miter observes actual write enables and logical state and has its own Setup-captured model. | [Proof log](prove.log) |
| SBY cover | All five reached at steps 2–5. Witnesses show unselected PENABLE, a partial scratch write, an invalid high address, reset abort and adjacent increments. | [Cover log](cover.log) and [traces](traces/) |
| Early-commit mutation | Changed a scratch copy of the event write predicate to permit Setup commit. The intended authorization assertion failed at step 2. SBY exited 2 and the wrapper exited 0. | [Mutation trace](traces/early-commit.vcd.gz) and [commands and outputs](g3-check.log) |
| Yosys generic state audit | `check -assert` succeeded. JSON inspection found 32 scratch and 32 event-count Q bits, with no other sequential storage. The baseline responds in its first selected Access cycle, and diagnostic reads are constant zero. | [Yosys log](yosys-state.log), [bit inventory](state-bits.txt) |
| Fresh local clone | `git clone --local` then `make g3-check` exited 0 on the same host. | [Replay log](clean-clone.log) |

The contract requires a compliant requester. The harness assumes initial reset, phase order and stability of selected Access inputs, including only active write-data lanes. Later reset, address legality, byte strobes on writes and the behavior of unselected PENABLE are exercised. The first-Access completion follows from an assertion on PREADY. Baseline-only and partial evidence are marked explicitly in [requirements.csv](../../formal/requirements.csv).

## Rerun

With Python 3.12, Verilator, Icarus, Yosys and Z3 on PATH, use a fresh directory for the tool environment if reproducing the run:

```sh
python3.12 -m venv .venv
.venv/bin/python -m pip install -r sim/requirements-g3.txt
./results/g0/open-tools/setup-sby.sh "$PWD/build/g3-sby"
PATH="$PWD/build/g3-sby/venv/bin:$PATH" make g3-check PYTHON="$PWD/.venv/bin/python"
```

The actual run reused the private SBY v0.64 environment prepared during G0. A standalone version probe invoked without its PATH selected a Python lacking `click`. The same probe passed with the private environment. The recorded commands and versions are in [g3-check.log](g3-check.log) and [tool-versions.log](tool-versions.log). `shasum -a 256 -c SHA256SUMS` passed for the archived evidence. The cocotb runner interface was checked on 1 December 2026. [cocotb 2.0.1 documentation, Python Test Runner](https://docs.cocotb.org/en/v2.0.1/library_reference.html#python-test-runner)

The next gate, G4, compares protected variants under the approved single-upset contract. The 64-bit inventory and immediate completion are the baseline for that comparison.

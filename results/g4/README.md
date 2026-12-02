# G4 protected endpoint verification

The project owner approved G4 on 1 December 2026. The APB4 interface, register semantics and single-sequential-upset fault model come from the approved [G2 contract](../../docs/02-architecture.md). All variants use the same APB address decoding, error generation and completion gate. Only the protected variants implement repair diagnostics.

## Compared implementations

| Variant | Protection | RTL Q-bit inventory | Completion and scrub target |
|---|---|---|---|
| A | Unprotected | 64 bits of functional state | First Access edge, no scrub |
| B (`uniform`) | One shortened SEC word | 97 payload + 7 check bits | First Access edge, next-edge scrub |
| C (`tmr`) | Three complete replicas | 3 × 97 payload bits | First Access edge, next-edge scrub |
| D (`split`) | Separate shortened SEC words for functional and diagnostic state | 64 + 7 functional bits and 32 + 6 diagnostic bits | First Access edge, next-edge scrub |
| B-compact (`compact`) | One shortened SEC word with derived status | 96 payload + 7 check bits | First Access edge, next-edge scrub |

The protected endpoint release default is D. Its functional SEC syndrome depends on 71 stored bits, and its diagnostic syndrome depends on a separate 38-bit word. B and C store the sticky status. D and B-compact derive the same status from the nonzero saturating repair count. B-compact is the matched control for determining whether partitioning carries an implementation benefit. D adds six Q bits relative to B-compact. The state inventory gives no evidence of an area advantage. Area, path delay and power require a matched SG13G2 implementation at G5.

### Fault-site indices

The indices below refer to `storage` in the RTL and to the audited generic production netlist. For a shortened SEC word, position 1 maps to the word's least significant bit. Positions 1, 2, 4, 8, 16, 32 and, where present, 64 are check bits. Data fills the remaining positions in ascending order from the least significant payload bit.

| Variant | Physical Q indices | Payload order, low to high |
|---|---|---|
| B | 0–103 | Scratch, event count, repair count, repair seen |
| C | 0–96, 97–193, 194–290 | Each bank stores scratch, event count, repair count, repair seen |
| D | 0–70 and 71–108 | Scratch and event count in the first word, repair count in the second |
| B-compact | 0–102 | Scratch, event count, repair count |

There are no retained requester, phase, response, validity or recovery-control registers. Every valid transfer completes on its first selected Access edge, so the Access-wait phase is unreachable for every site. Reset suppresses outputs and replaces the representation with the zero codeword or all-zero replicas. The fault contract excludes clock, reset, external inputs, combinational transients and overlapping upsets.

## Verification method

The [protected formal harness](../../formal/protected_formal.sv) stores the upstream request in a ghost Setup record and computes its own authorization, result and next logical state. It compares the actual write enables, APB pins, corrected logical state, repair event and raw canonical storage. The canonical code is generated from the independent model. It is an assertion, and the only model assumptions concern initial reset, requester compliance and a valid single-site index when an upset is selected. The symbolic site may change every cycle and consecutive upsets are allowed because the invariant requires a complete repair at each preceding edge. A separate combinational job checks the actual code on arbitrary logical payloads, with zero or one arbitrary bit flipped.

In the verification build, the selected XOR appears at the stored state consumer until the following edge. Each SEC storage word is written on every active edge. TMR compares each bank against the new canonical state. If a bank holds, its previous value already equals that new value. Whether an actual flipped bank writes or holds, its next Q equals the new canonical value, including when an APB side effect and a repair share the edge. The generic netlist audit uses the production build and checks that every modeled bit has a distinct Q and that the APB port list contains the full production interface.

The [directed campaign](../../sim/test_protected.py) checks 14 injections per site. It exercises reset release, Setup, a sparse scratch write, the cycle immediately after commit, two adjacent identical event writes, no-op scratch write, invalid strobe and address, four read addresses and a Setup followed by reset abort. The scoreboard checks fault-free seeded traffic separately. Formal witness jobs check legal and error transfers under fault, reset abort, consecutive upsets, unselected PENABLE and normally authorized side effects. The test-only mutation suppresses diagnostic count updates after a detected fault and requires a counterexample to canonical storage.

## Reproduction

Run with Python 3.12 and cocotb 2.0.1, Verilator 5.052, Icarus Verilog 12.0, SymbiYosys v0.64, Yosys 0.64, Boolector 3.2.4 and Z3 5.1.0 on PATH.

```sh
make g4-check
```

The target reruns G3 on the shared APB decoder, runs each protected simulation, checks the standalone codec and endpoint jobs, requires a failing mutant and audits the production netlists. `G4_JOBS` controls SBY task parallelism. `PYTHON` and `SBY` can select the pinned local executables. Praman is optional. The mandatory jobs invoke the open-source engines directly.

## Results and gate decision

Tested source `c08f38654060f61c3f7703fcd6f2b541db06d5c2`. All four protected designs passed simulation, arbitrary-payload codec checks, fault-free induction and single-upset induction. Completion on the first Access edge and canonical repair on the next rising edge hold within the approved eight-edge bounds. Both proofs used depth 5 with a successful base case and temporal induction. The codec jobs were combinational. Each cover task reached all 11 witnesses by step 5 at configured depth 8.

| Variant | Audited Q bits | Directed injections | Directed APB completions | Seeded APB completions |
|---|---:|---:|---:|---:|
| B | 104 | 1,456 | 2,704 | 1,028 |
| C | 291 | 4,074 | 7,566 | 1,028 |
| D | 109 | 1,526 | 2,834 | 1,028 |
| B-compact | 103 | 1,442 | 2,678 | 1,028 |
| Total | 607 | 8,498 | 15,782 | 4,112 |

The [clean-clone replay](clean-clone.log) ran the complete target in a fresh local clone on the same host and exited 0. The G3 regression passed on Icarus and Verilator, including the expected early-commit counterexample. The protected mutation produced the expected canonical-code and decoded-state violations at step 3. The wrapper validated exit 2 and the counterexample, then exited 0. The [audit log](state-audit.log) records all production-state checks. The [combined run log](g4-check.log), per-task logs, XML reports and compressed [witnesses](traces/) are archived with [tool versions](tool-versions.log) and a hash list.

Preliminary Verilator elaboration flagged the partial-vector sticky-status assignment as circular. Explicit decoder output vectors removed the warning without a waiver. The depth-5 [cover trial](trial-short-cover.log) missed the two-commit witness, reached by the depth-8 run. The [unflattened Z3 trial](trial-unflattened.log) exceeded its time limit. Flattening and bit-blasting followed by Boolector resolved the difficult parity proof while retaining the same assertions and external assumptions.

**G4 passed.** The evidence establishes correctness under the G2 fault model for all protected comparators. The shared first-Access policy and the smaller state inventory of compact monolithic SEC limit the architecture claim. The next gate is G5. Compare split and both monolithic SEC controls with TMR under matched SG13G2 mapping, timing constraints and workloads. Audit mapped state retention and report PPA and signoff from the resulting flow.

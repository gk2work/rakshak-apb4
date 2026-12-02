# Controlled trial of the SG13G2 I/O CDL tap syntax

**VERIFIED, 2 December 2026.** KLayout 0.30.9 compared a standard-cell inverter and 11 isolated IHP I/O library cells using unmodified GDS, the pinned PDK deck, deep hierarchy, strict port checking and enabled tap extraction. The I/O sample covers all seven pad types in Rakshak, both previously reported diode leaves, and two I/O logic cells. For each isolated cell, the two runs differed only in the reference schematic. The same syntax change was then tested against the full, hash-verified filled Rakshak GDS.

The trial rewrites two-terminal `X` instances of `ptap1` or `ntap1` as primitive `R` calls that the pinned reader supports. It expresses the bare tap perimeter `3.16` as `3.16u`. The chip CDL has 65 affected tap lines. The deck, mask, declared schematic terminal names and wiring were held fixed. The change is experimental. Its rationale is the IHP report's reader diagnosis, checked on 2 December 2026 under “Description” and “Environment”. [IHP issue 1281](https://github.com/IHP-GmbH/IHP-Open-PDK/issues/1281)

| Scope | Original CDL | Trial CDL |
|---|---|---|
| Standard-cell inverter control | Match | Match |
| Seven isolated pad families used in Rakshak | 7 mismatch | 7 mismatch |
| Four isolated I/O diode and logic cells | 4 mismatch | 4 mismatch |
| Filled Rakshak GDS | Mismatch, chip top skipped | Mismatch, chip top skipped |

The extracted top-level port lists stayed the same between the paired isolated runs. The reference port `guard` in DCN is absent in both extracted netlists, which instead expose `cathode$1`. DCP exposes an extra `anode$1`. The isolated input pad adds an `iovss$1` port, and the 16 mA bidirectional pad adds `iovdd$1`. These observations constrain the failure to an extraction/view discrepancy that reproduces with library-only inputs. They do not resolve whether the deck derives incorrect connectivity, the released GDS and CDL encode different topology, or both. The full-chip xref still skips the top, while `sg13g2_io_inv_x1` now records two device matches and one match with warning. The syntax correction therefore changes the comparison but leaves the signoff failure open. [All verdicts](verdicts.csv) · [Isolated extracted ports](isolated-top-ports.csv) · [Original full-chip cross-reference](../chip/mask-lvs-circuits.csv) · [Trial full-chip cross-reference](chip-normalized-circuits.csv) · [Trial deck log](chip-normalized-deck.log.gz)

## Reproduction and G5 decision

With the pinned Ciel root exported as `G5_PDK_ROOT`, run both forms on the isolated cells and the trial reference on the actual mask.

```sh
physical/g5/check-io-lvs-reference.sh build/g5/io-reference-replay
```

The trial driver records `MATCH`, `MISMATCH` or `ERROR` from the deck log and existence of the xref database. The stock KLayout process returned zero even for mismatch. Initial harness trials exposed a missing Docker stdin flag and then a relative schematic path that the deck interpreted relative to the GDS. Both were corrected before collecting the reported comparisons. [Run log](run.log.gz)

The syntax-only trial leaves the stock comparison unresolved. The [later contextual comparison](../context-lvs/README.md) evaluates I/O internal devices in their caller geometry and reaches the full chip.

## Alternative extraction controls

KLayout repeated the isolated comparisons in the deck's flat mode with strict ports and taps enabled. Both inverter references matched and all 22 I/O comparisons still reported mismatches. This excludes deep-mode hierarchy as the only cause of the isolated negative results. Magic 8.3.674 extracted the same unmodified isolated GDS fixtures, and Netgen 1.5.320 compared against the pinned official SPICE models. Netgen matched the standard-cell inverter and also reported a mismatch on each of the 11 I/O cells. Several reports explicitly identify top-level pin matching as the failing stage. [Flat results](flat-verdicts.csv) · [Magic/Netgen results](magic-verdicts.csv) · [Raw Netgen reports](magic-leaf-reports.log.gz)

```sh
physical/g5/check-io-lvs-reference.sh build/g5/io-reference-flat cells flat
physical/g5/check-io-lvs-magic.sh build/g5/io-reference-replay build/g5/io-magic-controls
```

The stock full-chip repeat used the stricter wrapper that requires both the deck's passing verdict and an explicit `Match` for the named top circuit. It returned 1 on the filled chip and passed the standalone core control. [Full-chip repeat](stock-top-required.log.gz) · [Top status](stock-top-required-circuits.csv) · [Core regression](../core-lvs/top-required-regression.log.gz)

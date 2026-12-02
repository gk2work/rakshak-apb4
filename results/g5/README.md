# G5 SG13G2 implementation

**G5 closed for the pinned open-source flow.** The final SG13G2 mask passed the recorded DRC, density and antenna checks. Magic/Netgen uniquely matched the full chip using contextual I/O comparison. An independent metal audit verified physical ground separation and detected a deliberately bridged ground pair. The chip meets 50 MHz at all three recorded nominal-RC corners. Run-specific MPW acceptance remains open. [G5 closure and replay](context-lvs/README.md) · [Raw LVS diagnosis](lvs-diagnosis.md)

## Matched APB4 cores

**VERIFIED, 1 December 2026.** All five cores completed mapped synthesis, placement, clock-tree synthesis, detailed routing and nominal-RC multicorner STA at 50 MHz. All had zero final router violations and positive setup and hold slack at each of the three PVT corners. The mapped synthesis netlist retained the expected 64, 104, 291, 109 and 103 distinct flip-flop Q outputs. Icarus checked a non-idempotent event completion and a single repair at each of the 607 protected mapped sites using zero-delay cell functions generated from the pinned typical Liberty file. [Complete matrix](matrix/core-matrix.csv) · [Mapped simulation](matrix/mapped-simulation.log) · [Comparison figure](matrix/core-comparison.png)

| Variant | Mapped cell area (µm²) | Routed standard-cell area (µm²) | Worst setup slack (ns) | Worst hold slack (ns) | Typical vectorless power (mW) |
|---|---:|---:|---:|---:|---:|
| A unprotected | 6,405.5 | 12,020.4 | 5.6045 | 0.1199 | 0.3045 |
| B uniform SEC | 19,117.0 | 23,997.3 | 3.0334 | 0.1112 | 4.5463 |
| C TMR | 30,983.8 | 36,868.6 | 2.4515 | 0.1164 | 1.2268 |
| D split SEC | 20,253.1 | 25,120.4 | 5.5519 | 0.1268 | 2.3134 |
| B-compact monolithic SEC | 19,298.6 | 23,843.0 | 5.9925 | 0.1187 | 7.9168 |

Split SEC used 34.6% less mapped area than TMR, 5.9% more than uniform SEC and 4.9% more than compact SEC. Compact SEC also had 0.4407 ns more worst-case setup slack at the same 50 MHz target. Split SEC had lower vectorless power estimates than both monolithic SEC controls. TMR had the lowest such estimate among the protected cores. These are estimates under OpenSTA's common default activity model. A matched workload trace would be needed to substantiate an energy advantage. The results falsify the hypothesis that this split implementation reduces cell area against both SEC and TMR controls. They leave a narrower power–area trade-off to test.

The standalone core benchmarks use the production APB boundary, the same 420 µm die, the same 20 ns clock and the same input and output budgets. Routed standard-cell area is LibreLane's separate standard-cell area metric. Core area includes the site's placement whitespace and fill. This is one implementation per variant. The observed whole-design setup margin cannot isolate the effect of the SEC decoder from mapping and routing.

## Registered-state read paths

**VERIFIED, 2 December 2026.** An auxiliary slow-corner OpenSTA analysis fixed the APB control inputs and address to each read Access and measured register-Q-to-PRDATA paths using extracted RC. Split SEC had 1.55 ns more scratch-read margin and 1.24 ns more event-count read margin than compact SEC. The two diagnostic reads also had more margin. TMR had the most margin on these read paths among the protected variants. The case-selected measurements are separate from the whole-design timing checks. [Read timing table](matrix/read-paths.csv) · [Expanded timing paths](matrix/read-paths.log)

## Split-SEC test chip

**VERIFIED post-route, 2 December 2026.** The 1,720 × 1,720 µm pad-wrapped fixture reached +1.8933 ns worst setup slack and +0.1336 ns worst hold slack at 50 MHz. All three checked corners had zero slew, fanout and capacitance violations. The clock was propagated and the checks reported no unconstrained endpoints. The final revision buffered the address bit driven by REQ_PAD[3], used 16 mA bidirectional data pads, and used a 1 pF external pad load. The control and status pins remained separately wired. [Full-chip STA](chip/sta-summary.rpt) · [Slow-corner checks](chip/nom_slow_1p08V_125C-checks.rpt) · [Pad simulation](chip/pad-r3-simulation.log.gz)

The [30 mA trials](trials/) exposed pad turn-off slew violations at both 2 pF and 1 pF. The pinned Liberty file specifies the affected `pad` three-state disable arc. The first 16 mA trial closed slew but showed fanout 51 against the limit of 8 on one request pad. The final wrapper places a standard-cell buffer on that pad output and meets the same electrical limits. The full-chip logical APB endpoint remains the G4 split design.

## Filled stream and verification

**VERIFIED.** The sealed GDS measures 1,720 × 1,720 µm from its EdgeSeal boundary, or 2.9584 mm² including the padframe. The pinned KLayout antenna check and final density check each reported zero markers. The raw Magic fill exceeded the global limits on M3–M5. The replay deterministically sampled those three dummy-fill layers at 6%, 8% and 9%, then merged the resulting overlay onto the unmodified sealed stream. [GDS](chip/rakshak_chip.gds.gz) · [Uncompressed GDS hash](chip/GDS-SHA256) · [Routed layout before fill](chip/pre-fill-layout.png) · [Antenna report](chip/antenna.klayout.json) · [Density report](chip/density.klayout.json)

**VERIFIED.** The direct KLayout main DRC on the same filled GDS finished in 268.18 s and returned zero markers. The run used the pinned PDK's deep mode and `no_recommended=true` setting. The report applies to that rule selection. [Main DRC log](chip/drc.log.gz) · [KLayout marker database](chip/drc.klayout.lyrdb)

The DEF-based Netgen comparison found a unique match and zero mismatches. The overall DEF extraction wrapper returned 2 because Magic reported 10,116 separate metal/via overlap messages involving abstract obstruction layers. The checker remained enabled and the feedback is archived. [DEF LVS report](chip/def-lvs.netgen.rpt) · [Magic feedback](chip/def-magic-feedback.txt.gz) · [Routed logical netlist](chip/rakshak_chip.nl.v) · [Powered netlist](chip/rakshak_chip.pnl.v) · [Extracted STA constraints](chip/rakshak_chip.sdc)

## Pinned sources and replay

The [tool log](tool-pins.log) records the LibreLane image digest, tool versions, template and PDK revisions, and hashes of the DRC, density and Liberty inputs. The 5 mm² padframe-inclusive fabrication award limit was rechecked on 1 December 2026 under “What you can win”. The open tools use the G0-pinned PDK. Run-specific MPW deck and packaging acceptance remain open. [Official challenge](https://www.smacd-conference.org/authors/open-source-design-challenge) · [G0 source and deck analysis](https://smacd-conference.org/authors/open-source-design-challenge)

Set `G5_PDK_ROOT` and `G5_TEMPLATE_ROOT` as described in the [physical replay guide](../../physical/README.md). The executed matrix commands were `physical/g5/run.sh VARIANT --to OpenROAD.STAPostPNR --hide-progress-bar` for each variant, followed by `python3 physical/g5/check-mapped.py` and `python3 physical/g5/collect-matrix.py`. On a fresh workspace these commands are available through `make g5-matrix`. Use the [plot generator](../../physical/g5/plot-matrix.py) with Matplotlib 3.10.7 to render the archived CSV.

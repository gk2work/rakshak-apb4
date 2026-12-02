# Full-chip mask LVS with I/O cells compared in context

**VERIFIED, 2 December 2026.** Magic 8.3.674 extracted the actual sealed, filled Rakshak GDS. Netgen 1.5.320 compared it against a device-level reference built from the powered routed Verilog and the pinned IHP library SPICE. Netgen explicitly matched `rakshak_chip` and reported `Final result: Circuits match uniquely.` After the deck's parallel-device reductions and hierarchy matching, each side had 1,868 devices and 1,700 nets in the top comparison. The reference contains 48 subcircuits and 84,988 devices counted flat before reductions. Netgen flattened two initially unmatched subcells and completed the comparison with equivalent top pins and no property errors. The run used zero device black boxes and zero blanket layout-cell ignores. [Report](rakshak_chip.lvs.out.gz) · [Extracted netlist](rakshak_chip.ext.spc.gz) · [Verdict](magic.summary)

## Why the stock comparison failed

Some IHP pad devices span a cell boundary. For example, diode fingers on duplicated pins are joined by parent-level metal, so comparing the isolated leaf invents a pin discrepancy. The IHP I/O SPICE also models substrate taps explicitly, while Magic's ordinary LVS extraction represents the substrate connection as a net. The contextual reference expands selected devices into their callers and uses the same ideal substrate connection as Magic. The pad and logic transistor networks are still compared. The no-via bondpad contributes mask metal and a pin rather than a semiconductor device. Netgen uses the pinned PDK setup with two explicit property normalizations for the SPICE Monte Carlo parameter and redundant resistance value. Diode width and length are normalized for orientation while preserving both values. [Reference-generation log](reference.log.gz) · [Netgen setup](netgen-setup.tcl) · [Pinned I/O trial failures](../pad-reference-trial/README.md)

The method was adapted from the JKU AMS template's development branch at `d85f5a09d9d1c93fca8788373433848cca4e6d81`. Its “Top-Level Layout Versus Schematic (LVS)” section and filled-mask reports were inspected on 2 December 2026. This demonstrates a method using the official PDK tool data. The branch is a community reference and does not establish eligibility for any particular fabrication run. [JKU method and scope](https://github.com/iic-jku/ihp-sg13g2-ams-chip-template/blob/d85f5a09d9d1c93fca8788373433848cca4e6d81/README.md#top-level-layout-versus-schematic-lvs) · [JKU reported results](https://github.com/iic-jku/ihp-sg13g2-ams-chip-template/tree/d85f5a09d9d1c93fca8788373433848cca4e6d81/verification/lvs)

## Controls and coverage

The comparator rejected both changes made to separate references against the same extraction and setup. The first swaps the D and reset inputs of a placed flip-flop. The second swaps the core-to-pad and pad-to-core connections of the `DATA_PAD[0]` bidirectional pad before context expansion. Each produced an explicit final mismatch and wrapper exit 1. The first harness used an unavailable command after the flip-flop result. The archived replay uses `grep` and verifies both outcomes. [Control run](controls.log.gz) · [Flip-flop report](flip-flop.log.gz) · [Bidirectional pad report](bidirectional-pad.log.gz)

The model treats VSS and IOVSS as equipotential through the substrate, so Netgen reports 51 ports on the comparison top. The 52 physical ports and 1,630 routed metal nets have a separate geometric check on the exact same mask. The metal check requires VSS and IOVSS to remain separate conductors and exercises a physical VSS-to-IOVSS short in a scratch copy. The combined method checks device equivalence under the substrate model and separately protects metal rail segregation. Substrate resistance and ESD characterization remain outside this comparison. [Metal checks](../mask-connectivity/README.md)

## Replay

Fetch the JKU source and keep its external license notices. Rakshak's wrapper reads the pinned helper from the Git object and does not vendor it. Set the pinned SG13G2 Ciel root as `G5_PDK_ROOT` before running.

```sh
git clone --filter=blob:none https://github.com/iic-jku/ihp-sg13g2-ams-chip-template.git /local-review
export G5_AMS_TEMPLATE=/local-review
physical/g5/check-context-lvs.sh build/g5/context-magic-replay magic
physical/g5/check-context-mutations.sh build/g5/context-magic-replay build/g5/context-mutations
physical/g5/check-mask-connectivity.sh build/g5/context-metal-replay
```

The experimental alternatives can be replayed with `klayout` or `klayout-taps` in place of `magic`. The latter preserves tap devices and distinct schematic ground ports. Keep both results in the evidence, independent of the positive Magic/Netgen result.

## G5 evidence on the same release-candidate mask

| Check | Result | Evidence |
|---|---|---|
| Filled GDS and die area | SHA-256 `ef3248557d074a39791eeddd6dc8a32b37f64c151f8536f76de9e0b2259772ce`. 2.9584 mm² including the padframe. | [Mask hash](../chip/GDS-SHA256) |
| Geometry, density and antenna | Zero markers under the pinned main DRC rule selection, final density deck and antenna check. | [DRC log](../chip/drc.log.gz) · [Density](../chip/density.klayout.json) · [Antenna](../chip/antenna.klayout.json) |
| Post-route STA | 50 MHz at all three recorded nominal-RC PVT corners. Worst setup and hold slack +1.8933 ns and +0.1336 ns. | [STA report](../chip/sta-summary.rpt) |
| Full-chip device LVS | Magic/Netgen unique top match using the contextual reference. Both planted reference errors rejected. | [Netgen report](rakshak_chip.lvs.out.gz) · [Controls](controls.log.gz) |
| Interconnect and separate ground metal | 80,010 connected terminals on 1,630 nets, including 52 package ports. Deliberate open, signal short and ground short detected. | [Metal evidence](../mask-connectivity/README.md) · [Ground-short control](../mask-connectivity/ground-short.log) |

The challenge rule “DRC and LVS clean” permits open-source verification tools of the entrant's choice. The report records which flow passed and preserves the other outcomes. Run-specific MPW checks, packaging and foundry acceptance remain open. [SMACD challenge rule, accessed 2 December 2026](https://smacd-conference.org/authors/open-source-design-challenge)

## Independent KLayout comparison

The first contextual KLayout comparison matched 49 circuit definitions. Two remaining failures in `sg13g2_Clamp_N8N8D` and `sg13g2_Clamp_P8N8D` caused the chip top to be skipped. Expanding these two clamps into their callers yielded 50 exact circuit matches, including `rakshak_chip` with 51 matched port pairs and 1,700 matched net pairs. The raw deck still logs failure on the single `IOVSS,VSS` versus `VSS` label alias. The pinned JKU checker accepted that exact documented alias and found zero other cross-reference errors. The archive preserves both verdicts. The version retaining 230 explicit tap device lines and both schematic ground ports still reports multiple mismatches. [Initial result](klayout-initial.summary) · [Expanded result](klayout-context.summary) · [Circuit pairs](klayout-context-circuits.csv) · [Raw KLayout log](klayout-context.log.gz) · [Alias message](klayout-port-alias.log) · [Tap-enabled trial](klayout-keep-taps.log.gz)

A fresh local clone at `7b4061b` reproduced the Magic/Netgen match and both netlists were byte-identical. The two reports differed only in Netgen's internal file index on diagnostic lines. Both wrong references also failed against the fresh extraction. This replay used the same host and tool pins. [Clean-clone evidence](clean-clone.log.gz)

**G5 closed for the documented open-source flow.** Device equivalence on the DRC-checked mask, separate ground metal, the negative controls and the recorded timing meet the project gate. The subsequent G6 gate covers independent-host reproduction, paper claims, licensing and release review.

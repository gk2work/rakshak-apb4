# G5 mask LVS diagnosis

All full-chip comparisons use the same filled stream recorded by [GDS-SHA256](chip/GDS-SHA256). The powered routed Verilog is the schematic source. Its DEF-based comparison matched uniquely. The separate DEF extraction checker reported 10,116 metal or via overlaps against abstract obstruction types. [DEF comparison](chip/def-lvs.netgen.rpt) · [Raw overlap feedback](chip/def-magic-feedback.txt.gz)

## Exact-mask extraction and controls

- **Magic and Netgen.** Full GDS transistor extraction used `MAGIC_EXT_USE_GDS=true` and `MAGIC_EXT_ABSTRACT=false`. Netgen flagged 910 aggregate errors, including 447 device count differences, 357 net count differences, 103 unmatched pin entries and one property failure in `sg13g2_RCClampResistor`. The other two entries represent unmatched-device and unmatched-net groups. [Result and extracted state](chip/mask-magic-lvs-state.json)
- **KLayout diagnostic export with taps disabled.** The export succeeded and combined `IOVSS` and `VSS` in its top-level pin list. The subsequent Netgen cross-tool comparison reported incompatible cell models and stalled while flattening over 33,000 decaps. I stopped that trial. With taps enabled, the native KLayout extraction using a SPICE reference kept `IOVSS` and `VSS` as separate ports. [Diagnostic export](trials/mask-klayout-export-no-taps.log.gz) · [Stopped cross-tool comparison](trials/mask-klayout-netgen-stopped.log.gz)
- **KLayout schematic input.** Netgen crashed in the auxiliary schematic export command. The [schematic converter](../../physical/g5/export-schematic.py) uses Yosys to read the powered netlist, preserves all external pins, orders cell connections from the pinned CDL declarations and appends the unmodified library models. The converter omits the 52 audited one-terminal bondpad symbols, which represent external connections with no schematic device. Three CTS dummy-load inverters have open outputs represented by distinct unconnected nodes. The first native comparison used the library's SPICE view. The corrected KLayout comparison uses its CDL view. [Netgen export trial](trials/netgen-spice-export.log) · [CDL export](chip/cdl-export.log)
- **Pinned, unmodified library controls.** With the official CDL views, strict deep KLayout LVS matched the isolated standard-cell inverter. The two isolated I/O diode leaves failed. DCN lost `guard` and gained a second cathode port. DCP gained a second anode port. The KLayout CLI returned zero for all three runs, so verdicts come from each comparison report. These controls contain only the original PDK cells. [Control logs and extracted ports](chip/lvs-leaves/ports.csv) · [Comparison log](chip/lvs-leaves/run.log)

## Upstream context

These tracker entries were inspected on 2 December 2026. They describe source-view and extraction issues. The local full-chip outcome must be evaluated separately.

- IHP issue 1281 documents a reader defect for X-form I/O CDL taps at the exact PDK commit used here. The report distinguishes this reader problem from geometry and hierarchy discrepancies. [IHP issue 1281, Description and Environment](https://github.com/IHP-GmbH/IHP-Open-PDK/issues/1281)
- IHP issue 1130 reports the same DCN and DCP pin splits under strict deep comparison at an earlier PDK revision. Our pinned CDL leaf tests reproduce those splits. [IHP issue 1130, Summary and Cross-reference evidence](https://github.com/IHP-GmbH/IHP-Open-PDK/issues/1130)
- IHP issue 729 reports Magic/Netgen SG13G2 pad model mismatches involving substrate connectivity. A maintainer discussion under issue 1247 describes separate I/O and core ground rings with substrate taps to both. This makes extraction-mode differences material to the interpretation of ground aliases. [IHP issue 729, Description](https://github.com/IHP-GmbH/IHP-Open-PDK/issues/729) · [IHP issue 1247, 2 October maintainer discussion](https://github.com/IHP-GmbH/IHP-Open-PDK/issues/1247)

## Strict CDL result and gate status

The strict KLayout comparison finished in 148.27 s and reported a mismatch. Its extracted top had all 52 schematic port names, with VSS and IOVSS distinct. Port-name agreement establishes label recovery. Device and net equivalence remain unresolved. The KLayout process returned zero for the mismatch and the replay wrapper checks the comparison verdict explicitly. [Strict CDL log](chip/mask-klayout-cdl.log.gz) · [Cross-reference database](chip/mask-klayout-cdl.lvsdb.gz) · [Extracted netlist](chip/mask-klayout-cdl-extracted.cir.gz)

On 2 December 2026 the five sampled upstream SG13G2 inputs were byte-identical on the observed main and dev heads and the pinned local PDK. These were the I/O GDS, I/O CDL, LVS entry point, custom reader and diode connection rules. This check found no replacement for those inputs in either branch. Other PDK files and other revisions were outside the byte comparison. [Recorded revisions and hashes](chip/upstream-input-check.csv)

## Mask audit and signoff inquiry

**VERIFIED.** The native KLayout cross-reference marks all 35 compared standard-cell definitions as `Match`. In the I/O library it records 15 `NoMatch`, 5 `Mismatch`, and 10 `Skipped`. The `rakshak_chip` top is also `Skipped`, with no recorded pin, net, device, or instance pair comparisons. As a result the matching standard-cell definitions and the independent 52-name port inventory leave top-level net equivalence open. [Circuit cross-reference](chip/mask-lvs-circuits.csv)

**VERIFIED.** On the hash-checked filled GDS, a separate KLayout audit found all 52 external labels on distinct components across the seven metal layers and six via layers. The synthetic negative control joined VSS and IOVSS through TopVia2 and TopMetal1 and produced exit 1. An initial replay exposed a difference in KLayout's net-name delimiter, which the audit now handles. This diagnostic covers shorts among those metal labels. Opens, substrate paths, device behavior and internal connectivity equivalence are outside its scope. The audit replayed from a clean local clone. [Mask audit](chip/pad-metal.log) · [Controls](chip/pad-metal-controls.log) · [Clean-clone run](chip/mask-audit-clean-clone.log)

The upstream Git head recheck returned the same main and dev revisions already sampled above. The official challenge rules require clean open-source DRC and LVS reports. [Upstream heads](chip/upstream-heads-recheck.tsv) · [Official rules and contact](https://www.smacd-conference.org/authors/open-source-design-challenge)

**Status of the original flow.** Strict stock comparison failed at the I/O boundaries. The isolated failures reproduce independently of Rakshak. Some pad nets are completed by their parents, which makes isolated leaf equivalence an unsuitable gate for the contextual flow. See the later [full-chip comparison](context-lvs/README.md).

## Standalone core LVS

**VERIFIED.** The pinned strict KLayout deck matched the independently routed split-SEC benchmark at its top level with tap extraction enabled. Grounding one flip-flop data input in a separate reference CDL caused an explicit mismatch and wrapper exit 1. This establishes mask equivalence for the independently routed core benchmark. [Core comparison, negative control and replay](core-lvs/README.md)

## Final-mask connectivity and controlled pad trial

**VERIFIED.** An independent GDS metal graph matched all 80,010 connected terminal locations across 1,630 expected nets. An intentional open and short were both detected. Polygon coverage of all 32 shared I/O library definitions matched the pinned GDS. These checks locate the remaining evidence gap at transistor-level pad and top-level comparison. [Connectivity and geometry checks](mask-connectivity/README.md)

**VERIFIED.** Paired strict LVS runs on all seven used I/O pad types and four supporting I/O cells reported mismatches before and after the tap syntax correction. The standard-cell control matched both ways. The same correction on the full filled GDS left the chip top skipped and strict LVS failing. [Pad reference trial](pad-reference-trial/README.md)

## Full-chip contextual resolution

**VERIFIED.** Magic and Netgen reach the actual `rakshak_chip` top and report a unique device and net match when selected pad cells are compared with their caller geometry and the substrate is modeled as equipotential. Both planted schematic connectivity errors failed. The complementary metal graph independently verifies the physical separation of VSS and IOVSS on the final GDS. The contextual KLayout cross-reference also matched the top and all 49 child definitions. Its raw deck retains one mismatch for the documented dual label on the modeled common substrate. The tap-enabled stock result remains a recorded failure. [Full-chip reports and replay](context-lvs/README.md)

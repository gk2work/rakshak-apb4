# Strict LVS of the routed split-SEC core

**VERIFIED, 2 December 2026.** The standalone split-SEC core streamed from the routed `core-split` benchmark passed deep transistor-level LVS in KLayout 0.30.9 against its powered netlist with pin-ordered IHP CDL models. PDK revision `89d42ee6d2fd9b50b86a1aada6fee6673c3e6008` supplied the deck and standard cells. The deck kept tap extraction, standard simplification and strict port checking active. The exporter reported 112 pins, 12,005 instances and three unused CTS dummy inverter outputs. The deck's cross-reference after simplification shows a top-level `Match` with 109 pin, 1,890 net and 10,987 subcircuit pairs. All 31 compared standard-cell definitions matched. Comparing the top-level port lists showed that the three absent extracted ports were exactly `PPROT[2:0]`. The CDL uses those names only in its port declaration. The approved endpoint contract gives all PPROT values identical behavior. [Export log](export.log) · [Deck log](strict-lvs.log.gz) · [Cross-reference](circuits.csv)

The negative control used the same GDS and changed one D flip-flop's D input in the reference CDL from `N1626` to `VGND`. KLayout reported a netlist mismatch and the comparison wrapper returned 1. The default pad-wrapped CDL exporter produced byte-identical output to the prior full-chip reference. [Mutation](mutation.log) · [Negative deck log](negative.log.gz)

This benchmark has its own placement and routing. The pad-wrapped design has a separate mask and its own [full-chip comparison](../context-lvs/README.md).

## Replay

The stream was produced from `core-split`'s post-route state with the pinned physical flow. [Stream log](stream.log.gz)

```sh
G5_RUN_TAG=core-split-lvs-stream physical/g5/run.sh split \
    --with-initial-state /work/runs/core-split/55-openroad-stapostpnr/state_out.json \
    --from KLayout.StreamOut --to KLayout.StreamOut --hide-progress-bar
```

With the existing pinned `G5_PDK_ROOT` exported and Yosys and Docker available, replay the comparison from archived inputs. The LVS wrapper requires a fresh output directory.

```sh
replay=build/g5/core-lvs-replay
mkdir -p "$replay"
gzip -dc results/g5/core-lvs/rakshak_bench.gds.gz > "$replay/rakshak_bench.gds"
gzip -dc results/g5/core-lvs/rakshak_bench.pnl.v.gz > "$replay/rakshak_bench.pnl.v"
python3 physical/g5/export-schematic.py "$replay/rakshak_bench.pnl.v" \
    "$replay/rakshak_bench.cdl" --top rakshak_bench
(cd "$replay" && shasum -a 256 -c ../../../results/g5/core-lvs/input-sha256.txt)
physical/g5/check-klayout-lvs.sh "$replay/rakshak_bench.gds" \
    "$replay/rakshak_bench.cdl" "$replay/strict" rakshak_bench
```

For the negative control, apply the single line change in [mutation.log](mutation.log) to a separate reference CDL and use a fresh output directory. Check for both exit 1 and the explicit mismatch in the deck log.

A fresh local clone of `3e32ca0` on the same host reproduced the three input hashes, the strict match and the controlled mismatch. An earlier source-only replay omitted the required PDK environment variable. In the clean-clone replay the positive check completed before zsh rejected a reserved shell variable in the negative-control harness. The negative run completed in the same clone with the variable renamed. [Both comparison outputs](clean-clone.log.gz)

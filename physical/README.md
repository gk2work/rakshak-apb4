# Physical implementation

The G5 configs use the SG13G2 PDK and the LibreLane arm64 image recorded in the [G0 reference run](../results/g5/tool-pins.log). The run leaves its work under `build/g5`. Set `G5_PDK_ROOT` to the Ciel staging directory at PDK commit `89d42ee6d2fd9b50b86a1aada6fee6673c3e6008`. Set `G5_TEMPLATE_ROOT` to the IHP full-chip template checkout at `2c7d3b39580f9d165306a008608b8fb28c616a02` for padframe runs. The template supplies the bondpad LEF and GDS.

## Matched cores

`make g5-matrix` runs A, B, C, D and B-compact serially through nominal-RC post-route STA. It audits the mapped Q inventory, exercises the mapped netlists and writes a corner-by-corner CSV. The selected design parameter changes between runs. All cores share RTL interface width, absolute floorplan, platform, mapping flow, target clock and I/O conditions.

The APB clock period is 20 ns. External input arrival is 0–4 ns. Output delay is −0.5–4 ns. Input and clock transition constraints are 0.2 ns and 0.15 ns, clock uncertainty is 0.2 ns and output load is 20 fF. The PVT set is fast 1.32 V/−40 °C, typical 1.20 V/25 °C and slow 1.08 V/125 °C. The matrix records synthesis cell area and extracted timing. Power values are OpenSTA vectorless estimates using the same input-activity policy across all designs.

## Pad fixture

The chip wraps the split-SEC endpoint and adds a pad ring and a combinational bus direction signal. Clock and synchronous reset enter through dedicated input pads. Hold reset low across at least one rising edge before the first transfer.

| Pad group | Function |
|---|---|
| `CLK_PAD` | APB clock |
| `RESET_N_PAD` | Synchronous active-low reset |
| `REQ_PAD[11:9]` | PWRITE, PENABLE and PSEL, in descending order |
| `REQ_PAD[8:5]` | PSTRB[3:0] |
| `REQ_PAD[4]` | Maps to internal PADDR[31] for invalid-address tests |
| `REQ_PAD[3:0]` | Internal PADDR[3:0] |
| `DATA_PAD[31:0]` | Host drives PWDATA for writes. The chip drives PRDATA only during a selected read Access with reset released. |
| `RESP_PAD[1:0]` | PSLVERR and PREADY |
| VDD, VSS, IOVDD, IOVSS | Core and I/O supply pad pairs |

PADDR[30:4] and PPROT are tied to zero internally. All four implemented offsets and invalid-address behavior are observable through the fixture. The host releases the data bus before read Setup and waits through pad turn-off before driving the next write. The chip timing characterization uses 1 pF external load and the shared 50 MHz target. Package and board timing and supply integrity depend on the eventual physical test setup.

Run `physical/g5/check-pads.sh` for the pad functional simulation. Its PDK I/O models exercise bus direction, register access, sparse writes, reset and invalid-address completion. The [G2 contract](../docs/02-architecture.md) defines the full internal endpoint interface.

## Full-chip replay

The 1,720 µm square fixture uses the template bondpads and the SG13G2 pad library. It needs the pinned PDK and template roots. The following commands reproduce the recorded route and stream sequence in a fresh workspace.

```sh
G5_RUN_TAG=chip-split-r3 physical/g5/run.sh chip \
    --to OpenROAD.STAPostPNR --hide-progress-bar
G5_RUN_TAG=chip-split-r3-stream physical/g5/run.sh chip \
    --with-initial-state /work/runs/chip-split-r3/54-openroad-stapostpnr/state_out.json \
    --from Magic.StreamOut --to KLayout.Density --hide-progress-bar
physical/g5/adjust-fill.sh chip-split-r3-stream 6 8 9
physical/g5/check-drc.sh build/g5/chip-split-r3-stream-fill-6-8-9/rakshak_chip.gds
```

The flow keeps antenna, seal ring and density checking. The initial Magic fill exceeded the global density limits on M3, M4 and M5. The adjustment removes a deterministic sample of shapes on dummy datatype 22 from the separately generated fill overlay, merges that overlay with the sealed stream and reruns the original density deck. The direct geometry check takes the same filled stream and uses the pinned SG13G2 deck in deep mode with `no_recommended=true`, matching the PDK Tcl scope.

For LVS, reuse `/work/runs/chip-split-r3-stream-density-6-8-9/01-klayout-density/state_out.json` as the initial state and run `--from Magic.SpiceExtraction --to Checker.LVS` with a new run tag. The default extracts from DEF. Options `-c MAGIC_EXT_USE_GDS=true -c MAGIC_EXT_ABSTRACT=false` select transistor extraction from the actual mask. Review stage reports and the wrapper exit separately. The [G5 report](../results/g5/README.md) links the archived evidence.

Run the strict native comparison after exporting a CDL schematic from the powered netlist.

```sh
python3 physical/g5/export-schematic.py results/g5/chip/rakshak_chip.pnl.v build/g5/schematic.cdl
physical/g5/check-klayout-lvs.sh \
    build/g5/chip-split-r3-stream-fill-6-8-9/rakshak_chip.gds \
    build/g5/schematic.cdl build/g5/strict-mask-lvs
physical/g5/check-pad-models.sh
```

The native replay checks the LVS verdict and report in addition to the KLayout process status. The standalone pad diagnostic prints three comparisons against the original pinned CDL views. The [G5 mask diagnosis](../results/g5/lvs-diagnosis.md) records the current failures and the upstream evidence.

Run `physical/g5/audit-mask.sh build/g5/mask-audit` to replay the cross-reference summary and external metal-label checks from the archived GDS and LVS database. The script verifies the stream hash and checks one separated control and one intentional cross-layer short. [Scope and findings](../results/g5/lvs-diagnosis.md#mask-audit-and-signoff-inquiry)

The [standalone split-SEC core replay](../results/g5/core-lvs/README.md) runs strict LVS with the same deck and tap settings. Use the archived core stream and powered netlist with the `rakshak_bench` top.

Run `physical/g5/check-mask-connectivity.sh build/g5/mask-connectivity-replay` to compare routed terminal connectivity on the archived filled GDS, including deliberate open and short controls. Run `physical/g5/check-io-lvs-reference.sh build/g5/io-reference-replay` to reproduce the strict pad controls and the experimental tap syntax correction on the actual GDS. Both use the pinned environment. See the [metal evidence](../results/g5/mask-connectivity/README.md) and [strict references](../results/g5/pad-reference-trial/README.md).

For the G5 full-mask result, run `physical/g5/check-context-lvs.sh build/g5/context-magic-replay magic`, then `physical/g5/check-context-mutations.sh build/g5/context-magic-replay build/g5/context-mutations` and the metal connectivity check above. [Pinned inputs, pass conditions and detailed replay](../results/g5/context-lvs/README.md)

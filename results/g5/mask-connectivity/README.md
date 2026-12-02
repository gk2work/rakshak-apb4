# Final-mask metal connectivity

**VERIFIED, 2 December 2026.** KLayout read the same sealed, filled GDS hashed for the G5 DRC report. OpenROAD separately read the routed design database for expected connectivity and transformed LEF pin rectangles into chip coordinates. KLayout built a connectivity graph from Metal1 through TopMetal2 and the six intervening via layers, with fill and slit purposes included. At least one rectangle center per connected pin landed on a top-level metal component. Every observed component mapped to one expected net and every expected net mapped to one component. The 80,010 endpoints cover all connected instance and top-level terminals in the routed database, including the 52 package ports and all four supply nets. All 1,630 observed expected nets matched. [Endpoint-level evidence](endpoints.csv.gz) · [Archived DRC](../chip/drc.log.gz)

The `bondpad_70x70_novias` macro exposes the bond connection on TopMetal2. Probing all of its LEF access layers in the first run also hit lower floating fill geometry at 47 bondpad locations. The archived check probes TopMetal2 for this macro and retains every applicable metal layer for the I/O pad and standard-cell terminals. The [separate native-label audit](../chip/pad-metal.log) also checks that the 52 labels are present and distinct.

The geometry control compared flattened polygon coverage for all 32 definitions shared by the stream and the pinned I/O GDS, including the seven instantiated pad types and two internal via-cell definitions. Every compared layer had zero XOR area. The control covers polygons and their placements inside those definitions. GDS text and object metadata are outside this comparison. [I/O geometry comparison](io-geometry.csv)

Two in-memory mutations exercised the checker on copies of the archived layout. Cutting one Metal2 polygon split the two endpoints of `_0001_`. Connecting `DATA_PAD[0]` and `DATA_PAD[1]` with a TopMetal2 bridge merged their components. Both controls returned exit 1 with the targeted fault identified. No modified GDS was written. [Replay log](clean-clone.log)

## Replay

Set `G5_PDK_ROOT` to the pinned Ciel PDK root described in the [physical documentation](../../../physical/README.md). The wrapper verifies both input hashes and uses the pinned LibreLane image for OpenROAD and KLayout.

```sh
physical/g5/check-mask-connectivity.sh build/g5/mask-connectivity-replay
```

This diagnostic covers the interconnect represented by the routed database and the GDS metal stack at the sampled terminals. Device recognition, device sizing, contact-to-device paths, substrate paths and circuit equivalence through the extracted I/O devices remain obligations of strict LVS. [Strict pad and chip trial](../pad-reference-trial/README.md)

The contextual Magic/Netgen flow uses an ideal common substrate. An additional control inserted a TopMetal2 bridge between the real VSS and IOVSS pad locations in a scratch copy of the GDS. It merged the two expected nets and returned 1. This checks the specific metal fault that the device comparison's substrate abstraction cannot distinguish. The baseline retains physically separate metal components for both rails. [Ground-short log](ground-short.log) · [Observed endpoints](ground-short.csv.gz) · [Device-level comparison](../context-lvs/README.md)

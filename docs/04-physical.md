# Open-source physical implementation
Preferred starting point: https://github.com/IHP-GmbH/IHP-Open-PDK and https://github.com/IHP-GmbH/ihp-sg13-librelane-template (verify availability, supported revisions and documentation before use). Candidate tools: LibreLane/OpenROAD, Yosys, OpenSTA, OpenRCX, KLayout and PDK-supported LVS/DRC. Do not assume any particular tool/version works until smoke-tested.

1. Install pinned Linux environment/container, record architecture, tool versions and PDK git SHA; check licenses and disk/RAM.
2. Run official example from clean checkout; capture commands, logs, GDS and reports. Verify actual DRC/LVS decks, not just routing checks.
3. Set clocks, reset, IO constraints, utilization and corners; synthesize each baseline with equivalent functionality and constraints.
4. Floorplan, power grid, placement, CTS, routing, extraction, timing; document manual fixes. Verify setup/hold and unconstrained endpoints; use available corners and report omissions.
5. Assemble full-chip padframe, IO/power pads and necessary test access using official guidance. Check total die area <=5 mm²; distinguish core and die areas.
6. Run full-chip DRC and LVS using supported decks, record deck SHA and zero violations/matches. Record antenna, density, ERC and other MPW checks where available; clean DRC/LVS alone is not guaranteed foundry signoff.
7. Export GDS, netlist, constraints, reports, layout screenshot and build manifest. Estimate power with same activity assumptions; label estimated vs measured. No silicon measurements until fabricated.

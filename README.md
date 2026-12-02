# Rakshak APB4 design artifact

Rakshak is an APB4 register endpoint that corrects modeled single-bit storage upsets. The split SEC variant protects functional and diagnostic state in separate codewords. A successful write updates functional state on the APB completion edge. Under the modeled fault, each supported transfer completes on its first selected Access edge and the canonical state is restored at the next rising edge.

The SG13G2 pad-wrapped chip fits in 2.9584 mm² and meets 50 MHz at all three analyzed nominal-RC PVT corners. The archived filled mask passed the pinned main DRC, density and antenna checks. The full-chip Magic/Netgen comparison uses a documented substrate model. A separate metal check verifies physical ground segregation. [Verification](results/g4/README.md) · [Physical results](results/g5/README.md) · [Full-chip LVS](results/g5/context-lvs/README.md)

Relative to matched TMR, split SEC uses 34.6% less mapped cell area. Relative to compact monolithic SEC, split SEC uses 4.9% more mapped cell area and has greater slack on selected read paths. Compact SEC has stronger worst-case whole-core setup slack in the measured implementation.

## Reproduce

Use Bash, Git, Make, Python 3.12, a C++ compiler, shasum and Docker with Linux arm64 execution. Install the host simulation and formal tools shown in the [tool version record](results/g4/tool-versions.log). The physical scripts use the pinned Linux arm64 LibreLane image. Use a Git checkout when invoking the replay target.

```sh
python3.12 -m venv .venv
. .venv/bin/activate
python -m pip install -r scripts/replay-requirements.txt

# Stage the PDK using Ciel 3.0.0.
ciel enable 89d42ee6d2fd9b50b86a1aada6fee6673c3e6008 \
    --pdk-root /absolute/path/to/pdk --pdk-family ihp-sg13
git clone https://github.com/iic-jku/ihp-sg13g2-ams-chip-template.git /absolute/path/to/jku-template
export G5_PDK_ROOT=/absolute/path/to/pdk
export G5_AMS_TEMPLATE=/absolute/path/to/jku-template
make reproduce
```

The target checks the archive hashes, reruns simulation and standalone formal proofs, then verifies device LVS, reference mutations, metal connectivity and main DRC on the archived mask. Use the [G5 physical recipes](physical/README.md) to rebuild from RTL and regenerate timing. Praman is optional. The replay validates the published evidence scope independently of the MPW's run-specific acceptance.

## Review status

This is a privately staged candidate. Original design source is Apache-2.0 and original design documentation is CC BY 4.0. Publication awaits explicit approval. [License scope](LICENSE.md) · [Third-party provenance](THIRD-PARTY.md)

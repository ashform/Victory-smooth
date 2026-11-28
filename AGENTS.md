# Borrowed code and experiments

Keep `docs/patch-experiments.json` current whenever adapting external code or
testing a preset inspired by another fork. Record the upstream URL and exact
revision, our implementation branch/revision, and whether the change is
reference-only, experimental, rejected, or accepted.

Record what worked, what failed or regressed, what remains unproven, and why.
Explain adaptations and next improvements for this machine: Ryzen 5 7600
(6 cores / 12 threads), Radeon RX 7800 XT (16 GB VRAM), and 32 GB RAM.
Distinguish CPU benchmarks, memory cleanup counters, memory savings, visual
reports, and measured gameplay FPS. Results from another GPU or a frame
generation preset do not establish an improvement on this machine.

Preserve the confirmed executable, launch preset, and saves before an
experiment. Use isolated save copies for comparisons. Keep tools, temporary
files, caches and experiment evidence on E: where possible. Change one
feature at a time, or document why settings must be tested together. Never
close a running game forcibly to switch presets.

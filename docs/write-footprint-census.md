# A1 write-footprint coverage gate

29 November 2026. Original local analysis on
`codex/perf-write-footprints-20261129`, based on Main
`4176dfbfb088ff8e59bd79401c8b3e7ee329da07`.

**Result: do not deploy this first classifier as a performance patch.** It found
zero candidates in the cached compute corpus. Continue with A2 submission-plan
work; retain A1 as a read-only analysis tool. Broader typed/table/global write
analysis remains possible, but has not been implemented or disproved here.

## What was built

`victory-shader::write_footprint` analyzes original console IR without emitting
or changing DXIL, shader-cache formats, views, refresh reads, snapshots, write
declarations, publication or scheduling. A standalone `write_footprints` example
reads the existing local shader book and emits only hash/coverage metadata.

The initial supported class is nonspilled compute with direct root raw dword
buffer stores and conservative scalar/local-thread byte bounds. Indexed, typed,
narrow, atomic, global/spilled and unsupported effects remain Unknown. Input,
metadata and expanded-IR budgets limit analysis; backward branches are excluded
before the IR/structure passes. This is not a hardened parser for hostile input.

Bounds preserve inactive-lane values through the same old-register SSA input
and per-site guard used by lowering. Dword alignment is tracked separately;
odd or unproven offsets remain Unknown. Overflow/cycles/unsupported arithmetic
stay conservative. Candidate means original-IR coverage only: selected lowering,
root alignment, actual binding generations and dispatch conditions still need
reconciliation before any declaration could be narrowed.

## Measured coverage, not gameplay performance

Input: existing
`D:/GTA6-VIctory-Cache/combined-20261128/pipelines/known-shaders.bin`, opened
read-only. Its exact hash and source/tool hashes are recorded in the result.

- 19,102 recorded entries visited; 2,734 unique compute containers analyzed.
- **0 candidates**, 5 no-writes classifications; the rest Unknown or over budget.
- Only 48 compute programs declare direct descriptor/root UAV metadata, and
  all 48 have spilled parameters, outside this initial class. That form includes
  the structure-builder family normally disabled in our preset.
- Large/looping shaders, descriptor-table writes, typed/narrow stores and atomics
  are important unhandled classes. Counts and reasons are preserved in TSV/logs.

The shader book includes cached programs, not a dispatch-weighted street sample.
Non-compute stages were not analyzed. The 48-program observation does not prove
that every program is disabled or that broad declarations never cost normal
frames. It does establish no supported compute coverage for this prototype,
which makes a new gameplay comparison unjustified.

## Checks and preservation

13 focused tests passed: real encoded store widths/overlap, offset selection,
unknown kinds/effects, inactive-lane preservation, local thread ID times four,
unaligned/overflow fallback, malformed/oversized input and range containment.
Clippy passed for the library and census example. No full game build or gameplay
test was needed because no rendering path consumes this analysis.

Main and Confirmed executable hashes were verified. The original 1440p profile
was copied and canonical saves copied and verified before work. No game launch,
forced exit, rendering setting or save mutation occurred.

Evidence: `E:/GTA6-VIctory-Data/experiments/write-footprints-20261129/`:
`preservation.json`, `result.json`, `corpus-final.tsv`, `corpus-final.log`,
test/Clippy logs and earlier contradictory coverage passes. The desktop guide
and bottleneck catalog retain the result. See the
[architecture roadmap](base-architecture-roadmap.md) for the next candidate.

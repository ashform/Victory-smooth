# Confirmed graphics baseline

Main now contains the listed raw-view repair (`d831cd851f94e54415c2294fb2e73a3b04a3e7b8`) and native 1440p separate-interface fix (`34874805ba4e28d3af54d53ee6158d6f8b4e13df`). These are the exact graphics changes already validated in the user's play build. Tree appearance improved, and the user confirmed correct HUD size and no overlap. This does not establish that all foliage motion artifacts or older interior glitches are fixed.

The confirmed machine preset keeps `VICTORY_LIST_RAW_TWINS=1`, `VICTORY_UI_PLANE=1`, `VICTORY_OUTPUT=2560x1440`, `VICTORY_RENDER_SCALE=1.0`, `VICTORY_SECTION_MB=2`, `VICTORY_SECTION_MIN_MB=1024`, Series X, and the existing separate 3840x2160 interface. Mirror windows retain their original 4096 KiB geometry with tails off. Individual comparison controls remain off.

Preserved executable: `E:/GTA6-VIctory-Data/build/ui-1440p/diag/victory.exe`, SHA-256 `E1BFA15AF99392FFA5315FADD543117019CBC4E5FBDACEA3EC81145683695B20`. Confirmed launcher: `scripts/Play-Local.ps1 -Build Confirmed`; the older `D:/GTA6-xbox/target/launch-1440p-test.ps1 -Resolution 1440p` also selects it. This preserved executable matches 34874805 source. Main subsequently gained optional descriptor-copy batching in e659d7ae; the local Main launcher enables that patch while Confirmed retains this executable.

Pre-tree-promotion main is retained as `codex/backup-main-before-tree-20261128` at `72acd508c3d51cecf1e7e4f2e9e8e76993011441`. The preferred newer graphics-only source rollback is `codex/backup-main-before-descriptor-merge-20261128` at `08648095c24354a42943afe045f338ab97322647`. The six-patch cumulative experiment remains separate. See `patch-experiments.json` for outcomes and `project-state.json` for desktop guide/build/launch records.

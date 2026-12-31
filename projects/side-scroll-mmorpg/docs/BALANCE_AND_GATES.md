# Balance calibration and release gates v0.2
DESIGN / 2026-12-31. Arithmetic check only; no runtime tests or telemetry.

## XP arithmetic
Existing PROGRESSION formula clarified: round the final product to integer. Calculated cumulative XP requirements and mean XP/min ranges for initial time goals:
| Level interval | Total XP | Minutes target | Required average XP/min |
|---|---:|---:|---:|
| 1→2 | 83 | 0.5–1 | 83.0–166.0 |
| 1→10 | 2775 | 10–15 | 185.0–277.5 |
| 1→30 | 62259 | 60–120 | 518.8–1037.7 |
| 1→60 | 596827 | 300–600 | 994.7–1989.4 |
| 1→100 | 3837643 | 900–1800 | 2132.0–4264.0 |
The first level needs 83 XP. With 20 XP per seedling, 5 kills or an earlier quest objective reward are needed; first reward includes kill XP but first level target requires ~5–10 kills/min or quest milestones. Q01/Q02 total 400 XP + 3×20 + 4×32 + boss160 = 748 XP before incidental kills; enough for level 5 (not Lv10). Permanent first advancement therefore extended route; trial skills used in 5–10min P0. Reaching Lv10 at target pace needs additional efficient hunting/quests, calibrate real XP/min and adjust reward table instead of padding route. Do not mislabel P0 as full first advancement completion.
Early sample damage from COMBAT_AND_JOBS uses actual arithmetic, not simulated fights. Boss HP 650 and target 45–90s imply effective DPS 7.2–14.4; if combat uptime makes DPS much higher, raise boss HP or adjust mechanics after measured route; never force artificial invulnerability to meet timer. First upgrade +1 costs 20g/1 shard, Q01 guarantees 30g and 1 shard. P0 first spend possible without RNG.

## Milestones / stop gates
- D0–D4 initial coherent design draft now covers all main domains; not a full content catalog or final balance.
- T0: discover real 2D Roblox references (Pixel Quest discovery lead: https://www.youtube.com/watch?v=5NdsrZz_0t0 , creator claims not independently playtested; Blox Fruits/Arcane Odyssey progression refs). Inspect actual Roblox play and record motion/camera/UX/loop, no copied assets. Verify official platformer template/input/GUI and reuse candidates.
- T1: compare 2D renderer candidates, two clients and low-end target device; official ImageLabel sprite sheets via ImageRectOffset/ImageRectSize https://create.roblox.com/docs/reference/engine/classes/ImageLabel ; SurfaceGui face layers https://create.roblox.com/docs/reference/engine/classes/SurfaceGui ; actual visual/physics feasibility unverified. Select toolchain based on Studio environment, not assumed.
- T2: art pipeline proof: one character idle/run/jump/attack with layered equipment two variants, two enemies, one modular tile set and parallax, FX/UI; import/licensing and consistency. Compare approved image only for direction, don't use as game background. Preserve assets and source files, metadata and original reference images when available.
- P0a: greybox movement/camera route (hub and 3-level field, two clients). P0b: one class feel/two monsters/quests/first equipment/upgrade/miniboss. P0c: real art, mobile, authoritative persistence and error/route replays; no expansion if failure. Extended first-session P0d: level10/permanent advancement. Use named anchors and actual geometry first.
- P1: expand same region, second class contrast, map transition, save/migration, boss replay and reward. P2: additional regions and party features only after art production and per-map cost proven. Trade/guild/BM gated independently; do not block core testing on them.
- Release candidate: test publish, actual 2+ clients, target mobile, persistence/teleport, exploit and duplicate reward testing, accessibility/localization, current policies, analytics baseline. Quality gate before content quantity.

## Tests to implement later
Catalog validation, XP monotonicity and integer costs, skill ownership/phase/generation, attack hit count, dead target, map transfer, stale offer and lock, max inventory, pending roll/rejoin, repeated receipt/reward, loss of connection and recover. Balance sim player archetypes 15/60/180 min/day, separate active time, quest one-time vs repeat, opportunity cost and source/sink; no live data yet. Build logs and Studio evidence required for verified status.

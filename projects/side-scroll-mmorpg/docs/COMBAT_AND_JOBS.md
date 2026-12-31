# Combat and jobs v0.2
DESIGN — 2026-12-31. Numerical settings are first-playtest targets, not empirical findings.

## Movement and feel
True 2D visible game: X horizontal, Y vertical, fixed depth for simulation. No free-camera movement, no visible Roblox 3D avatar. Ground/air/ladder/knockback/dead states explicit. Left/right accelerate rapidly, stop promptly; jump height and horizontal reach measured before map layout. Down+jump drops through only tagged one-way platforms, ladder up/down snaps to anchor; ladder exit, head collision, ledge landing, moving-platform exclusion in P0. No generic stamina preventing normal movement. Base jump plus class movement skill; mobility never allows bypass of sealed story gates. Optional hold-to-repeat main attack (only while actively holding, normal cost/cooldown); no unattended auto farming.
Camera tracks X with dead zone and gentle facing look-ahead, Y follows platform transitions without jitter. Visible width target 22–30 character heights, adjustable after actual device review; avatar height target 6–9% of playfield height (aspect-dependent, measure both). Keep danger visible; no action hidden under mobile buttons. Camera shake opt-out.
P0 animation actions: idle/walk/run/jump ascent/fall/land/ladder/attack/skill/hit/death; equipment layers follow same frame/socket definition. Facing mirroring exceptions for asymmetric gear.

## Combat contract
States: neutral → startup → active → recovery → neutral, with per-skill allowed cancel windows and jump/air/ladder rules. Skills declare stable ID, class/advancement, level requirements, resource cost, cooldown group, startup/active/recovery, shape/range in gameplay units, max targets, hit times and coefficients, movement lock, cancel policy, VFX/SFX and animation IDs. Server validates current character/map instance, position, skill ownership, cooldown, alive/stun state and resource; schedules hit against server spatial index or equivalent engine query. No client damage/target list authority. Unique attack sequence + hit index + target generation prevents double hit. Attacks cancel on death/map change; accepted delayed projectiles/summons own separate lifetime policy. Inputs can predict animation immediately, confirmation reconciles cost/damage/cooldown; no client-predicted reward. P0 no PvP/friendly fire.
Use short buffer (candidate 100 ms), normal attacks around 0.4–0.6 s cycle; normal attacks respond immediately with animation, strike at ~0.12 s candidate; skill-specific exceptions. Target server hit window must match animation; impacts use audio, sparks, damage numbers, small recoil and optional local hitstop. No whole-server freeze. Hit reactions never perma-stun bosses, boss displacement immune. Contact damage per-enemy/player interval plus global post-hit invulnerability (~0.8 s candidate), telegraphed boss attacks distinguish protected vs explicitly piercing. No damage while in town.
For high density, damage labels aggregate visually at user option, not actual hit logic; cap remote visual VFX and reduce others' effects; combat telegraphs are never hidden. Non-crit/crit readable, reduced flashes option.

## Damage model — integer HP and safe numeric domain
Let P = main stat, S = secondary stat, A = weapon/gear attack including flat bonuses. Initial B = (4P+S)×A/100. Per hit: floor(B × skill coefficient × (1+damageBonus+bossBonus if target is boss) × finalDamageMultipliers × defenseMultiplier × critMultiplier). Noncritical multiplier=1, critical multiplier=1.35+critDamageBonus; critical probability clamped [0,1]. IED = 1-product(1-source) per validated source [0,1]; target defense reduction d in [0,0.95] for initial content; defenseMultiplier=max(0.05,1-d×(1-IED)). On valid nonimmune hit minimum 1; immune hit 0. Skill coefficient specified PER HIT, not total. No independent random damage spread in P0. All stat inputs finite and bounded by catalog; enforce safe integer limits, no negative HP, invalid values reject; no overflow. Final damage multiplier sources grouped by ID to prevent duplicate stacking. Boss HP shields/phases separate from ordinary defense; distinct immunity indicator.
Sample: P=25,S=4,A=20 → B=20.8; basic coeff 1 vs d=.10 →18; skill 1.6 coeff →29; crit basic →25. Target 40–60 HP gives 3–4 basic hits or 2–3 skill hits in early prototype, subject to actual starter equipment. TTK targets: ordinary same-tier 1.5–3 s initially, strong AoE 1–2 casts for several mobs after growth, elite 10–25 s, P0 miniboss 45–90 s. Boss DPS targets calibrated from real attack uptime, not standing dummy only. Death: normal field respawn at safe anchor, no XP/item loss; boss attempt uses lives.

## Launch class profiles
Five representative branches planned, all can solo; supports improve party but are not mandatory. First advancement Lv10 chooses family, second Lv30 locks branch; each family has an immediately available core and mobility. Lv60 expands mechanics, Lv100 signature burst. Later branches remain in PROGRESSION.md.
| Family / branch | Resource / movement | Basic and farming | Distinctive boss loop |
|---|---|---|---|
| Warrior / Sword adept | MP + resolve / double jump & dash | sweeping close slash, upward arc | generate resolve then spend on heavy cut, guard timing |
| Mage / Flame weaver | MP / short directed blink | flame projectile, expanding flame field | stack embers then ignite; mana and positioning |
| Archer / Ranger | MP + focus / aerial leap | piercing shot, spread volley | hold sightline and consume focus on marked target |
| Rogue / Twinblade | MP + shadow marks / rapid step | short multihit blades, shadow strike | mark then detonate; short evasion, high frequency |
| Artificer / Gunner | ammo/reload + MP support / recoil jump | line shot and bomb | deploy turret, manage reload and overheat window |
No class exclusivity to a necessary healing or damage role. Resource spent server-side. All five should demonstrate different motion, reach and rhythm, not reskins.

## P0 sword kit
Temporary novice basic cut available Lv1; trial slash and movement unlocked by short tutorial before permanent Lv10 advancement. P0 early session validates trial skills; permanent first advancement checked in an extended route, not forced into 5–10 min.
| Skill ID | Role | Candidate timing | Candidate damage | Cap |
|---|---|---|---|---|
| novice_cut | basic | .12 startup/.08 active/.30 recovery | 1.0× per hit | 2 |
| trial_sweep | farming | .14/.10/.32, CD .8 s, 3 MP | 1.6× | 4 |
| trial_step | mobility | .18 movement, CD 2.5 s | none | 0 |
| trial_arc | vertical AoE | .22/.12/.40, CD 5 s, 8 MP | 2× | 6 |
Lv10 warrior counterparts use same action roles and become permanent, trial versions removed atomically to prevent duplicate effects. Start MP 60, natural regen 1/s outside combat and 0.5/s during combat as tuning candidate, potion starter supply. Range defined after H=avatar height calibration, basic 1.2H, sweep 2H, arc ±1.5H horizontal and +1.5H vertical; collision with solid geometry respected. Enemy attacks: small contact creature + ranged wind-up creature, elite combines avoidable ground sweep and summon/warning. Actual hit feel before adding more skills.

## Input and HUD
PC remappable keyboard, default arrows/A-D, Space jump, down+Space drop, Z basic, X/C/V/B skills, nearby NPC key E, inventory I. Touch: horizontal control, jump/drop context, basic, 4 prominent assigned skill buttons and a second utility palette, tap interaction; never require multi-key chords. Input focus while chatting/menus cannot trigger combat. All cooldowns, HP/MP/XP visible; combat screen cannot be obscured by quest log; desktop HUD and mobile reflow separate views same state. Gamepad mapping before advertised support.

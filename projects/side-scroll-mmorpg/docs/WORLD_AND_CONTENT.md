# World, quests, enemies and bosses v0.2
DESIGN — thematic original names are working names, not finalized lore or coordinates.

## World structure
Original world provisionally called the fractured archipelago; ancient sky arteries feed magic through forests, mines and cities. A failed renewal cycle produces dangerous creatures and broken transport routes. Player joins a frontier guild, restores regional routes and discovers what destabilized the world. Story optional and concise; no reuse of MapleStory names, character likenesses, story, map tiles or exact maps. Map progression is region unlock + level recommendation, not forced linear corridor.
| Region ID / working theme | Lv | Spatial grammar | Enemies and boss candidates |
|---|---|---|---|
| R01 Windroot frontier | 1–20 | broad low platforms, roots, ladders | seedling, moss crawler, thorn beetle, old root sentinel |
| R02 Cinder quarry | 20–40 | shafts, stone terraces, ore lifts | dust bat, ore crab, furnace hound, kiln titan |
| R03 Frostglass basin | 40–60 | ice bridges, caverns, vertical drops | frost hare, glass mite, ice guardian, mirror beast |
| R04 Resonant archives | 60–80 | ruined halls, alternate levels, moving gates later | ink wisp, rune automaton, fractured knight, archive keeper |
| R05 Astral terrace | 80–100 | floating walkways, long jump routes, portal branches | star ray, prism beast, winged construct, celestial warden |
Later regions follow level bands; do not generate before quality gate. Full initial release candidate ~30 maps across regions, including hubs and combat fields counted separately in catalog (GDD 30 hunting maps target, not exact map count; may require >30 total). Each region has hub, 4–6 ordinary hunt maps, advanced/secret route, boss entry; design after P0. Same-level map variants offer short tight loop vs spacious ranged loop; not every monster strictly unique, but behaviors and environment differ. No paid fast-travel advantage required.
Map data: ID, region, level band, bounds, anchors, collision/platform topology, camera limits, background layers, portal target anchor, encounter slots, spawn groups, safe zones. Validate bidirectional travel unless intentional one-way with return route. Same server transition favored for adjacent maps; loading/failed transfer safe return. World map shows discovered nodes/requirements and route; mini-map shows player, exits, objective, selected NPCs. Portal interaction prevents accidental midcombat transition; invulnerability ends once movement/attack or brief grace timeout.

## P0 spatial plan (relative, no absolute coordinates before Studio calibration)
H=visible avatar height; calibrate actual collision capsule, jump reach Jv/Jx, camera visible dimensions and touch view first. Hub compact width 12–18H candidate, field 24–35H and 3 levels; routes must be reachable by basic jump/ladder before mobility skill. Platform separation below measured Jv with safety margin, intentional one-way drop path; keep core circulation left-right loop with ladder at one end and jump chain at other. No camera clipping at edge or impossible falls. All props visual-only unless explicit collision.
| Element | Named anchor/relationship | Role / clearance |
|---|---|---|
| spawn | HubCenter | clear landing and camera, visible first NPC |
| guide | HubCenter toward FieldGate | accept tutorial without detour; approach from either side |
| quartermaster | HubCenter opposite FieldGate | reward/equip/first upgrade, safe queue room |
| return portal | FieldGate, field entry on safe floor | both directions, no enemies at landing |
| floor creatures | FieldLower, away from Entry | readable first hit, open escape route |
| ranged creature group | FieldMiddle and upper branch | ladder/jump accessible, no blind projectile at entry |
| ladder/drop | FieldLower→Middle→Upper anchors | stable alignment, safe exits, no decoration obstruction |
| mini-boss gate | FieldFar landmark | gated by quest, safe return, arena warning visible |
| boss reward | ArenaExit | claim and return to hub; not obscured by loot/VFX |
P0 section order: safe hub/spawn → field collision and route → first creature → middle/upper platform → boss chamber → art pass → repeat route. Boss chamber can be same Place/instance for P0 with isolated encounter; not count as second region. Player-facing objects ≥5 require actual measured placement table with footprint/clearance before placement. Camera capture from arrival, both platform levels, combat corners, boss telegraph and NPC. No freecam approval.

## First quest route
Q01 Frontier inspection: spawn → guide → kill 3 seedlings → collect guaranteed practice blade from quest (or inventory inbox) → use sweep trial. First attack <30 s, first reward <60 s. Q02 Root trouble: kill 4 crawlers across levels, learn step/drop, upgrade once at quartermaster, then enter mini-boss chamber and defeat sentinel. Target total 5–10 min incl. return. Level 10 advancement remains extended 10–15 min target; no fake unlock by changing account level in P0. Quest XP candidate Q01=120 Q02=280 split into objectives/claim, one-time account/character flags as appropriate. Quest state locked/available/active/claimable/complete; only server-authenticated events progress, no double claim, death/rejoin resume. Tracking chooses one main and limited side quests, optional map marker, text skip; no long text before first attack.

## Enemies and boss design
Enemy A seedling: HP 45, touch dmg 6, XP 20, gold 3; short patrol and hop; readable silhouette, no long stun. Enemy B moss crawler: HP 80, projectile 9 after .7 s warning, XP 32, gold 5; patrol, avoid ledge falling, shots can be dodged by jump/reposition. Stats baseline candidate from combat model, scale only after measured TTK. Spawn respawn 5–8 s with safe distance from players, per-map cap measured; no unlimited spawn or rewards from stale entity. Initial ecology: short visible waves, fast rejoin route. Enemy state idle/patrol/alert/windup/attack/recover/hurt/dead; each life generation unique. P0 boss old root sentinel: solo HP candidate 650, XP 160, 40g+one seal+guaranteed reward once, max 3 lives. Attacks: horizontal sweep telegraph .8s, root pillars targeted with visible safe gaps 1s, occasional seed adds, below 50% alternates faster pattern with no unfair overlap. First boss TTK aim 45–90 sec; tune HP after observed effective DPS; strong gear can shorten but no mandatory unskippable long cutscene. Boss practice unlimited, progression reward once/eligible reset later. Retry returns to safe entrance. Multiplayer boss phase later: 1–4 players initially, HP scaled from 1+0.65×(n-1) candidate fixed at pull; disconnect does not rescale midfight, no late join after pull except verified reconnect. Boss reward eligibility activity/damage/support and presence, not final hit; per-encounter idempotent claim.
Boss ladder: early learn one telegraph, regional mix positioning/verticality, endgame multi-phase coordinated patterns. Boss clear/wipe state machine; active effects disposed, summons owner-bound, no duplicate timers/claims. No unfair overlap with mobile HUD or hidden behind FX.

## Repeat content
Short XP dungeon 5–8min with limited bonus claim, repeat practice optional; tower timed personal record, no mandatory power; elite random event with participation rewards; field rune activated by simple interaction with short cooldown, no CAPTCHA-like tedious mechanic. Daily/weekly optional objectives share reward budget per eligible progression tier, weekly catch-up prevents forced daily login. Region reputation/late-game relic material from multiple gameplay modes. Quest/monster compendium, titles and hidden routes reward exploration. Seasonal maps and mini-games only after core loops validated.

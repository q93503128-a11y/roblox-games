# Technology and P0 plan
P0 기술 체크포인트 / 2026-12-31. 사용자가 준비한 빈 `Place1`을 Studio MCP로 확인했다. Studio DataModel은 아직 저장 경로와 PlaceId가 없는 상태이며, 실제 클라이언트 플레이는 MCP 접근 오류로 검증되지 않았다.

## 1. 2D 구현 비교 및 현재 선택
A: 3D 충돌체와 물리, 측면 카메라, 2D sprite 표시를 결합한다. B: 서버가 2D 좌표 규칙을 계산하고 클라이언트가 GUI로 그린다.

| 기준 | A: 3D 물리 + 2D 표현 | B: 2D 좌표 시뮬레이션 + GUI |
| --- | --- | --- |
| 2D 화면 | 월드 깊이, 가림 순서, 카메라 정렬을 계속 관리해야 한다. | GUI 레이어와 위치를 직접 통제해 2D 화면을 유지하기 쉽다. |
| 발판·사다리 | 물리 충돌은 엔진을 쓰지만, 한 방향 통과와 사다리 상태는 추가 규칙이 필요하다. | 착지, 한 방향 통과, 사다리를 같은 좌표 규칙으로 계산한다. |
| 멀티플레이 | 캐릭터 물리 복제를 활용할 수 있으나 스프라이트와 충돌체 동기화가 필요하다. | 서버 권한 규칙은 명료하지만 입력 제한, 스냅샷, 예측과 보간을 직접 관리한다. |
| 모바일·성능 | Roblox 월드 렌더링을 사용한다. 2D 깊이 고정과 UI 배치 확인이 필요하다. | 터치 UI와 화면 배치가 직접 제어되지만 GUI 개수와 네트워크 갱신을 실측해야 한다. |
| 유지보수 | 엔진 물리를 활용하고 표현 계층을 추가한다. | 수학 규칙이 결정적이고 테스트하기 쉽지만 월드 편집·충돌·카메라를 직접 유지한다. |

현재 프로토타입 선택은 B다. 의도한 결과가 명백한 2D 화면이고, 발판과 사다리 규칙을 평면 좌표로 고정하기 쉽기 때문이다. 성능과 MMORPG 확장성은 아직 검증하지 않았다. A와 B를 동일한 실제 클라이언트 route로 비교 실행하지 못했으므로, 이는 3D 방식이 실패했다는 결론이 아니다. 현재 파일에는 B의 서버 시뮬레이션과 GUI 표현이 있다.
2D 캐릭터 자산은 몸/머리/헤어/상의/하의/모자/무기/망토 레이어와 공통 animation frame/socket/방향 규칙을 실험한다. 생성 일러스트를 전체 프레임으로 직접 재생성하는 방식은 장비 조합 확장에 부적합. tile/segment, sprite atlas, frame ID, pivot, hitbox/visual separation, license/import record 필요. 원본 시안 파일은 별도 업로드 후 프로젝트 assets/reference/에 보관; 현재 문서에는 이미지 바이너리 없음.

## 2. Authority / multiplayer
클라이언트는 이동/공격/상호작용 intent, 예측 시각 연출과 HUD. 서버는 위치의 유효성/전투/XP/드롭/인벤토리/화폐/강화/퀘스트/거래/구매 결과 권한. 쿨다운, 거리, 상태, 타입, 값 범위, 소유권, 요청 rate limit 검증. PvE 파티 보상은 player/encounter/reward 식별자 기준 중복 방지.
계정 및 캐릭터 데이터 분리, schema version, session lock, autosave, 재접속/서버 이동/크래시 정책. 영구 상태는 DataStore 후보, 크로스서버 임시 채널/매칭 상태는 MemoryStore 후보. 단일 Experience 안 인접 맵 전환, 채널/지역 분할과 보스 reserved server는 실제 부하/텔레포트 실패 테스트 후 결정. 거래소는 별도의 거래 journal, escrow, 재시도/복구/중복 방지 검증 이전에 출시하지 않음.

## 3. Content schema
명시적인 stable ID 기반 catalog: Region/Map/Platform/Portal/Spawn/Monster/Skill/Class/JobAdvancement/Item/LootTable/Quest/Boss/Recipe. 스킬과 아이템은 데이터로 반복 정의하며 직업별 독자 기믹만 별도 모듈. 유효한 ID 참조, 수치 범위, 드롭/퀘스트/포탈 연결, 중복 ID 자동 검증. 경제 source/sink 시뮬레이션 및 XP/TTK 튜닝 데이터 분리. UI 텍스트는 localization key 사용. 소스/실제 Studio 상태가 문서보다 우선.

## 4. P0 scope — 5~10분
한 작은 마을, 한 3층 사냥터(추가 맵은 통과 이후), 적 2종, 엘리트/미니보스 1종, 검술사 계열 하나의 기본 공격/주력/이동/광역 스킬, 6~12개 loot, 퀘스트 2개, 최소 인벤토리/장착/HP/XP, 첫 레벨업 및 시험판 기술 보상(영구 Lv10 전직은 별도 P0d 확장 경로). 목표는 전투와 이동, 보상, 장비 변화의 실제 재미 검증이지 수량이 아님. 저장 및 2인 동기화는 P0에서 핵심 route 안정성을 별도 단계로 확인. 거래/길드/대형 월드/BM 제외.
배치: 실제 floor/plane bounds, spawn, avatar 규모, camera scale/FOV, 발판/사다리 도달거리 확인 → named anchors → layout/placement table → greybox → visual pass → 같은 route replay. Godbase map rules 적용.

## 5. P0 acceptance
1. clean boot, 프로젝트 원인 unexpected runtime error 0.
2. 정상 스폰 → 이동/점프/사다리/발판 이동 → 첫 적 → 보상 → 장착/스킬 사용 → 미니보스 → 귀환/다음 목표.
3. hit timing·VFX·판정 일치, 적 telegraph, 사망/부활, 중복 처치 보상 없음.
4. 실제 PC 및 모바일 입력/UI, 2인 상태/전투/이탈/재접속, 저장 실패 및 rate-limit 검증.
5. gameplay-camera screenshot 비교, 반복 가능한 2D 에셋의 실제 production fit. placeholder를 완성 아트라 하지 않음.
6. 저사양 모바일 성능 baseline: frame rate, memory, hitch, VFX/적 수. 구체적 예산은 실측 후 고정.
7. P0 완료 전 두 번째 지역/수십 직업 추가 금지.

## 6. Toolchain
Godbase ACTION_RPG_OPEN_WORLD recipe를 가까운 장르 출발점으로 적용(2D MMORPG 전용 recipe는 현재 확인된 matrix에 없음). 최초 체크포인트는 Studio MCP에 소스를 직접 주입했지만, 2026-12-31 후속 작업에서 코드 정본은 Git 파일로 두고 Studio MCP는 inspect/playtest에 사용하는 Rojo + Studio MCP + Git workflow를 선택했다. Studio Script Sync는 Studio 중심 편집과 양방향 코드 동기화에 적합하고, Rojo는 project tree를 코드 파일과 함께 재현하고 sourcemap/build/serve CLI를 제공한다. 이번 요청에서 파일시스템 코드 정본과 재현 가능한 CLI 사용을 요구했으므로 Rojo를 선택했으며, 실제로 소유하는 트리는 네 코드 인스턴스로 한정했다. 프로젝트별 소스 경로는 `../default.project.json`에 정의했다. 기존 Workspace 및 Studio 제작 에셋은 Rojo 소유 범위에서 제외한다.

저장소 루트 `rokit.toml`은 Rojo 7.6.0과 Selene 0.30.1을 고정한다. 2026-12-31 현재 Rokit 1.2.0, Rojo 7.6.0, Selene 0.30.1, Luau LSP 1.71.0, StyLua 2.6.0이 실행된다. Rokit/Rojo/Selene/Luau LSP는 사용자 `.rokit\bin`에 있고 사용자 PATH에 추가되어 있다. 이 세션은 설치 후 PATH를 다시 읽지 않아 명령 실행 전 PATH를 프로세스에 추가했다. Luau LSP의 Roblox `globalTypes.d.luau`는 1.71.0 공식 repository tag에서 가져오고 Git blob SHA `a7d51cf0d830e849a0ec3f7c09a48e69cd39e52d`로 확인했다. Selene Roblox standard library도 `selene update-roblox-std`로 생성했다.

동기화 보호 설정은 Rojo 7.6.0 [실제 project.rs 소스](https://github.com/rojo-rbx/rojo/blob/v7.6.0/src/project.rs)를 따른다. `$ignoreUnknownInstances=true`면 Rojo가 모르는 Studio 인스턴스를 남겨 두고, `false`면 제거할 수 있다. 그래서 DataModel root 및 ReplicatedStorage, ServerScriptService, StarterPlayer, StarterPlayerScripts에 `true`를 명시했다. Studio 자산 보존을 확인하기 전에는 live sync를 시작하지 않는다.

재현 명령은 프로젝트 폴더에서 실행한다.

```powershell
rojo sourcemap default.project.json --output sourcemap.json
$defs = Join-Path $env:USERPROFILE '.rokit\bin\luau-lsp-1.71.0\globalTypes.d.luau'
luau-lsp analyze --platform roblox --sourcemap sourcemap.json --definitions "@roblox=$defs" prototype
selene prototype
stylua --check prototype
rojo build default.project.json --output "$env:TEMP\side-scroll-mmorpg-smoke.rbxlx"
rojo serve --port 34873
```

이 Windows 저장 경로의 한글 폴더에서 Luau LSP 1.71.0 CLI는 CWD를 잘못 읽었다. 임시 `subst Z:` ASCII 드라이브 별칭 아래에서 위 analyze 명령을 실행하면 해결된다. 분석 후 `subst Z: /D`로 별칭을 제거한다. `rojo plugin install`은 `%LOCALAPPDATA%\Roblox\Plugins\RojoManagedPlugin.rbxm`에 설치한다. 연결 주소/포트와 현재 MCP 검증 가능 범위는 Section 12에 기록한다. `.gitignore`는 생성되는 `sourcemap.json`만 제외한다.

상세 P0 공간/보상은 WORLD_AND_CONTENT.md 및 COMBAT_AND_JOBS.md, 단계별 검증은 BALANCE_AND_GATES.md 참조.

## 7. Earlier Studio MCP checkpoint (historical; superseded by Section 10)
- Studio MCP가 확인한 DataModel은 `Place1`이며, 빈 Baseplate에서 시작했다. Studio Edit DataModel에 `WorldConfig`, `WorldSimulation`, server Script, client LocalScript를 주입했다. `WorldConfig` 소스는 Edit DataModel에서 단일 사본으로 정리했다.
- Play 시작 MCP 호출이 응답 완료되지 않았다. Studio 상태 조회는 `Play`와 Server/Client DataModel을 보여 주었고, 종료 호출은 `Start play hasn't finished yet`를 반환했다.
- Client `execute_luau`는 `DMN_ID_PLAYCLIENT failed - Target is not reachable`로 실패했다. 앞선 screenshot 및 keyboard input MCP 호출도 같은 대상에 도달하지 못했다. Console output 조회는 비어 있었다. MCP 연결 문제의 근본 원인은 확인되지 않았다.
- Server `execute_luau`에서 순수 `WorldSimulation` 모듈의 5개 경로를 확인했다: 점프 후 중간 발판 착지, 한 방향 발판 아래 통과, 사다리 상단 도달, 오른쪽 경계 clamp, 좌회전. 모두 통과했다. 테스트는 Config 값을 별도 표로 주입했으므로 전체 게임 부팅/스폰을 증명하지 않는다.
- 초기 Config 주입은 기존 Script에 빈 문자열 편집이 삽입되어 소스가 중복된 것이 원인이었다. Edit DataModel 소스는 고쳤지만, 실행 중 Play DataModel은 재시작이 막혀 있어 수정본으로 다시 부팅하지 못했다.
- 따라서 정상 스폰, 실제 2D 캐릭터 표시, 입력 이동, 실제 점프/착지, 카메라, 화면 캡처는 미검증이다. `stylua --check projects/side-scroll-mmorpg/prototype`는 통과했다.

## 8. Earlier CharacterAutoLoads analysis (historical; Section 10 records the later test)
- [Roblox `Players.CharacterAutoLoads` 문서](https://create.roblox.com/docs/reference/engine/classes/Players)는 `false`일 때 플레이어 캐릭터가 자동 생성되지 않는다고 설명한다. [Player `LoadCharacterAsync()` 문서](https://create.roblox.com/docs/reference/engine/classes/Player)는 수동 캐릭터 생성 방법을 제공한다. 현재 server source는 `CharacterAutoLoads = false`를 설정하지만 `LoadCharacterAsync()` 호출은 없다. 서버 초기화가 그 줄까지 성공하면 일반 `Player.Character`는 만들어지지 않는다는 소스 수준 문제는 확인됐다.
- 이번 실행 세션에서 Server MCP가 읽은 값은 `CharacterAutoLoads=true; players=0; PrototypeNet=false; PrototypeAnchors=false`였다. `PrototypeServer`는 Config를 require한 다음에야 `CharacterAutoLoads=false`를 설정하고, Remote와 앵커는 그 뒤에 만든다. 실행 중 DataModel의 중복 Config 모듈이 로드에 실패했으므로, 관찰된 Play 정지와 Client 접근 실패는 `CharacterAutoLoads=false` 설정에 도달하기 전에 이미 발생했다. 이 실행에서 해당 설정을 MCP 실패의 원인으로 확정할 수 없다.
- MCP 증상은 DevForum에 기록된 Studio 버그 사례와 일치한다: [Play lifecycle 실패와 빈 Baseplate 재현](https://devforum.roblox.com/t/assistant-updates-studio-built-in-mcp-server-and-playtest-automation/4474643?page=5), [Play-mode 도구의 `Target is not reachable`](https://devforum.roblox.com/t/studio-mcp-play-mode-tools-fail-with-target-is-not-reachable-on-vscode/4648112). 현재 Studio 버전은 MCP에서 확인되지 않았으므로 특정 버전 회귀라고 단정하지 않는다. [공식 Studio MCP 문서](https://create.roblox.com/docs/studio/mcp)는 Play 도구를 설명하지만 캐릭터가 없을 때 Client 브리지가 멈춘다는 조건은 명시하지 않는다.
- 별도 Baseplate 비교는 수행하지 못했다. 연결된 Studio가 `Place1` 하나뿐이고, 대상은 저장되지 않은 채 Play lifecycle가 멈춰 있다. 다른 place를 열려면 현재 place를 닫아야 하는데, MCP 문서는 미저장 변경을 닫을 때 사용자 저장 대화상자가 필요할 수 있다고 한다. Computer Use 금지 조건에서 이 상태를 닫지 않았다.
- 이 근거만으로 캐릭터 로딩 코드를 추가하지 않았다. 깨끗한 place와 수정된 프로토타입에서 같은 Play·Client·캡처·종료 호출을 비교할 수 있을 때, 캐릭터 유무를 분리해 재검증한 뒤 숨김 캐릭터 필요 여부를 결정한다.

## 9. Earlier Studio initialization checkpoint (historical; superseded by Section 10)
- 후속 요청에서 초기화된 빈 Baseplate를 기대했지만, `list_roblox_studios`는 기존 Studio ID와 `Place1`의 `Play` 상태를 다시 반환했다. 연결된 Studio는 여전히 하나다.
- Edit DataModel의 Workspace에는 Baseplate와 SpawnLocation만 있지만, DataModel에는 `PrototypeServer`와 `SideScrollPrototypeServer`, `PrototypeClient`와 `SideScrollPrototypeClient`, `PrototypeWorldConfig`, `PrototypeWorldSimulation`이 남아 있다. 시각적으로 빈 Baseplate처럼 보여도 MCP 정상 기준선으로는 깨끗한 place가 아니다.
- Server 진단은 다시 `CharacterAutoLoads=true; players=0; PrototypeNet=false; PrototypeAnchors=false`였다. `start_stop_play(is_start=false)`는 한 번 호출했으며 `Start play hasn't finished yet`를 반환했다. 이 상태에서는 새 Play 시작, Client·캡처·입력 순서를 기준선 실험으로 재현하지 않았다.
- 이 후속 점검에서 게임 코드는 수정하지 않았다. 기준선 실험을 재개하려면 `list_roblox_studios`가 별도의 새 Studio 세션을 `Edit` 상태의 빈 DataModel로 반환해야 한다.

## 10. 2026-12-31 workflow follow-up (before toolchain install)

### Studio source-of-truth 확인
- `list_roblox_studios`는 `c5acfa1b-18da-4b91-bc80-434328532cea` / `Place1` 하나를 반환했다. 최초 상태는 Edit이며 `persistedToCloud=false`였다. Place ID나 저장 경로가 없는 점은 이번 local test를 막지 않았다.
- Edit DataModel에서 `ReplicatedStorage.PrototypeWorldConfig`(44 lines), `PrototypeWorldSimulation`(130), `ServerScriptService.SideScrollPrototypeServer`(278), `StarterPlayer.StarterPlayerScripts.SideScrollPrototypeClient`(837)을 확인했다. 각 소스 전체가 Git 파일과 일치했다. 해당 서비스 아래 프로토타입 스크립트 중복은 발견하지 않았다.
- Studio MCP의 기존 연결은 정상 호출에 응답했다. 이번 테스트에서 `start_stop_play(true)`는 `Game Started`, 종료는 `Game Stopped`를 반환했다. 재시작도 `Game Started`로 완료됐다. Client와 Server DataModel에 접근할 수 있었고 Client 화면 캡처도 반환됐다.

### 실제 Play 경로 및 증거
- 첫 시작 및 재시작 모두 Server에 Player 1명이 생기고 `PrototypeNet`/`PrototypeAnchors`가 존재했다. `Players.CharacterAutoLoads=false`이며 `Player.Character`는 없지만 Client는 응답했고, `PlayerGui.SideScrollPrototype` 및 HUD가 생성됐다. 이 실행에서는 CharacterAutoLoads 설정이 MCP Client 접근을 막지 않았다. 별도 Character 구조를 추가하지 않았다.
- 초기 커스텀 스폰 상태는 x=-22, y=0, HP 100/100이었다. Client gameplay capture에 2D GUI 캐릭터, 측면 화면, HUD, 패럴랙스 배경이 보였다.
- MCP 키 입력으로 D/A 방향 전환과 좌우 이동을 확인했다. 하단에서 점프해 y=6 발판에 착지했고, 점프/좌향 입력으로 y=12 상단 발판에도 착지했다. W로 x≈8의 사다리를 y=0→6 올라갔다. 다른 위치에서 S+Space로 y=6 발판을 통과해 y=0 발판에 착지했다.
- x≈8에서 GUI 플레이어가 화면 중심 근처에 남고 발판 위치가 이동하는 것을 확인했다. 이는 프로토타입의 고정 측면 GUI 카메라가 플레이어를 추적한다는 관찰이다.
- 실제 J 공격 입력 후 스냅샷에서 몬스터 HP가 60→48로 감소했다. 몬스터 스프라이트/체력 바가 Client 화면에 보였고, 몬스터 피격으로 HP가 감소한 뒤 서버 respawn에서 100으로 돌아오는 것도 관찰했다.
- `get_console_output`은 Play 상호작용 후와 재시작 boot 확인 후 모두 비어 있었다. 이번 재시작 테스트에서 프로젝트 원인 runtime error는 관찰되지 않았다.
- 기존 `CharacterAutoLoads=false`/수동 캐릭터 미생성 조건은 이번 정상 Play에서 유지됐다. 과거 `Start play hasn't finished yet` 및 Client target 오류는 현재 실행에서 재현되지 않았다. 과거 증상의 근본 원인을 확정한 것은 아니다.

### 도구 설치 및 정적 검증 한계
- 이 초기 체크포인트에서는 `rokit`, `rojo`, `selene`, `luau`, `luau-analyze`, `luau-lsp` 실행 파일을 찾지 못했고 Studio Plugin action 목록에도 Rojo가 없었다. 아래 Section 11에서 설치 후 상태를 기록한다. 현재 Codex 연결의 Studio MCP는 작동했으므로 MCP 설정을 변경하지 않았다.
- 이 초기 체크포인트에서 StyLua 2.6.0은 통과했으나 Selene, Luau LSP CLI, Rojo sourcemap/build는 도구 부재로 실행하지 못했다. Studio Script Analysis pane도 이 단계에서는 실행/검토하지 않았다. Section 11은 설치 후 정적 분석 상태를 기록한다.
- 당시 `default.project.json`, `.vscode/settings.json`, `selene.toml`은 실제 Rojo 동기화 성공의 증거가 아니었다. Section 11에도 live sync 성공으로 기록하지 않는다.
- 게임 코드는 이번 workflow 후속에서 바꾸지 않았다. 미검증: 모바일 조작/레이아웃, 2인 표현 및 네트워크, 저장된 place 재개, full P0 route, 메모리/성능 예산. `INTERNAL_PROTOTYPE`/`BOOT_VERIFIED` 범위를 넘는 완료 주장은 하지 않는다.

## 11. Rojo toolchain and initial sync attempt (2026-12-31; superseded by Section 12)

### Rojo preservation semantics
- Before any live sync, `default.project.json` was corrected. The pinned Rojo 7.6.0 source explicitly says `$ignoreUnknownInstances=true` leaves Studio instances unknown to the project alone, while `false` destroys unknown instances. The DataModel root and each mapped service now use `true`. Source: [Rojo 7.6.0 project.rs](https://github.com/rojo-rbx/rojo/blob/v7.6.0/src/project.rs). This keeps unmapped Studio content outside the Rojo ownership set; it does not by itself prove a live sync has preserved the current place.

### Installed tools and local checks
- Official Rokit Windows installer and `rokit self-install` installed Rokit 1.2.0 to `%USERPROFILE%\.rokit\bin`; the user PATH includes that directory. `rokit install` used the repository pins and installed Rojo 7.6.0 and Selene 0.30.1. `rojo plugin install` completed and wrote `%LOCALAPPDATA%\Roblox\Plugins\RojoManagedPlugin.rbxm` (451,582 bytes). Existing StyLua 2.6.0 was reused. Luau LSP CLI 1.71.0 was downloaded from its official release, its archive SHA-256 was checked against release metadata, and its Roblox globals file was checked against the official tag Git blob.
- Passed: `rojo sourcemap default.project.json`, `rojo build default.project.json` (45,014-byte temporary `.rbxlx`), `selene prototype` (0 errors, 0 warnings, 0 parse errors), `stylua --check prototype`, `luau-lsp analyze --platform roblox --sourcemap sourcemap.json --definitions "@roblox=<verified globalTypes.d.luau>" prototype` (exit 0, 0 diagnostics), and `git diff --check`. The sourcemap contains exactly the four expected instances: `PrototypeWorldConfig` ModuleScript, `PrototypeWorldSimulation` ModuleScript, `SideScrollPrototypeServer` Script, and `SideScrollPrototypeClient` LocalScript. These are local build/static results, not Studio runtime verification.
- Luau LSP 1.71.0 misread this Korean workspace path as its CWD, so its CLI check used a temporary ASCII `subst Z:` drive alias and removed it after analysis. Selene Roblox definitions were generated by `selene update-roblox-std`.
- Static analysis found type/flow diagnostics in existing client/server code. The local source was minimally tightened with payload/snapshot/visual types, explicit `RemoteEvent`/module types, and fresh typed locals after replacing old instances. No gameplay feature was added. Client and server local sources now differ from the Studio versions recorded in Section 10, so a new Play result is required after sync.

### Studio plugin and synchronization status
- The same Studio ID recorded in Section 10 was listed before installation as the prototype place in Edit; its four managed paths matched the then-current local files. Workspace inventory included `Baseplate`, `Camera`, `SpawnLocation`, and `Terrain`. No Rojo sync was performed before fixing `$ignoreUnknownInstances`.
- The Rojo plugin was installed and `rojo serve` initially started at `127.0.0.1:34872`. The already-open Studio process did not expose the new plugin in its MCP plugin action/GUI listings. Section 12 records the later user-reported connection on port 34873.
- The subsequent `mcp__Roblox_Studio__list_roblox_studios` call returned `Transport closed`. Because Studio MCP became unreachable, no post-install DataModel inspection, Rojo Connect, sync diff, temporary file round trip, unmanaged-object preservation check, or regression Playtest was possible. No changes were written to Studio in this attempt. This is a confirmed transport symptom; its root cause is not established.
- The previous successful Play route in Section 10 remains evidence only for the earlier Studio source. After Studio is available and the plugin connects, compare the same four paths, perform a temporary local-source edit and revert through Rojo, verify Workspace/other unmanaged objects remain, then repeat the existing spawn/movement/jump/platform/ladder/camera/monster/attack/HUD/clean-boot route. Do not infer those checks from build or lint success.

## 12. Rojo port 34873 follow-up (2026-12-31)

- The user reported that port 34872 conflicted, then launched `rojo serve --port 34873` from PowerShell. The user confirmed an HTTP response identifying Rojo 7.6.0 and project `SideScrollMMORPGPrototype`, and confirmed the Studio Rojo plugin connected at `localhost:34873`. This is user-observed evidence; the assistant did not independently receive that HTTP response.
- `default.project.json` now sets `servePort` to `34873`; its bind address remains `127.0.0.1`. Project documentation uses `rojo serve --port 34873` and gives Studio the `localhost:34873` address. No server was started or stopped in response to this follow-up.
- The earlier assistant-launched 34872 command session was left untouched. It is separate from the user-reported 34873 server; no further server should be started for this project while the connected instance is in use.
- The follow-up `mcp__Roblox_Studio__list_roblox_studios` call again returned `Transport closed`. The connected Studio DataModel could not be inspected through MCP, so source equality, the sync diff, temporary local edit/revert, unmanaged-object preservation, and the gameplay regression route remain unverified. A Studio plugin connection does not establish those checks by itself.

## 13. 2026-12-31 post-restart MCP and Rojo checkpoint

### Studio connection and live sync
- `list_roblox_studios` returned Studio `7a0977d1-8038-4865-89e2-9ce89c4338d2` in Edit mode, place ID `125025648620539`. Studio MCP calls for state, tree, scripts, input, console and capture all returned successfully. The Rojo 7.6.0 plugin GUI showed project `SideScrollMMORPGPrototype` connected to `localhost:34873`.
- The four mapped Studio sources matched their local files after LF normalization. Length and FNV-1a text hashes matched: `WorldConfig` 1084 / `fa35140f`, `WorldSimulation` 3648 / `e0b2f112`, server 7409 / `49c3b48b`, client 31309 / `1ea75f33`.
- Added the temporary comment `TEMP_ROJO_ROUNDTRIP_20261231` to `prototype/WorldConfig.luau`. The marker appeared in `ReplicatedStorage.PrototypeWorldConfig` through the connected Rojo server. Removed it locally; the Studio source returned to the baseline and the marker was absent from both Studio and Git afterward. This verifies file-to-Studio sync and revert through the live connection.
- `default.project.json` ownership was respected. Before and after the round trip, Workspace contained `Camera`, `Baseplate` (with `Texture`), `Terrain`, and `SpawnLocation` (with `Decal`). The two expected ModuleScripts and the server Script/client LocalScript were present once at their mapped paths. The Edit DataModel BaseScript scan found the expected server Script and client LocalScript only; no duplicate prototype Scripts were found.
- The running Rojo server was not started, stopped, or reconfigured during these checks.

### Static analysis
- `rojo sourcemap default.project.json` and `rojo build default.project.json` passed. The sourcemap described the four mapped instances.
- `selene update-roblox-std` and `selene prototype` passed in an isolated temporary copy using the pinned Selene 0.30.1 executable: 0 errors, 0 warnings, 0 parse errors. The temporary directory and generated standard library were removed afterward.
- `stylua --check prototype` passed.
- Luau LSP 1.71.0 `analyze` passed with the Roblox definitions file and 0 diagnostics. The source and sourcemap were copied to a temporary ASCII path because this Korean workspace path is misread by the CLI; the copy was removed after analysis.

### Existing prototype regression
- Started Play, verified the client GUI and initial 2D scene at HP 100/100, then stopped and restarted Play. The restart returned to the same spawn/HUD state at HP 100/100. Studio was returned to Edit mode after the check.
- Replayed input and platform paths: right movement with the player remaining near screen center while the world scrolled, W ladder ascent, jump from the middle to the upper platform, jump/fall back to the middle platform, and S+Space drop-through to the lower floor.
- The monster attacked and the HUD updated from 100 HP to 93 and later 79. A J attack displayed floating `-12` damage and visibly shortened the monster health bar.
- Client captures returned for `side-scroll-regression-boot-20261231`, `side-scroll-regression-ladder-up-20261231`, `side-scroll-regression-upper-platform-20261231`, `side-scroll-regression-drop-through-20261231`, `side-scroll-regression-attack-20261231`, and `side-scroll-regression-restart-20261231`.
- Studio Output contained three `rbxassetid://203785492` asset-type mismatch warnings. That ID is not referenced in this project's source tree, so its origin remains unattributed. No project script error appeared in the captured output.
- Mobile layout/input, two-player synchronization, persistence/rejoin, and the full P0 acceptance route remain unverified.

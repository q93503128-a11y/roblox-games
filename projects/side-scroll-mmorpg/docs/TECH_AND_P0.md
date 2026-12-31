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
Godbase ACTION_RPG_OPEN_WORLD recipe를 가까운 장르 출발점으로 적용(2D MMORPG 전용 recipe는 현재 확인된 matrix에 없음). 이번 체크포인트는 Studio MCP를 통해 사용자가 준비한 빈 `Place1`에 source를 넣었다. Git source는 `prototype/`에 두었지만 Script Sync나 Rojo는 설정하지 않았다. MCP client 접근과 Play lifecycle이 안정되기 전에는 place 저장/배포 상태를 성공으로 표시하지 않는다.

상세 P0 공간/보상은 WORLD_AND_CONTENT.md 및 COMBAT_AND_JOBS.md, 단계별 검증은 BALANCE_AND_GATES.md 참조.

## 7. 현재 Studio MCP 및 테스트 상태
- Studio MCP가 확인한 DataModel은 `Place1`이며, 빈 Baseplate에서 시작했다. Studio Edit DataModel에 `WorldConfig`, `WorldSimulation`, server Script, client LocalScript를 주입했다. `WorldConfig` 소스는 Edit DataModel에서 단일 사본으로 정리했다.
- Play 시작 MCP 호출이 응답 완료되지 않았다. Studio 상태 조회는 `Play`와 Server/Client DataModel을 보여 주었고, 종료 호출은 `Start play hasn't finished yet`를 반환했다.
- Client `execute_luau`는 `DMN_ID_PLAYCLIENT failed - Target is not reachable`로 실패했다. 앞선 screenshot 및 keyboard input MCP 호출도 같은 대상에 도달하지 못했다. Console output 조회는 비어 있었다. MCP 연결 문제의 근본 원인은 확인되지 않았다.
- Server `execute_luau`에서 순수 `WorldSimulation` 모듈의 5개 경로를 확인했다: 점프 후 중간 발판 착지, 한 방향 발판 아래 통과, 사다리 상단 도달, 오른쪽 경계 clamp, 좌회전. 모두 통과했다. 테스트는 Config 값을 별도 표로 주입했으므로 전체 게임 부팅/스폰을 증명하지 않는다.
- 초기 Config 주입은 기존 Script에 빈 문자열 편집이 삽입되어 소스가 중복된 것이 원인이었다. Edit DataModel 소스는 고쳤지만, 실행 중 Play DataModel은 재시작이 막혀 있어 수정본으로 다시 부팅하지 못했다.
- 따라서 정상 스폰, 실제 2D 캐릭터 표시, 입력 이동, 실제 점프/착지, 카메라, 화면 캡처는 미검증이다. `stylua --check projects/side-scroll-mmorpg/prototype`는 통과했다.

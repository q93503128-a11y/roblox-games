# Technology and P0 plan
DESIGN / 2026-12-31. Studio/DataModel 미조사, 기술 결정은 비교 검증 후 확정.

## 1. 2D 구현 실험
A: 월드 내 투명 3D 충돌체 + 고정 측면 카메라 + 방향/프레임 제어 2D sprite presentation. B: 좌표 기반 커스텀 2D simulation + GUI 렌더링. 실제 Roblox 엔진 기능과 공식 문서 확인 후 동일한 맵/캐릭터/적/조작을 비교. A 우선 검증 후보일 뿐 채택 확정 아님.
평가: 좌우 이동, 정지, 점프, 발판 상향 통과/하향 이동, 사다리, 맵 경계, 피격, 리스폰, 2인 네트워크 동기화, 휴대폰 조작, 시각 품질, frame rate/memory 및 에셋 제작비용. 한 화면에서 플랫폼/몬스터/캐릭터가 정상 가려지고 정렬되어야 함. 실패한 구현 위에 우회 패치 반복 금지.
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
Godbase ACTION_RPG_OPEN_WORLD recipe를 가까운 장르 출발점으로 적용(2D MMORPG 전용 recipe는 현재 확인된 matrix에 없음). Studio MCP+Script Sync와 Rojo 비교, 대상 Studio ID/Place 확정 전 코드 및 sync 구조 생성하지 않음. 공식 Template/Feature Package/Developer Module 및 외부 자산의 적합성·라이선스 조사 필요. 실제 Studio 조작 가능 여부 미검증. 출시 정책·도구·라이브러리는 도입 직전 공식 최신 자료 검증.

상세 P0 공간/보상은 WORLD_AND_CONTENT.md 및 COMBAT_AND_JOBS.md, 단계별 검증은 BALANCE_AND_GATES.md 참조. 실제 2D 구현/아트 파이프라인 비교와 Studio 연결은 미완료.

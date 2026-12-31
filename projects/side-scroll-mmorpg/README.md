# Side-scroll MMORPG (working title)

상태: P0 기술 프로토타입 소스 작성 / 실제 클라이언트 플레이 검증 미완료. 2026-12-31.
프로젝트명은 임시 식별자이며 출시명은 미정.

## 방향
- 메이플스토리의 횡스크롤 사냥, 다층 맵, 직업·전직, 장비·강화, 보스, 경제, 소셜 구조를 깊게 참고한 Roblox 2D MMORPG.
- 캐릭터·세계관·몬스터·아트·명칭·에셋은 자체 IP. 실제 원작 리소스 및 고유 콘텐츠 복제 금지.
- 사용자 승인: 고해상도 2D 스프라이트, 동화풍 배경, 남색/금색 계열 UI. 생성된 시안은 시각 목표일 뿐 수치/문구/배치/고증의 정본이 아니다.
- 기획 세부사항은 AI가 자율 결정. 매 단계 사용자 승인 불필요. 다만 확정 방향과 검증되지 않은 가설을 구분하며, 중요한 구조적 실패는 기록한다.

## 정본
- [GDD v0.2](docs/GDD.md)
- [성장·전직 설계](docs/PROGRESSION.md)
- [전투·직업](docs/COMBAT_AND_JOBS.md)
- [장비·강화·경제](docs/ITEMS_AND_ECONOMY.md)
- [월드·퀘스트·보스](docs/WORLD_AND_CONTENT.md)
- [소셜·UI·BM·운영](docs/SOCIAL_UI_LIVEOPS.md)
- [기술 및 P0 검증 계획](docs/TECH_AND_P0.md)
- [밸런스 산술 검토 및 단계별 기준](docs/BALANCE_AND_GATES.md)
- [에셋 출처 및 시안 상태](ASSET_SOURCES.md)
- Roblox 공용 규칙: ../../knowledge/GODBASE_MANIFEST.json 및 AGENT_PROTOCOL.md
- 공용 개발 규칙: q93503128-a11y/dev-playbook

`prototype/`에 2D 좌표 시뮬레이션과 GUI 표현 source가 있다. Studio MCP에서 사용자가 준비한 빈 `Place1`에 주입했지만, Play 시작/종료 호출이 완료되지 않고 Client DataModel이 MCP에서 응답하지 않아 실제 스폰·화면·입력·카메라를 확인하지 못했다. server 이동 모듈의 독립 경로 검증 결과 및 MCP 증상은 [기술 체크포인트](docs/TECH_AND_P0.md)에 기록했다. Studio place 파일 저장, Script Sync/Rojo 설정, 출시명, 원본 시안 이미지 저장은 아직 완료하지 않았다.

## 다음 안전한 단계
Studio MCP Play lifecycle과 Client DataModel 접근을 복구한 뒤, 동일한 Place1에서 정상 스폰, 2D 표시, 좌우 이동, 점프/착지, 발판 충돌, 측면 카메라만 재검증한다. 그 전에는 실제 플레이 성공으로 표시하지 않는다. 상세 문서의 수치는 튜닝 가설이다.

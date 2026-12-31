# Side-scroll MMORPG (working title)

상태: `BOOT_VERIFIED` — 2026-12-31 Studio MCP Play 및 재시작, 2D 스폰, 이동, 점프/착지, 3층 발판, 사다리, 카메라, 몬스터 공격/HUD를 확인했다. 전체 P0 완료 상태는 아니다.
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

`prototype/`의 네 소스는 2026-12-31 확인 시 Studio Edit DataModel의 네 스크립트와 내용이 일치했다. 현재 MCP Play 시작/종료와 Client 접근은 정상이며, 재시작 후 콘솔 오류는 없었다. 이번 세션에서 `CharacterAutoLoads = false`인 상태로 일반 Roblox Character 없이 서버 좌표 스폰과 GUI 스프라이트가 표시되는 것도 확인했다. 과거 Play 시작/Client 접근 실패의 원인은 이번 실행에서 재현되지 않았다.

## 코드 workflow

프로젝트 코드는 Rojo + Studio MCP + Git으로 관리한다. [default.project.json](default.project.json)은 기존 네 스크립트만 각각의 실제 서비스 경로에 연결한다. DataModel과 서비스의 `$ignoreUnknownInstances`는 `false`로 두어 Rojo가 Workspace, Studio 제작 에셋 및 매핑하지 않은 스크립트를 삭제하지 않도록 했다. `.server.luau`/`.client.luau`는 현재 Script/LocalScript 인스턴스 형식을 유지한다.

현재 저장소 루트의 `rokit.toml`은 Rojo 7.6.0과 Selene 0.30.1을 고정한다. 이 머신에서는 Rokit, Rojo, Selene, Luau LSP CLI가 아직 설치되지 않았고 Studio의 Rojo 플러그인도 확인되지 않았다. 실제 Rojo sync는 아직 연결하지 않았다. StyLua 2.6.0은 설치되어 있으며 현재 prototype의 `--check`를 통과했다.

필요한 도구를 설치한 뒤 저장소 루트에서 `rokit install`을 실행한다. Studio에서는 `rojo plugin install`로 Rojo 플러그인을 설치한 후, 프로젝트 폴더에서 다음 명령을 사용한다.

```powershell
Set-Location projects/side-scroll-mmorpg
rojo sourcemap default.project.json --output sourcemap.json
luau-lsp analyze --platform roblox --sourcemap sourcemap.json prototype
selene prototype
stylua --check prototype
rojo serve
```

`rojo serve`는 127.0.0.1:34872에서 대기한다. Roblox Studio의 Rojo 플러그인에서 이 서버에 연결하고 나면 코드 변경은 로컬 파일 → Rojo → Studio로 반영한다. Rojo가 아직 연결되지 않은 동안에는 MCP에서 관리 대상 스크립트를 직접 편집하지 않는다. 설치 및 테스트 증거와 미완료 항목은 [기술 체크포인트](docs/TECH_AND_P0.md)에 기록했다.

## 다음 안전한 단계

Rokit/Rojo CLI와 Studio Rojo 플러그인을 설치해 위 소스 맵을 실제 Place1에 연결하고, Rojo 관리 대상 네 스크립트만 반영되는지 확인한다. 이어서 같은 MCP Play 경로를 한 번 더 실행한다. 모바일/2인 동기화, 저장된 place 재개, 전체 P0 수용 테스트는 아직 확인하지 않았다. 상세 문서의 수치는 튜닝 가설이다.

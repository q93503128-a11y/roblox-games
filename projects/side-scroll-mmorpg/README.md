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

이전 Play 경로에서는 스폰, 입력, 발판·사다리, 카메라, 몬스터/HUD가 동작했고 `CharacterAutoLoads = false` 상태에서도 MCP Client에 접근할 수 있었다. 2026-12-31 Section 13에서 Rojo 실제 파일 왕복과 현재 로컬 코드의 Play 회귀를 다시 확인했다. 이번 확인도 모바일, 다중 사용자, 저장 재개 또는 전체 P0 완료를 의미하지 않는다.

## 코드 workflow

프로젝트 코드는 Rojo + Studio MCP + Git으로 관리한다. [default.project.json](default.project.json)은 기존 네 스크립트만 각각의 실제 서비스 경로에 연결한다. Rojo 7.6.0 소스에서 `$ignoreUnknownInstances=true`는 Rojo가 모르는 Studio 인스턴스를 남겨 두는 의미이고 `false`는 제거할 수 있는 설정이므로 DataModel과 관리 대상 서비스에 `true`를 명시했다. `.server.luau`/`.client.luau`는 현재 Script/LocalScript 인스턴스 형식을 유지한다. 실제 live sync와 파일 왕복은 [Section 13](docs/TECH_AND_P0.md#13-2026-12-31-post-restart-mcp-and-rojo-checkpoint)에서 확인했다.

이 머신에는 Rokit 1.2.0, Rojo 7.6.0, Selene 0.30.1, Luau LSP 1.71.0, StyLua 2.6.0이 설치되어 있다. `rokit.toml`의 Rojo/Selene pin을 사용한다. 최초 설치가 필요한 머신은 [Rokit 공식 설치 절차](https://github.com/rojo-rbx/rokit#installation) 후 저장소 루트에서 다음을 실행한다.

```powershell
rokit trust rojo-rbx/rojo Kampfkarren/selene
rokit install
```

프로젝트 폴더에서 sourcemap/build와 분석을 실행한다. Luau LSP Roblox 정의는 공식 Luau LSP 1.71.0 `globalTypes.d.luau` 파일을 사용한다.

```powershell
Set-Location projects/side-scroll-mmorpg
rojo sourcemap default.project.json --output sourcemap.json
$defs = Join-Path $env:USERPROFILE '.rokit\bin\luau-lsp-1.71.0\globalTypes.d.luau'
luau-lsp analyze --platform roblox --sourcemap sourcemap.json --definitions "@roblox=$defs" prototype
selene prototype
stylua --check prototype
rojo build default.project.json --output "$env:TEMP\side-scroll-mmorpg-smoke.rbxlx"
rojo serve --port 34873
```

실제 서버는 포트 충돌을 피하려고 `34873`에서 실행한다. Studio 플러그인 주소는 `localhost:34873`이다. 사용자는 Rojo 7.6.0 서버 응답과 플러그인 연결을 확인했고, Section 13에서 assistant MCP도 연결 및 실제 동기화를 검증했다. 코드 변경은 로컬 파일 → Rojo → Studio로 반영하며, 관리 대상 Script를 Studio MCP에서 따로 편집하지 않는다. 이 Windows 경로의 한글 폴더에서 Luau LSP 1.71.0 CLI가 경로를 읽지 못하면, 임시 ASCII 작업 경로에서 `prototype`과 `sourcemap.json` 복사본을 분석한다. 설치/분석/동기화 상태는 [기술 체크포인트](docs/TECH_AND_P0.md)에 기록한다.

## 다음 안전한 단계

다음 P0 단계에서는 모바일 입력/레이아웃, 2인 동기화, 저장된 place 재개, 전체 P0 수용 테스트를 확인한다. 상세 문서의 수치는 튜닝 가설이다.

# 지시문 수리R7 — 선재 RED 4종 + uid 중복 정리 (Codex)

발행: 관제탑 2026-09-05. 격리 워크트리 신규 `codex/repair-r7-baseline-red-uid-20260905`.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 커밋 후 보고. 완전 체크아웃 + 형제 트리 임포트 캐시
씨딩(`godot/tools/run_uid_hygiene_import_seed.ps1` 재사용 가능). 에디터 열린 본 트리에서 `--import` 금지.

## A. 선재 RED 4종 (관제탑이 착지 토글로 "후보 무관·본 트리 선재"로 확정한 것)

각각 원인을 먼저 특정해 보고하고 고쳐라. 단언 삭제로 GREEN 만들기는 반송.

1. `tower_ascent_map_overlay_render_smoke` — "the graph model must retain node kind: <라벨>"
   (요구 라벨 7종 `전투·광폭화·상점·수련장·파계승·수호의 샘터·모닥불` 중 하나 누락, `:256`).
   9/5 02:21 본 트리 직접 커밋 `52222507a`(스크립트 이벤트 프레임워크/사제 노드)와 R4 분할
   (`f6c5843da`) 양쪽에서 동일 RED. 그래프 모델의 노드 종류 목록이 바뀐 것인지, 씰의 라벨 표기가
   낡은 것인지 가르라. 콘솔 모지바케 때문에 어떤 라벨인지 안 보이니 라벨을 코드포인트로 찍어 보고.
2. `tower_ascent_route_serve_smoke` — 종료 시 누수 70 RID(DummyTexture 등 4종)/153 리소스.
   R4 chosik_bridge 수리와 같은 계열(픽스처가 쥔 registry 순환·마지막 참조). `--verbose` 로 잔여 0.
3. `tower_ascent_vertical_slice_smoke` — 종료 시 누수 64 RID/140 리소스. 위와 같은 방법.
4. `lingpet_one_guardian_roster_smoke` — 3단언: 부트 프리웜 텍스트 검색
   `overflow_choice_host.prewarm_assets()`(부트 컨트롤러가 `prewarm_assets_step()` 우선으로 바뀜, `:212`),
   `"lingpet_overflow_choice_overlay_host"` 모듈 키 검색(`:211`), 툴팁 제목 `"라호세트"`(`:192`).
   본 트리에 이 파일의 WIP(+2 −2, `prewarm_assets_step` 기대)가 있으니 **그 의도를 흡수**하되, 씰은
   소스 텍스트 검색 대신 실제 부트 사다리 완주 후 호스트 존재·아이콘 프리웜 상태를 확인하는
   행동 단언으로 바꿔라(GRT-063 패턴, CB/CG 씰 참조). 툴팁 제목 RED 는 원인부터.

## B. uid 중복 정리 (사용자 위임: 관제탑 판단)

R5 판정표 `docs/repair_r5_uid_hygiene/c_duplicate_uid_decisions.tsv` 기준.

1. 실자산 vs `godot/.tmp/**` 격리 임포트 스크래치 사본 사이의 중복: **스크래치 쪽을 정리**한다.
   `godot/.tmp/` 아래 `*_import_isolated`, `*_import_project`, `import_project` 류 디렉터리가 미추적
   스크래치인지 확인(추적 파일 0, 참조 0)하고 목록을 보고서에 적어라. **삭제는 관제탑이 본 트리에서
   한다** — 너는 정확한 디렉터리 목록과 근거만 낸다.
2. 실자산끼리의 중복(오디오 .import 1쌍, CC 보고의 `skill_cutin1.wav` ↔ `power_smash.wav` 계열):
   참조 수가 적은 쪽의 `.import` `uid=` 를 재생성한다. 재생성은 에디터 포커스 재임포트 경로가 정본이니
   격리 트리에서 새 uid 를 받아 `.import` 한 줄만 바꾸고, 그 uid 를 참조하는 `uid://` 문자열이
   씬/스크립트에 있는지 grep 해 함께 갱신하라. 두 파일 모두 로드되는 씰 1건.
3. 적용 뒤 `godot/tools/audit_script_uids.ps1` 재감사에서 C 그룹이 스크래치 제외 0 이어야 한다.

## 게이트
표준 전체(A 는 4종 + 접촉 오너 스모크, `.gd` 편집마다 경고 스캔 `-Paths`, headless, `git diff --check`,
각 수리의 역방향 RED). CI·pre-push 락스텝. B 는 재감사 표 전/후.

## 보고
A 4건 각각 원인/수리/정·역 라인. B 스크래치 디렉터리 목록(관제탑 삭제용)·오디오 재번호 diff·재감사 표.

# 승리 보상 R1~R4 구현 보고 — 2026-09-13

**review_pending.** R1~R4 포커스 기능·Vulkan 픽셀 검증은 GREEN이며, 항목별 RED 반증도 검출됐다. 기존 세 스모크와 전체 headless load는 아래의 기준선/환경 실패가 남아 있다. 전체 프로젝트 GREEN 또는 착지 완료를 뜻하지 않는다. 착지는 관제탑 소유다.

- 브랜치: `codex/victory-reward-polish-20260913`
- 격리 트리: `C:/codex_gate_trees/victory_reward_polish_20260913`
- 생성 시 최신 기준선: `60fdd6ad8504c03612189bccf5c4ff01d070a817` (`62867ad5c` 후손 확인).
- 구현·씰·캡처 커밋: **`96d155776277c8dbb8d586fccaecbb3734ba0a08`**. 이 보고서는 해당 구현 커밋 다음의 문서 커밋이다.
- 본 트리 파일 편집, 통합, push, headless import를 실행하지 않았다. 캐시는 커밋하지 않았다.

기준선에는 인계문에 적힌 분리 renderer 파일이 아직 없다. 본 트리의 미커밋 renderer 분리 WIP를 가져오지 않고, 커밋된 생산 소유자인 `scripts/hud/runtime_perk_overlay_renderer.gd`에 같은 변경을 적용했다. 관제탑이 분리 작업과 합칠 때 해당 함수들을 대응 모듈로 옮겨야 한다.

| 항목 | 구현과 적용 범위 |
| --- | --- |
| R1 | 보상 `draw_tower_reward_pick`의 큰 현판을 작은 금색 `전리품 보상` 캡션으로 교체. 선택 리프트/확대의 최대 범위를 모든 카드에 예약하여 이전 선택 카드가 내려오는 중에도 간격을 유지한다. `title_caption_rect`, font, board/card rect를 리시트에 노출한다. 상단 띠 없는 경로는 기존 `title_pos` 사용. 일반 선택·탑 시작의 `_draw_title`, `_fit_tower_reward_title_position`, `TITLE_FONT_SIZE`는 보존했다. |
| R2 | `fb24_panel`인 보상 원장에서만 우측 카운터 네 종류를 그리지 않는다. 정보칸 비트맵 틀은 비워 둔다. 실제 `_draw_text_right` 호출 spy와 `status_counter_text_count` 양쪽으로 보상 0/레거시 >0을 검증했다. 가득 찬 새 무공 카드는 `perk_slot_limit`으로 계속 비활성이다. |
| R3 | 보상 능력치 띠에 `한미량 능력치`/`세린 능력치`를 표시한다. owner ID·캐릭터 타입·로케일 키로 제목을 캐시하고 같은 키에서 재포맷하지 않는다. `LanguageSettings.format_character_stats_title`에서 이름 번역과 문장 포맷을 처리한다. TAB과 일반 퍽 선택 제목은 변경하지 않았다. |
| R4 | 계속하기 히트 사각 300×58, 글자 28, 베이스라인은 버튼 중심+폰트×0.36. 하단 margin 34는 유지한다. 기존 hint-to-bottom 47px 앵커를 유지하며 위쪽으로 확대하여 LIVE 하단 트레이와의 겹침이 늘지 않게 했다. 기존 LIVE 씰에 300×58 하한을 추가했다. |

R3의 기준선 `CharacterInfoOverlayOwnerState.CHARACTER_PERSONAL_NAMES`에는 smasher/soldier의 이전 이름 `미카`/`레나`가 남아 있었다. 먼저 해당 owner API로 폴백을 구한 후, 그 테이블 주석이 정본으로 가리키는 `CharacterSelectData.get_characters()`의 `character_name`을 제목 캐시 갱신 때 한 번 조회한다. 현재 선택 명부의 `한미량`/`호란`을 보상에만 반영하여 TAB 전역 변경을 피했다. 이름 번역은 기존 `translate_text`를 따른다. 예를 들어 viper는 en `Serin`, zh `瑟琳`, ja `セリン`이며 pt-BR/ru에는 기존 카탈로그의 영어 이름 폴백 `Serin`을 유지한다. 제목 너비를 별도로 저장하는 경로는 없고, 공유 stats presenter는 전달받은 제목을 직접 그린다.

레거시 원장은 생산 코드에서 여전히 도달 가능하다. `BattleSceneDrawer._draw_hud_overlays`, `PlazaScene`의 선택 오버레이, `StageClearResultRuntimeOverlayPresenter.draw_overlay`가 renderer의 일반 `draw`를 부르고, 선택 활성 상태에서 `_draw_status_panel`의 기본 `owner_raw_projection=false` 경로에 들어간다. 이번 검증은 해당 원장 draw를 직접 실행했으며, 모든 진입점의 전체 게임 부팅까지 통과했다는 뜻은 아니다. 기존 `"무공 골드: %d"` 소스 씰 문자열도 그대로 남아 있다.

실측 사각은 `[x, y, width, height]`, 단위는 캡처의 실제 viewport px다. smasher/viper 결과는 같은 기하를 갖는다. `STATS_BAND_MIN_HEIGHT = 269`.

| 해상도·4카드 | stats_budget 전→후 | 표시 capacity 전→후 | 캡션 rect / font (후) | 계속하기 rect 전→후 |
| --- | --- | --- | --- | --- |
| 760×750 | 206→190 | 0→0 | `[337.5,89.406,85,23]` / 16 | `[270,537,220,42]` → `[230,513,300,58]` |
| LIVE 2020×1246 | 300→284 | 10→10 | `[957,83.831,106,28]` / 20 | `[900,1134,220,42]` → `[860,1117,300,58]` |
| 사용자 창 2728×1663 | 717→701 | 10→10 | `[1311,195.831,106,28]` / 20 | `[1254,1342,220,42]` → `[1214,1318,300,58]` |

LIVE 능력치 띠는 `[553,794,913,285]` → `[553,794,913,284]`이고 최소 예산보다 15px 여유가 있다. 인계문의 약 305→289 예상과 달리 고정한 커밋 기준선에서 300→284로 측정됐다. 높이 52 폴백은 필요하지 않았다. 760×750에서는 기준선부터 띠가 없으므로 이 해상도의 개인명 제목 픽셀을 통과했다고 주장하지 않는다. 큰 두 해상도에서 두 개인명을 실제로 확인했다.

하단 액티브 트레이의 생산 `main_box_rect`와 버튼 교차 면적은 760/2728에서 0→0px², LIVE에서 264→132px²(트레이 윗변 기준 2→1px)다. 생산 drawer를 포함한 전후 캡처에서도 버튼 확대에 따른 침범 증가가 없다. 좌측 상태문 사각과 버튼의 교차는 0이다. 이 경로의 기존 다중 구매 hint는 빈 문자열로 렌더되며 `hint_pos`는 버튼 앵커로만 쓰인다. 상단 acquisition 문구는 실제 리시트와 별도의 비어 있지 않은 `획득 +4` 입력 양쪽에서 캡션 비겹침을 검사했다.

픽셀은 실제 Godot 4.6.2 / Vulkan Forward Mobile / NVIDIA GeForce RTX 5070 창에서 캡처했다. 기존 QA의 고정 상태 fixture로 생산 reward state의 start/update/draw, scoreboard의 늦은 상단 띠 제출, active-item layout/draw를 실행했다. 전체 플레이를 통해 보스 승리까지 진행한 캡처는 아니다. 기준선의 가득 찬 슬롯은 6/6이며, 인계문 본 트리 WIP 예시의 7/7과 다르다. 동일한 가득 찬 상태를 전후에 사용했다.

전후 3해상도×2캐릭터 전체 이미지 12장과 정보칸 crop 12장, 총 24장의 PNG 및 SHA-256을 [QA 디렉터리](art_candidates/victory_reward_polish_20260913/qa/)에 보존했다. 원본 수치는 [before_measurements.json](art_candidates/victory_reward_polish_20260913/qa/before_measurements.json), [after_measurements.json](art_candidates/victory_reward_polish_20260913/qa/after_measurements.json)에 있다.

| 실제 화면 | 전 | 후 |
| --- | --- | --- |
| LIVE 한미량 | [2020 전](art_candidates/victory_reward_polish_20260913/qa/before_2020x1246_smasher.png) | [2020 후](art_candidates/victory_reward_polish_20260913/qa/after_2020x1246_smasher.png) |
| 사용자 창 세린 | [2728 전](art_candidates/victory_reward_polish_20260913/qa/before_2728x1663_viper.png) | [2728 후](art_candidates/victory_reward_polish_20260913/qa/after_2728x1663_viper.png) |
| 작은 창 세린 | [760 전](art_candidates/victory_reward_polish_20260913/qa/before_760x750_viper.png) | [760 후](art_candidates/victory_reward_polish_20260913/qa/after_760x750_viper.png) |

판단용 R2 빈 정보칸(사용자 창 세린):

![R2 정보칸 전](art_candidates/victory_reward_polish_20260913/qa/before_2728x1663_viper_information.png)

![R2 정보칸 후](art_candidates/victory_reward_polish_20260913/qa/after_2728x1663_viper_information.png)

| 게이트 | 래퍼 exit / 터미널 | 판정 |
| --- | --- | --- |
| 새 포커스 `victory_reward_polish_smoke` 최종 | 0 / `victory_reward_polish_smoke: ok`; `Smoke summary: PASS=1 FAIL=0 TOTAL=1` | GREEN |
| 기존 3종 기준선 | 1 / `Smoke summary: PASS=0 FAIL=3 TOTAL=3` | 기준선/환경 RED |
| 기존 3종 + 새 씰 | 1 / `Smoke summary: PASS=1 FAIL=3 TOTAL=4` | 새 씰 GREEN, 기존 3종 RED |
| R1 임시 큰 글자 복구 | 1 / `VICTORY_POLISH R1 small caption font`; `Smoke summary: PASS=0 FAIL=1 TOTAL=1` | 의도한 RED |
| R2 임시 reward 카운터 복구 | 1 / `VICTORY_POLISH R2 actual counter draw calls are absent`; 같은 FAIL=1 터미널 | 의도한 RED |
| R3 임시 일반 제목 복구 | 1 / `VICTORY_POLISH R3 personal stats title`; 같은 FAIL=1 터미널 | 의도한 RED |
| R4 임시 220×42 복구 | 1 / `VICTORY_POLISH R4 larger continue hit area`; 같은 FAIL=1 터미널 | 의도한 RED |
| touched `.gd` warning scan | 0 / `gd_warning_scan: checked 7/7`; `Godot warning scan passed with no GDScript warnings.` | GREEN |
| headless load | 1 (engine 0) / `[ApplicationQuitCoordinator] graceful headless shutdown complete`; wrapper `Godot headless load check emitted an error despite exit code 0` | 환경 RED |
| Vulkan before | 0 / `victory_reward_polish_visual_qa: ok`; `VICTORY_REWARD_POLISH_VULKAN_PASS phase=before engine_exit=0` | GREEN |
| Vulkan after | 0 / `victory_reward_polish_visual_qa: ok`; `VICTORY_REWARD_POLISH_VULKAN_PASS phase=after engine_exit=0` | GREEN |
| `git diff --check` / `git diff --cached --check` | 0 / 진단 없음 | GREEN |

반증은 각 항목을 `apply_patch`로 임시 변경하고 실제 새 스모크 래퍼가 의미 있는 실패를 내는지 확인한 후 `finally`에서 원복했다. 파싱 실패를 반증으로 세지 않았다. 마지막 정상 스모크와 Vulkan은 네 반증을 모두 원복한 소스로 실행했다. 이후 변경은 주석 위치와 UID/증거 문서뿐이다.

기존 `tower_reward_pick_smoke`의 오류 5개(Treasure Map Lv.1 차감, Lv.1/2/3 Fusion 모달, 같은 화면 갱신 Fusion 차감)는 기준선과 후보에 동일하게 나타났다. `runtime_perk_traditional_choice_ui_smoke`도 single-acquire 배지 및 talisman-slot owner 소스 씰 오류 2개가 양쪽에 동일하다. 해당 실패를 고치거나 씰을 약화하지 않았다. `fb24_d_chrome_smoke: ok`는 출력되지만 통합 버튼 6종의 import 산출물 누락으로 `main_menu.tscn` ext_resource 로드/instantiate 오류가 함께 나므로 래퍼는 실패한다. 전체 headless load 역시 같은 누락으로 실패했다. 이 환경에서 기존 세 스모크 전체 GREEN은 미확인이다.

포커스와 Vulkan 로그에는 기존 threaded texture prewarm 지연 경고가 있고, 포커스 종료에는 ObjectDB leak 경고도 있다. serious error를 걸러낸 래퍼 통과와 별개로 전체 런타임 경고 0 또는 성능 측정 완료를 주장하지 않는다. nightly/full warning scan/전체 게임 승리 동선은 이번 검증에 포함하지 않았다.

[로그 사본](art_candidates/victory_reward_polish_20260913/qa/logs/)과 [원본 경로·SHA-256](art_candidates/victory_reward_polish_20260913/qa/log_provenance.json)을 남겼다. 원래 PowerShell 로그의 줄 접힘/한글 인코딩 흔적은 보존했으며, 추출 사본은 UTF-8/LF와 줄 끝 공백만 정규화했다. 15,756,654-byte headless load 원본은 격리 트리 `.godot/victory_load_initial.log`에 보존하고 고유 오류와 종료부만 추출했다. 판독 가능한 한국어 실측 정본은 Godot가 직접 저장한 measurement JSON과 PNG다.

재실행은 격리 트리 `godot/`에서 다음 래퍼를 사용한다. 기존 래퍼 및 추가 Vulkan 래퍼는 `-AllowDuringPlay`, 검증된 BelowNormal 우선순위, 고유 로그와 finally 복원을 사용한다.

```powershell
./tools/run_smoke_tests.ps1 -Tests @('res://tests/victory_reward_polish_smoke.gd')
./tools/run_smoke_tests.ps1 -Tests @('res://tests/tower_reward_pick_smoke.gd', 'res://tests/runtime_perk_traditional_choice_ui_smoke.gd', 'res://tests/fb24_d_chrome_smoke.gd')
./tools/run_warning_scan.ps1 -Paths @('res://scripts/core/language_settings.gd', 'res://scripts/hud/runtime_perk_overlay_renderer.gd', 'res://scripts/tower_ascent/tower_reward_pick_localization.gd', 'res://scripts/tower_ascent/tower_reward_pick_state.gd', 'res://tests/tower_reward_pick_smoke.gd', 'res://tests/victory_reward_polish_smoke.gd', 'res://tools/victory_reward_polish_visual_qa.gd')
./tools/run_headless_load_check.ps1
./tools/run_victory_reward_polish_qa.ps1 -Phase after
./tools/run_victory_reward_polish_qa.ps1 -Phase before
```

before QA는 기준선 `60fdd6ad...`의 renderer/state/localization 세 파일을 `git show`로 `.godot/victory_polish_baseline/`에 저장한 사본을 로드한다. state의 localization 참조만 그 사본의 `res://.godot/victory_polish_baseline/tower_reward_pick_localization.gd`로 바꿨으며, 나머지 생산 의존성과 픽셀 fixture는 전후 공통이다. 사본은 현재 격리 트리에 남아 있다. 새 트리 재현 시 이 세 사본과 해시가 맞는 기존 import 산출물이 필요하다.

스토리지는 사용자 승인에 따라 이번 트리 생성·캐시 준비에만 C: reserve 65GiB를 적용했다. 전역 정책 파일은 수정하지 않았으며 기본 reserve는 80GiB다. lifecycle registry의 Owner는 `codex-victory-reward-polish-20260913`, PlannedCacheGiB는 2이고, 하향 사유는 80GiB 생성 사전 게이트 실패 후 이 작업 한정 승인이다. 실제 복사 캐시는 247,966,247 bytes(약 236.48MiB)다. `prepare_victory_reward_polish_cache.py`는 source SHA-256·정규화된 `.import`·donor source MD5를 비교한 기존 산출물만 독립 파일로 복사한다. main donor와 일치하지 않은 nekuring 컷인은 일치하는 기존 FB24 격리 트리에서 검증해 가져왔다.

작업 중 C: 여유 공간이 약 47GiB로 내려가 추가 복사가 reserve 게이트에서 중단됐다. 이를 우회하거나 추가로 reserve를 낮추지 않았다. 작업 완료 시 65GiB 예외를 종료하고 80GiB 기본 예약량으로 복귀한 사실을 `D:/codex_tmp/agent_storage_registry/70d28017f0102bb79a967578e90bb50b48f03a26babe1a9e17ff8ad53f2b2c28.json`의 review_pending 기록에 남긴다. 예약 정책 복귀는 실제 디스크 여유 공간이 80GiB로 늘어났다는 의미가 아니다.

사용자 결정 대기는 다음 두 건이며 이번 커밋의 구현을 막는 항목은 아니다.

1. R2 정보칸: 현재 빈 틀 유지 또는 별도 비트맵 작업으로 틀 제거+슬롯 트레이 확장.
2. R3 TAB 정보창: 개인명이 이미 헤더에 있는 현행 제목 유지 또는 별건 변경.

R1의 비한국어 제목과 R3 포맷 번역은 인계문 임시안으로 적용했으며 다국어 문안 검토 대기다.

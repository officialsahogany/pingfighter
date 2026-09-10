# 불씨 상단 미니판 상시 줄 후보

후속 픽셀 수정과 갱신 캡처는 [rev1 보고서](rev1/README.md)에 있습니다.
아래 내용은 선행 후보 `f6059bd3b`의 당시 기록입니다.

브랜치: `claude/ember-top-mini-row-20260911`

작업 트리: `D:/codex_tmp/bosspong_ember_top_mini_row_20260911`

기준: `e7c1c724e64980ebe389ff484b533660eb2cd573`

지시문 발행: `a5b89e14811c3e9a9f4b82568b2dbab07c9a0c3a`의 부모에서 작업했습니다.
본 트리 파일 편집·통합·푸시는 하지 않았습니다. 이 브랜치는 검토 대기 후보입니다.

## 결과와 소유권

상단 미니판 양옆에 불씨를 상시 표시합니다. 일반/듀스 크롬 아래에 같은 순수
드로어를 호출하며, 피치·불꽃 높이·숫자 크기는 미니판 높이에서 파생합니다.
최대치 10까지는 개별 자리, 11/12는 9개 불꽃과 `+2`/`+3` 칩으로 표시합니다.
숫자는 줄 바깥 끝에 있고, 축약할 때만 현재/최대 형식입니다.

`EmberRoundPresentation`이 기존 이벤트 수집과 포락·표시 숫자·배너를 계속
소유합니다. 중앙 높이 줄과 해당 상수를 제거했고, 새 드로어는
`stakes.ember_row`를 읽습니다. 호스트의 11개 인자 위임 계약은 유지했습니다.
정지 상태는 고정 아틀라스 프레임, 연출 창에서만 흔들림·꺼짐·불티·롤다운이
동작합니다. 축약 칩도 12→11→10→9 차감을 같은 포락에서 표시합니다.

규칙 비활성, 7점제, 상단 여백 20 미만, NODE_MODAL 경계를 테스트했습니다.
게임플레이 RNG 스냅샷과 베이크 횟수는 불변입니다. 새 원본 자산이나 베이크
조각은 없으며 기존 두 프리웜 소유자를 유지했습니다.

배치 1의 실제 `ember_run_life_state.should_hold_final()` 경로가
`is_final_extinguish_active()`를 인자 없이 호출하는 것을 확인했습니다.
0 도달 이벤트 수집은 서브 대기 게이트 앞이며, 기존 880ms 포락과 900ms
호출자 상한, `clear(now_msec)`, `get_display_counts()`,
`get_last_draw_count()`, `prewarm_banner_chrome()` 이름/인자는 보존했습니다.
`get_last_draw_count()`는 이제 배너 오버레이의 발행 수이고,
새 줄 수는 top-mini renderer의 `last_ember_row_draw_count`입니다.

## 실행 결과

| 검사 | 실제 결과 | 증거 |
|---|---|---|
| 집중 생산 경로 스모크 4개 | PASS=4 FAIL=0 TOTAL=4, exit 0 | [최종 스모크](final_smoke.txt) |
| 신규 불씨 줄 씰 | 117 checks, ok | 위 로그 |
| 기존 표현 씰 | 174 checks, ok | 위 로그 |
| 기존 표시/통화 씰 | 151 checks, ok | 위 로그 |
| 변경 GDScript 8개 경고 검사 | 경고 없음, exit 0 | [경고 검사](warnings.txt) |
| 헤드리스 로드 | graceful shutdown, passed, exit 0 | [로드](headless_load.txt) |
| Vulkan 760×750 | 12 captures, exit 0 | [로그](vulkan_760x750.txt) |
| Vulkan 2020×1246 | 12 captures, exit 0 | [로그](vulkan_2020x1246.txt) |
| Vulkan 760×400 | 12 captures, exit 0 | [로그](vulkan_760x400.txt) |
| CI/pre-push 목록 | 463/463, 차이 0, 새 씰 양쪽 등재 | [대조](ci_lockstep.json) |
| scoped diff check | exit 0 | 커밋 전 재확인 |

스테이징한 불변 Git 트리의 `verify_focused_smoke_inventory.ps1`도 exit 0입니다.
`tests=463 missing=6 allowed=6 new=0 stale=0 errors=0`이며, 기존 허용 목록은
수정하지 않았습니다. 커밋 접촉 경로는 구현·테스트·소유권·CI 16개와 증거 56개,
총 72개입니다. 스테이징 인덱스를 정확한 경로 목록과 대조했고 diff check는 exit 0입니다.

이 결과는 집중 검증이며 전체 nightly 실행을 주장하지 않습니다.
Vulkan은 실제 생산 scene drawer → retained host → renderer와 기존 하단 오브를
사용한 QA 장면입니다. 전투 배경/패들은 위치 기준물이고, 전체 전투 시뮬레이션이나
사용자 본 트리에서의 플레이 검증은 아닙니다. 창 크기와 content scale을 실제
프레임버퍼 크기로 맞추고 PNG 크기를 단언했습니다.

## draw / retained 영수증

다음 값은 **신규 줄 드로어의 한 번 발행 수**입니다. 상단 미니판 자체의 기존
LED/크롬 draw와 배너 owner의 draw는 별도입니다.

| 상태 | 조건 | 불씨 줄 draw |
|---|---|---:|
| 비활성 | 규칙 없음 / 상단 여백 19 | 0 |
| 정지 | 최대 7 + 3, 플레이어 현재 4 | 14 (켜짐 7, 꺼짐 3, 숫자 4) |
| 정지 | 플레이어 7/7 대 보스 3/3 | 14 |
| 축약 흔들림 | 최대 12 + 7, 차감 후 100ms | 22 |
| 축약 꺼짐 | 같은 조건, 400ms | 28 |
| 축약 연기/불티 | 같은 조건, 650ms | 27 |
| 축약 정착 | 같은 조건, 950ms / 1400ms | 22 / 22 |
| 축약 LOD | 60/144fps 축소, 최대 12 + 7 | 22 |
| 마지막 배너 동시 표시 | 최대 7 + 3 | 줄 14 + 기존 배너 19 |

배너 동시 표시는 서로 다른 CanvasItem/owner입니다. 마지막 행의 표시 명령 합은
33이며 전체 화면 합계를 30 이하라고 주장하지 않습니다. 30 상한 씰은 신규 줄
드로어와 기존 배너 드로어 각각에 적용합니다. 정지 줄은 배너가 계속 그려질 때도
다시 발행하지 않습니다. 실제 배너 캡처의 줄 호스트 redraw 요청은 1회입니다.

실제 scene drawer를 동일 상태로 121회 호출했을 때
`redraw_request_count=1`입니다. 최대치만 변경하면 1 증가, 연출 창 안에서는
같은 상태 키여도 호출마다 1 증가, 창이 닫힐 때 정착 발행 1회 후 멈춥니다.

| 역방향 주입 | 실제 검출 | 래퍼 |
|---|---|---|
| 상태 키의 player_max만 제거 | maximum-only change must invalidate retained pixels | PASS=0 FAIL=1, exit 1 |
| animated에서 ember_animating 제거 | animation_redraw_delta=0, deduction advancing 단언 실패 | PASS=0 FAIL=1, exit 1 |

[최대치 누락 RED](red_missing_player_max.txt), [애니메이션 누락 RED](red_missing_animated.txt).
두 주입은 focused in-place patch로 원복했으며 최종 집중 실행은 GREEN입니다.

## 픽셀 검토

[760 정지](captures/static_7_3_760x750.png),
[2020 최대치 12](captures/compressed_12_2020x1246.png),
[차감 중간](captures/deduction_760x750.png),
[0 도달 정지](captures/zero_settled_760x750.png),
[배너와 상단 줄](captures/last_banner_760x750.png),
[좁은 창비](captures/static_7_3_760x400.png),
[얇은 상단 여백](captures/thin_margin_2020x1246.png).

- LED는 확정 현재값, 바깥 줄 숫자는 롤다운 값입니다. 차감 중간 캡처에서 LED 6,
  줄 숫자 7을 각각 확인했습니다.
- 미니판 양옆에서 바깥으로 자라며 세로 중심이 일치합니다. 2020에서 아이콘도
  함께 커지고, 최대치 12의 숫자/칩/아이콘이 플레이필드 가로 범위에 들어갑니다.
- 기존 불꽃의 밝은 심지와 꺼진 회색 자리(alpha 0.34)가 보입니다. 하단 원형
  게이지/활주 오브와 상단 고정 자리·꺼짐 흔적으로 구별합니다. 작은 창에서는
  재사용한 불꽃의 매끈한 외곽이 물방울과 유사하므로 색만으로 의미를 구분하지
  않는다는 한계는 남습니다. 원본 조각을 새로 만들지는 않았습니다.
- 배너 자리/자산은 유지하며, 배너가 펼쳐진 동안 상단 줄은 계속 보입니다.
- 숫자와 LED는 겹치지 않습니다. 매우 얇은 상단 여백에서는 미니판과 줄이
  함께 작아지며, 여백 19에서는 둘 다 숨습니다.

[픽셀 영수증](pixel_receipt.json)은 row-off 대조군 대비 변경 픽셀
760×750=4,943 / 2020×1246=13,940 / 760×400=2,694를 기록합니다.
세 해상도의 정지 반복 캡처는 각각 바이트 단위로 동일합니다.
[분석기](analyze_captures.py)로 다시 확인할 수 있습니다.

## 기존 실패 / 환경 복구

확장 5개 실행은 PASS=4 FAIL=1, exit 1이었습니다.
[확장 실행](expanded_smoke_baseline_failure.txt)의
`ember_run_life_rules_smoke.gd:76`은 부모의
`begin_tower_boss_transition(Object, Object, Dictionary, Dictionary={})`를
3인자 시그니처로 재정의해 파싱에 실패합니다. 해당 테스트와 부모 파일은
기준 커밋과 blob이 같습니다. 이번 표시 배선에서는 수정하지 않았습니다.

[하네스 검사](harness.txt)는 exit 1, 기존 문제 2개입니다.
기준 커밋에 `tools/remove_completed_agent_worktree.ps1`가 없고 storage lifecycle의
활성 owner 라우팅이 없습니다. 검사기·AGENTS·storage 문서는 기준과 같습니다.
동일 소스라는 근거는 [기준 blob 영수증](baseline_source_receipt.json)이며,
별도의 깨끗한 기준 checkout에서 재실행했다고 주장하지 않습니다.
스킬 미러 생성·검증과 10개 생성기 테스트는 통과했습니다.

헤드리스 최초 실행은 메뉴 안개 캐시 3개 누락으로 엔진 exit 0 / 래퍼 exit 1이었습니다.
[최초 로그](headless_initial_cache_missing.txt)를 보존했습니다.
형제 `mt_b_asset_landing_20260911`의 source/import SHA가 모두 맞는 3개 ctex만
[해시 검증 복사](fog_cache_repair.json)했고 재실행은 통과했습니다.
최초 형제 트리 캐시 씨딩은 [영수증](cache_seed.json)에 있습니다.
headless import는 실행하지 않았고 본 트리 에디터/게임을 종료하지 않았습니다.

정확한 접촉 경로는 [목록](touched_paths.txt)에 있습니다.

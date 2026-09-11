# 불씨 상단 HUD 통합 — 배치 4 검증 보고

격리 브랜치 `codex/ember-top-hud-consolidation-20260911`, 기준 커밋
`6feda4fe589c8af34f4c14ed5b419c67a2845aa4`에서 구현했습니다.
워크트리: `C:/codex_gate_trees/ember_top_hud_consolidation_20260911`.
본 트리 편집·통합·푸시 없이 후보 브랜치에만 커밋합니다.
최종 tip은 제출 응답 및 `git rev-parse codex/ember-top-hud-consolidation-20260911`로 확인합니다.

## 최종 게이트

| 검사 | 결과 | 실제 종료 코드 / 증거 |
|---|---|---|
| 집중 스모크 3종 | PASS=3 FAIL=0 TOTAL=3 | 0, [final_smokes.log](final_smokes.log) |
| 상단 줄 | 930 checks, 정지 121회 호출 → 최초 redraw 1회 | 위 로그 ROW_RETAINED / ROW_MAXIMUM_PAIR |
| 프레젠테이션 | 173 checks, ok | 위 로그 |
| 스코어/통화 | 160 checks, ok | 위 로그 |
| 접촉 GDScript 9개 경고 | 경고 0, 9/9 checked | 0, [warnings.log](warnings.log) |
| 헤드리스 로드 | graceful headless shutdown complete | 0, [headless_load.log](headless_load.log) |
| 최종 Vulkan | 3해상도 × 14상태 = 42장 | 각 0, [760×750](final_760x750.log), [2020×1246](final_2020x1246.log), [760×400](final_760x400.log) |
| 픽셀 게이트 | 3해상도 × 부분 상태 2 = 6/6 통과 | 0, [final_pixel.log](final_pixel.log), [pixel_receipt.json](pixel_receipt.json) |
| CI/pre-push 목록 대조 | 각각 463개, 차이 0 | 0, 전체 야간 스모크 실행을 뜻하지 않음 |
| git diff --check | 통과 | 0 |

저장소 래퍼 내부의 `-AllowDuringPlay`, BelowNormal 우선순위와 `finally` 복원을 사용했습니다.
래퍼의 공개 인자에는 해당 스위치가 없으므로 외부에 중복 전달하지 않았습니다.
고유 PID/시각 로그를 사용했고 사용자의 게임·에디터를 종료하지 않았습니다.
캡처는 실제 scene drawer → retained host → top-mini renderer를 타는 Vulkan 픽셀입니다.
배경·패들은 QA 기준물이며 실제 전투 시뮬레이션 전체를 실행한 성능 증거는 아닙니다.

## 변경 파일과 이유

제출 allowlist는 총 174개 경로입니다: 구현·테스트·기존 문서/측정기 12개와
본 QA 폴더 162개. [changed_paths.txt](changed_paths.txt)에 개별 경로를 전부 기록했습니다.

| 파일 | 변경 |
|---|---|
| `godot/scripts/hud/ember_top_mini_row_renderer.gd` | 바깥 숫자·축약 칩·폰트 예약 폭 제거. slots/icon_slots=maximum. 기존 불꽃 프레임 0의 어두운 실루엣을 금속 받침 뒤에 배치. 레일 끝 다이아몬드 캡을 기존 삼각형 배치에 포함. 줄 예산 40. |
| `godot/scripts/hud/scoreboard_renderer.gd` | 사용하지 않는 최대치>10 축약 키만 제거. current/max/rules/animation 키 유지. |
| `godot/scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd` | 불씨 HUD context 생성 및 merge 제거. |
| `godot/scripts/hud/stage1_pillar_ui_renderer.gd` | 불씨 셀 레이아웃·텍스트·draw 경로 제거. 금화/무혼 셀 표현은 유지. 좌측 여백 부족 시 두 셀을 플레이필드 안에 놓고 폰트 반올림 폭까지 재검사. |
| `godot/tests/support/ember_scoreboard_currency_fixture.gd` | 제거한 불씨 HUD context merge 삭제. |
| `godot/tests/ember_scoreboard_currency_smoke.gd` | 불씨 셀 부재·stale context 무시·실제 통화 draw dispatch·좁은/넓은 창 fit 단언으로 전환. 중앙 점수 데이터 및 레거시 검사 유지. |
| `godot/tests/ember_top_mini_row_smoke.gd` | 숫자 0, 최대 슬롯 유지, 실루엣/받침, 모든 레일 정점의 화면 내 배치, 개별 10~12번째 슬롯 연출, 40 draw 예산, 32 draw 스트레스 단언. |
| `godot/tests/ember_round_presentation_smoke.gd` | 기존 바깥 숫자·draw 영수증을 새 계약으로 갱신. get_display_counts 호환 검사·배너·지도·픽업·정리 계약 유지. |
| `godot/tests/ember_top_mini_row_visual_qa.gd` | before/after 출력 경로, 통화 HUD 실제 호출 캡처, 독립 slot 메타데이터, 40 draw 제한. |
| `docs/qa_evidence/ember_top_mini_row_20260911/analyze_captures.py` | 기존 측정기를 RGB 산술 평균 기준으로 확장. before/after 각각의 실제 슬롯 메타데이터 사용. 폐기된 숫자/칩 측정 제거. |
| `docs/godot_port_architecture.md` | 전체 슬롯·중앙 LED 숫자 소유·40 draw 계약 명시. |
| `docs/godot_module_ownership_ledger.md` | 불씨 통화 셀 및 축약 소유권을 새 구현에 맞게 수정. |
| 본 QA 폴더 | 최종/역방향/초기 진단 로그, 126개 PNG, 9개 영역 JSON, 픽셀·캐시 영수증, 보고서와 정확한 제출 파일 목록. |

게임 규칙, 이동, 스킬, 점수 판정, 승패, run-life 데이터, 지도/정산 표시, 중앙 LED 디자인은 변경하지 않았습니다.
새 에셋·베이크·씬 노드·Signal이 없고 리테인드 위임 인자 11개,
`is_final_extinguish_active()` 인자 0, `clear(now_msec)`, `get_display_counts()`,
`get_last_draw_count()`, `prewarm_banner_chrome()` 및 프리웜 소유자 두 곳을 유지했습니다.

## RGB 평균 휘도 전후

각 슬롯의 실제 영역에서 x열별 y최대 RGB 산술 평균을 구하고, 그 열들의 최대를 슬롯 피크로 삼았습니다.
켜진 슬롯은 그 피크들의 중앙값, 꺼진 슬롯은 각각 판정합니다. 배경은 row_off 대조입니다.
기존 스크립트의 Rec.709 가중 휘도와 혼용하지 않고 전후 모두 RGB 평균으로 재측정했습니다.

| 해상도 | 플레이어 상태 | 켜짐 전→후 | 꺼짐 전→후 | 꺼짐/켜짐 전→후 | 배경 차이 전→후 |
|---|---|---:|---:|---:|---:|
| 760×750 | 4/7 | 186.67→186.67 | 77→77 | 41.25%→41.25% | +57.33→+57.33 |
| 760×750 | 8/12 | 183.67→183.67 | 77→77 | 41.92%→41.92% | +57.33→+57.33 |
| 2020×1246 | 4/7 | 191.67→191.67 | 85→85 | 44.35%→44.35% | +65.33→+65.33 |
| 2020×1246 | 8/12 | 190→190 | 85→85 | 44.74%→44.74% | +65.33→+65.33 |
| 760×400 | 4/7 | 179.50→179.50 | 77→77 | 42.90%→42.90% | +57.33→+57.33 |
| 760×400 | 8/12 | 176.50→177.17 | 71.33→87 | 40.41%→49.11% | +51.66→+67.33 |

8/12의 이전 측정은 9개 실제 불꽃 슬롯 중 빈 자리 1개이며, 이후에는 빈 자리 4개 모두 같은 표의 값을 만족합니다.
760×400의 차이는 축약/숫자 폭 제거에 따른 fit 및 픽셀 래스터 위치 변화입니다.
받침 색과 켜진 불꽃 색/광량 계수는 변경하지 않았습니다.
최초 실루엣을 받침 위에 놓았을 때 39.02~39.38%로 실패하여, 받침 뒤로 옮겨 해결했습니다.

## draw 수와 폭

| 조건 | 변경 전 | 변경 후 |
|---|---:|---:|
| 7/7 플레이어 + 3/3 보스 정지 | 16 | 12 |
| 4/7 플레이어 + 3/3 보스 정지 | 13 | 12 |
| 12/12 플레이어 + 3/3 보스 정지 | 19 | 17 |
| 8/12 플레이어 + 3/3 보스 정지 | 18 | 17 |
| 12칸 플레이어 + 7칸 보스 차감 최대 | 핸드오프 참조 29 | 직접 실행 27 |
| 양측 최대 12칸 + 완전한 차감 FX | 이번 스트레스 추가 | 32 |

양측 12칸의 산술 상한은 슬롯 쿼드 24 + 소켓/레일 배치 2 + flare/smoke/spark 6 = 32입니다.
요청한 40 상한은 8 draw 여유를 남깁니다. 원래 밀도 조건은 숫자 제거로 27이므로,
핸드오프의 “반드시 30 초과” 예측을 실측 결과로 오인하지 않습니다.
3개 해상도에서 실제 maximum 슬롯과 레일 캡이 플레이필드 폭 안에 들어가는 기하 검사 및 픽셀 검사를 통과했습니다.
통화 HUD는 기존 2셀 경로가 좁은 좌측 여백에서 음수 좌표를 반환하는 문제를 캡처로 확인해 최소 보정했습니다.
offset 190의 폰트 반올림 0.91px 초과도 재계산으로 해소했습니다.

## 역방향과 원복

| 임시 변경 | 실제 검출 | 종료 코드 |
|---|---|---:|
| 상태 키에서 player_max만 제거 | `maximum-only change must invalidate retained pixels`, [로그](reverse_player_max.log) | 1 |
| _draw_ember_hud 및 텍스트 helper/호출 복원 | `Ember mode currency dispatch excludes _draw_ember_hud`, [로그](reverse_currency_dispatch.log) | 1 |
| 받침/레일을 빼고 실루엣만 유지 | 빈 자리 배경 차이 [0,0,0,0], +45 게이트 RED, [로그](reverse_silhouette_pixel.log) | 1 |

역방향 3종은 모두 임시 패치로 실행한 뒤 정확히 원복했습니다. 최종 스모크/경고/로드/캡처는 원복 후 증거입니다.
`reverse_currency.log`는 텍스트 helper를 함께 복원하기 전의 파싱 실패로, 유효한 역방향 증거로 세지 않습니다.
`smokes.log`의 프레젠테이션 실패는 캐시 복사 중 plaza 동전 ctex가 아직 없던 환경 오류이며,
`currency_fit.log`의 실패는 보정 중인 반올림 폭 검사입니다. 최종 로그와 혼동하지 않도록 보존했습니다.

## 캡처

| 해상도 | 전체 12슬롯 | 부분 4/7 | 부분 8/12 | 차감 중간 | 0 정착 | 통화 HUD |
|---|---|---|---|---|---|---|
| 760×750 | [보기](after/captures/compressed_12_760x750.png) | [보기](after/captures/partial_4_7_760x750.png) | [보기](after/captures/compressed_8_760x750.png) | [보기](after/captures/deduction_760x750.png) | [보기](after/captures/zero_settled_760x750.png) | [보기](after/captures/currency_760x750.png) |
| 2020×1246 | [보기](after/captures/compressed_12_2020x1246.png) | [보기](after/captures/partial_4_7_2020x1246.png) | [보기](after/captures/compressed_8_2020x1246.png) | [보기](after/captures/deduction_2020x1246.png) | [보기](after/captures/zero_settled_2020x1246.png) | [보기](after/captures/currency_2020x1246.png) |
| 760×400 | [보기](after/captures/compressed_12_760x400.png) | [보기](after/captures/partial_4_7_760x400.png) | [보기](after/captures/compressed_8_760x400.png) | [보기](after/captures/deduction_760x400.png) | [보기](after/captures/zero_settled_760x400.png) | [보기](after/captures/currency_760x400.png) |

파일명 `compressed_*`는 기존 QA case 식별자를 유지한 것으로, 변경 후 구현에는 축약이 없습니다.
`static_7_3`, `static_repeat`, `intro`, `zero_hold`, `last_banner`, `thin_margin`, `hidden_margin`, `row_off`도 각 해상도에 있습니다.
정지 반복 캡처는 바이트 동일하며 row_off 대조와는 다릅니다.

캐시 복사는 [cache_seed.json](cache_seed.json)에 기록했으며 12.27GB, 해시 일치 파생물 2,658개입니다.
소스/임포트와 캐시를 공유하지 않았고 `.godot`는 커밋하지 않습니다. 후보 워크트리는 잠금 및 review_pending으로 보존합니다.

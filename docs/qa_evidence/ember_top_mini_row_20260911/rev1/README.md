# 불씨 상단 줄 rev1 픽셀 수정

브랜치: `claude/ember-top-mini-row-20260911`

선행 후보: `f6059bd3b52bb4c576460d385934d46036c60c70`

같은 격리 트리 `D:/codex_tmp/bosspong_ember_top_mini_row_20260911`에서 이어 작업했습니다.
본 트리 편집·통합·푸시는 하지 않았습니다.

## 결과

R1: 모든 자리에 바닥·몸통·입술·속 홈을 채운 4겹 금속 받침을 남깁니다.
꺼진 자리에는 불꽃을 그리지 않습니다. 불꽃이 있는 받침과 빈 받침으로 형태가 갈립니다.
기존 저알파 회색 불꽃 복제를 제거했습니다.

R2: 축약 칩은 같은 받침 위에 `2` 또는 `3`을 표시하며 `+`는 없습니다.
9개 불꽃 자리 + 1개 축약 자리, `current > 9` 판정, 바깥 `현재/최대` 숫자는 유지합니다.

R3: 얕은 금색 레일이 미니판과 받침을 잇습니다. 바깥 숫자의 색 강도를 0.62로 낮췄고
폰트·치수·좌우 배치는 유지했습니다. 레일과 받침은 편당 삼각형 배치 1회입니다.
새 베이크 조각이나 메시 리소스·이미지 캐시는 없습니다.
채운 면 제출은 기존 저장소의 RenderingServer 패턴과
[Godot 4.6 API](https://docs.godotengine.org/en/4.6/classes/class_renderingserver.html#class-renderingserver-method-canvas-item-add-triangle-array)를 따릅니다.

R4: scene drawer의 presentation 갱신은 overlay deps와 같은 원시
`ember_run_life_state`, `round_flow_state` 객체를 `get_instance`로 읽습니다.
스코어 투영 및 `stakes.ember_row` 전달 경로는 유지합니다.
캐시에서 round만 null인 경우와 round/ember가 모두 null인 경우를 각각 실행했습니다.

## 픽셀 수치: 8/12 부분 상태

동일 셀 좌표에서 열별 최대 휘도를 구하고, 그 최댓값을 셀 피크로 사용합니다.
켜진 불씨 기준은 8개 셀 피크의 중앙값입니다. 휘도는 저장된 8-bit RGB에
`0.2126R + 0.7152G + 0.0722B`를 적용한 값이며 감마 선형화는 하지 않습니다.
이 계산을 전후 캡처에 똑같이 적용했습니다. 지시문의 반올림 수치와는 소폭 차이가 있습니다.

| 해상도 | 켜진 불씨 전/후 | 빈 자리 전 → 후 | 배경 대비 증가 | 켜진 불씨 대비 | 칩 전 → 후 | 바깥 숫자 전 → 후 |
|---|---:|---:|---:|---:|---:|---:|
| 760×750 | 180.45 / 180.45 | 32.15 → 82.52 | +63.52 | 45.73% | 48.16 → 93.59 | 249.03 → 154.95 |
| 2020×1246 | 186.60 / 186.60 | 33.15 → 90.66 | +71.66 | 48.59% | 48.16 → 93.59 | 249.03 → 154.95 |
| 760×400 | 173.70 / 173.70 | 31.15 → 76.59 | +57.59 | 44.09% | 43.09 → 76.59 | 191.67 → 120.66 |

배경 피크는 세 해상도 모두 19입니다. 칩도 각각 +74.59 / +74.59 / +57.59입니다.
빈 자리는 모두 목표인 배경 대비 +45 이상 및 켜진 불씨의 40~55%를 만족합니다.

추가한 4/7 부분 상태의 빈 자리 세 개도 모두 통과했습니다.

| 해상도 | 빈 자리 피크(3개 모두) | 켜진 불씨 대비 | 바깥 숫자 피크 |
|---|---:|---:|---:|
| 760×750 | 82.52 | 44.93% | 154.95 |
| 2020×1246 | 90.66 | 48.01% | 154.95 |
| 760×400 | 82.52 | 46.68% | 152.95 |

[분석 로그](pixel_analysis.txt), [셀별 열 최대값·캡처 해시](pixel_receipt.json),
[재실행 분석기](../analyze_captures.py).
모든 셀 영역은 실제 레이아웃 값에서 내보낸 `captures/regions_*.json`에 있습니다.
4/7은 이번에 새로 추가한 캡처여서 선행 후보의 전 수치는 없습니다.

## 실제 게이트와 반증

| 검사 | 결과 |
|---|---|
| [최종 집중 스모크](final_smoke.txt) | PASS=4 FAIL=0 TOTAL=4, 실제 프로세스 exit 0 |
| 새 줄 씰 | 138 checks, ok |
| 기존 표현 씰 | 174 checks, ok |
| 기존 retained host / 통화 씰 | ok / 151 checks, ok |
| [변경 GDScript 5개 경고 검사](warnings.txt) | 경고 없음, exit 0 |
| [헤드리스 로드](headless_load.txt) | graceful shutdown, passed, exit 0 |
| Vulkan [760×750](vulkan_760x750.txt) / [2020×1246](vulkan_2020x1246.txt) / [760×400](vulkan_760x400.txt) | 각 13장, 합계 39장, 모두 exit 0 |
| 픽셀 분석 | 3해상도 × 부분 상태 2개, exit 0 |
| [CI/pre-push 목록](ci_inventory.txt) | 463/463, missing=6 allowed=6 new=0 stale=0 errors=0, exit 0 |

최종 스모크 로그의 `WRAPPER_EXIT=` 한 줄은 외부 PowerShell 변수 미설정으로 비어 있습니다.
터미널 결과의 실제 프로세스 종료 코드는 0이며 [실행 영수증](exec_exit_codes.json)에
세션 식별자와 함께 기록했습니다. 스모크 래퍼의 요약과 최종 통과 줄도 보존했습니다.

| 역방향 | 실제 검출 |
|---|---|
| [선행 후보 픽셀을 새 분석기에 입력](red_original_pixels.txt) | 빈 자리 배경 대비 +13.15로 +45 단언 실패, exit 1 |
| [scene drawer의 round 조회만 cached로 되돌림](red_cached_only_waiting.txt) | 두 null 스텁에서 first_draw=0, starts=0; PASS=0 FAIL=1, exit 1 |
| 원복 후 같은 새 씰 | 두 스텁 모두 first_draw=7, starts=1, expired_draw=0; 138 checks, ok |

R4 주입은 한 줄 패치로 원복했습니다. 배너 시작 시각이 두 드라이버/반복 호출 사이에
변하지 않고, 만료 후 같은 상태에서 재시작하지 않는 것도 검사합니다.
선행 후보의 최대치 키 누락 및 animated 누락
[RED 1](../red_missing_player_max.txt) / [RED 2](../red_missing_animated.txt)은
검출 경로를 바꾸지 않아 기존 실행 증거를 재사용했습니다. 해당 정방향 씰은 이번에 재실행했습니다.

초기 실행의 기존 표현 씰 실패 세 개는 받침 추가/꺼진 불꽃 제거 전 draw 수를 기대하던
단언이었습니다. 새 실제 발행 수에 맞게 개정했으며 [초기 실패 로그](initial_smoke.txt)를 보존했습니다.

## draw 및 계약

| 상태 | 줄 draw |
|---|---:|
| 규칙 없음 / 여백 19 | 0 |
| 7/7 대 3/3 정지 | 16 |
| 4/7 대 3/3 정지 | 13 |
| 8/12 대 3/3 정지 | 18 |
| 0/7 대 3/3 정지 | 9 |
| 최대치 12 대 7, 차감 100 / 400 / 650 / 950 / 1400ms | 21 / 27 / 25 / 20 / 20 |
| 최대 켜짐 밀도, 양쪽 각각 차감 400ms | 29 / 29 |
| LOD 60/144fps, 차감 400ms | 21 |
| 마지막 불씨 배너 동시 표시 | 줄 8 + 기존 배너 19 = 27 |

정지 121회 호출에서 `redraw_request_count=1`, 연출 중에는 같은 키여도
`animation_redraw_delta=1`입니다. 세 해상도의 정지 반복 PNG는 각각 바이트까지 같습니다.
삼각형 배치는 실제 CanvasItem RID에 제출하며, 스모크 기록 캔버스도 실제 RID를 만들고 해제합니다.

11인자 host 위임, 상태 키, animated, 배너 상태 머신, 0인자
`is_final_extinguish_active()`, CI/pre-push 및 QA PowerShell 래퍼는 선행 후보와
내용이 같습니다. `get_last_draw_count()`, `clear(now_msec)` 등 기존 훅도 바꾸지 않았습니다.
본 트리 에디터/게임을 종료하거나 headless import를 실행하지 않았습니다.

## 캡처 검토와 범위

- [8/12, 760×750](captures/compressed_8_760x750.png)
- [8/12, 2020×1246](captures/compressed_8_2020x1246.png)
- [8/12, 760×400](captures/compressed_8_760x400.png)
- [4/7, 2020×1246](captures/partial_4_7_2020x1246.png)
- [0 도달 정지](captures/zero_settled_760x750.png)
- [차감 중간](captures/deduction_760x750.png)
- [배너 동시 표시](captures/last_banner_760x750.png)
- [얇은 상단 여백](captures/thin_margin_2020x1246.png)

빈 받침과 불이 켜진 받침이 구분되고, 받침이 레일을 통해 금색 판에 연결됩니다.
물방울 오독을 줄이기 위한 받침 형태를 적용했으며 불꽃 원본·심지는 재제작하지 않았습니다.
좁은 760×400 창에서는 전체 게임과 글자도 작아집니다. 휘도 기준은 이 실제 출력 크기에서 통과했습니다.

캡처는 실제 scene drawer → retained host → renderer 경로와 하단 오브를 사용하는 QA 장면입니다.
전투 배경/패들은 위치 기준물이며 전체 전투 시뮬레이션은 아닙니다.
전체 nightly는 실행하지 않았습니다. 선행 보고의 생명 규칙 fixture·하네스 실패는
이번 범위에서 수정하거나 재실행하지 않았습니다.

이번 커밋은 기존 파일 7개 수정과 새 증거 57개, 총 64개 경로입니다.
정확한 경로는 [목록](touched_paths.txt)에 있습니다.

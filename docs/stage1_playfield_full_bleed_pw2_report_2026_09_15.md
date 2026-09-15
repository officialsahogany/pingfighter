# PW-2 배치 B 구현 보고서 — 2026-09-15

이 문서의 **배치 B 절이 현재 판정**이다. 뒤쪽 배치 A 보고서는 당시 증거를 보존한 이력이며, 그 안의 x=127 및 B 미실행 표기는 현재 상태를 뜻하지 않는다.

## B1. 판정과 격리 상태

**배치 B 구현 완료, review_pending. 착지는 관제탑.**

- **기능 GREEN:** 최종 회귀 **24/24**, wrapper exit 0. PW-1 9 + PW-2 A 4 + rev1 3 + B 3 + 인접 공 owner 3 + 변신 HUD 2.
- **정적/로드 GREEN:** 접촉 GDScript **22/22** warning scan, headless load, scoped diff check 모두 exit 0.
- **CI 목록 GREEN:** immutable tree `03de0114fa2ab61f842048696347bbcf89653a9c`, CI/pre-push **556종 일치**, 기존 허용 누락 5, 새 누락 0, stale 0.
- **Vulkan GREEN:** 최종 소스의 달지 Stage 1 **세 해상도 3/3**, 실제 공 드라이버 반사·범퍼 링 밝기·서브·랠리·전리품·ROUTE_AIM 전후·표준 tree_quit 및 wrapper exit 0.
- **의도된 RED:** 지정 반증 4개 모두 wrapper exit 1. 복구 후 네 파일 SHA-256 일치, 최종 씰 재통과.
- **수정한 하네스 RED:** 기존 rev1 첫 접근 실험은 범퍼로 공이 아래로 되돌아오는 경로를 금지해 assert 후 timeout. 이동 비교 표본을 네 경우 모두 기존 벽 전용 코트로 명시했다. B 공 모델은 새 씰에서 직접 검증한다. 또 초기 Vulkan QA가 보유한 리소스 참조를 종료 전에 해제해 최종 세 실행의 native exit 0을 확인했다.
- **남은 종료 경고:** Vulkan의 `ObjectDB instances leaked at exit` 경고는 남는다. 기존 A 보고서에도 남아 있던 경고이며 전체 엔진 종료 누수 수리를 주장하지 않는다.
- **미실행:** CI 556종 전체·nightly, 모바일 실기, 모든 보스/아이템 조합의 장시간 자유 랠리, 독점 프로세스 성능 측정. 아래 결과는 명시된 범위의 증거다.

| 항목 | 값 |
| --- | --- |
| 시작 기준 HEAD | `f4862d8cb54f1c5cbfd28983e59be92fb5bed299` — 사용자 지정 하한 `154a60e6a` 이후 최신 HEAD |
| 브랜치 | `codex/stage1-playfield-full-bleed-20260915` |
| 격리 트리 | `C:/codex_gate_trees/frame_cost_p1_20260911` |
| 검증 코드 tip | `7548b31b055ccf105b607fa6a065371f2383bd16` |
| 보고서 포함 tip | 위 코드 tip의 보고서 전용 후속 커밋. 최종 응답 SHA 또는 해당 브랜치의 `git rev-parse`로 확인 |
| 본 트리 마지막 읽기 HEAD | `f4862d8cb54f1c5cbfd28983e59be92fb5bed299` |
| 처분 | review_pending, 기존 PW-1 worktree lock과 ignored 증거 보존 |

깨끗한 기존 격리 트리를 확인하고 재사용했다. 이전 A tip `3ceec827931eed5f64edd0cb5bc30d97de82adec`가 새 기준의 조상임을 확인한 뒤, 사용자 지시에 따라 브랜치를 새 기준 위로 옮겼다. 이전 rev1 tip/브랜치는 유지했다. 본 트리 소스·인덱스 편집, 통합, 푸시, 아라울 PNG/배선 WIP 반입, 새 전체 시딩 및 캐시 복제를 하지 않았다. 실행 중인 본 트리 에디터를 유지했다.

| 분리 | SHA |
| --- | --- |
| B 물리·상태·geometry owner | `245eab425c612e4c0adb63c15a21904851c83278` |
| B 피드백 | `e40e05958695d140cdc74e0093dc64cecf88fa7a` |
| B 씰·Vulkan wrapper | `bd887cb51f219ccab88d3ba53c33eeea97828e09` |
| CI 등록 | `7548b31b055ccf105b607fa6a065371f2383bd16` |

## B2. 구현과 소비자

### 공용 geometry와 캐시

`battle_hud_obstacle_context`는 현재 캐릭터 설정의 슬롯 수, 아이템 용량, 뷰포트, 퍽/펫 구성, 보스 변형 및 실제 카드 owner 준비 상태로 geometry 키를 만든다. 카드 상단과 크기는 기존 HUD 준비 및 카드 renderer의 `build_card_layout` / `BossCardSpec.get_tray_rect`에서 얻는다. 카드가 아직 없으면 유령 사각형을 만들지 않는다.

`battle_hud_obstacle_layout.build_obstacles`는 `stage1_pillar_ui_layout.get_field_anchors`만 소비한다. 원 3개 + 스킬 오브 N개 + 트레이 2개, 즉 **6종 / 총 N+5개**다. 달지 기본 N=5에서는 10개다. 760 배열은 비어 있으며 owner context에 새 키도 넣지 않는다. 배열과 각 Dictionary는 read-only, 같은 키는 같은 배열 참조다. 키가 변하면 새 배열로 교체한다.

기존 ball prewarm 경로에서 geometry를 준비한다. 최종 Vulkan 세 실행 모두 장애물 build_count=1, 이후 실제 owner context 10회 조회에도 재생성 0이었다. 새 텍스처·첫 draw 리소스 로딩·AI 컨텍스트 주입은 없다.

일반 폼은 설정 max_slots의 빈 소켓도 포함한다. **혼딸기 4칸 / 오딘 1칸 / 백린 탑승 2칸**으로 HUD가 대체되면 기존 폼 renderer의 궤도 매개변수를 공용 앵커에 전달하고, 숨겨진 일반 소켓 판정을 제거한다. 복귀 시 설정 슬롯 수를 복원한다. 세 폼의 기존 렌더 위치와 새 와이드 위치를 바이트 비교하고, 실제 owner가 생성한 범퍼 중심과도 대조했다. 760 변신 context의 키는 추가하지 않는다.

### 실제 공 경로와 상태

`ball_update_context` owner-state → 프레임 컨텍스트 → `ball_motion_event_processor._build_step_context`의 명시적 전달 → `ball_motion_stepper` → detector 순서다. 중간 whitelist에서도 **같은 배열 참조**를 전달한다. 충돌 순서는 기존 sand → wall 다음 **HUD → brick**이며, substep에서 첫 범퍼 하나만 반환한다.

원은 안쪽으로 접근할 때만 확장 반지름 밖으로 분리하고 법선 반사한다. 사각은 최소 침투 축으로 분리하며 해당 법선으로 들어오는 경우에만 반사한다. 반사 속력 보존, `play_wall_hit(abs(v dot n))`, `hud_obstacle / 0.58` hit pulse, 오버드라이브 반사 통지를 검증했다. 황금 궤적 벽 보너스와 충전가방은 지급하지 않는다. 보상 spy의 일반 벽 양성 대조도 통과했다.

`hud_obstacle_hit_state`는 id별 마지막 접촉 시각과 연속 접촉 수를 소유한다. 벽·빈 이동은 연속 수를 유지하며, 패들/다른 장애물은 끊는다. 서브·리셋·점수·공 비활성·760 강등은 펄스와 연속 수를 지운다. 진단용 누적 escape_count만 유지한다.

A9는 **20번째 연속 실제 범퍼 접촉**에서 y에 ±1.5를 더하고 연속 수를 다시 센다. 기존 y의 부호를 따르고 y=0이면 전장 중앙 방향을 택한다. 난수는 쓰지 않는다. 인공 수평 통로(실제 아이템 트레이 맞은편에 테스트 사각 하나 추가)에서 20접촉 / 보정 1회 / 속도 (20,-1.5)를 확인했다. Vulkan QA 각 시퀀스에서는 escape_count=0이었다. 장시간 자연 랠리에서 발생률을 측정한 결과는 아니다.

### 피드백

`hud_obstacle_feedback`가 실제 HUD가 끝난 뒤 공용 배열의 원 링/사각 외곽선을 그린다. 250ms 동안 최대 0.60의 밝은 오버레이가 선형으로 사라진다. 기존 retained host 풀을 사용해 모든 대상에 같은 경로를 적용했다. 새 비트맵·텍스처 prewarm 변경은 없다. 생명주기 경계에서는 상태를 비워 잔상을 제거한다.

### A6와 이전 rev1 비교 씰

보스 AI 및 예측 소스는 바꾸지 않았고 `hud_obstacles`도 전달하지 않았다. 초기 기존 guard fixture는 상향 첫 접근이 범퍼에서 하향으로 돌아오자 `first approach must terminate at the boss` assert 뒤 빈 결과를 읽으며 멈췄다(`regression_first.log`, wrapper 18 PASS / 1 timeout RED).

rev1 fixture의 네 표본에 동일하게 `context.erase("hud_obstacles")`를 적용해 **이동 폭 스케일만 비교하는 기존 벽 전용 실험**임을 명시했다. 임계값·seed·200회 표본·분포·AI는 그대로다. 이는 범퍼를 포함한 전체 모델의 가드율이 GREEN이라는 증거가 아니다.

| 통제 표본 | 방어율 | 방향 반전 평균 | timeout |
| --- | --- | --- | --- |
| 760 / 스케일 기본 | 85.5% | 1.375 | 0 |
| 1334 / 스케일 기본 | 84.0% | 1.655 | 0 |
| 760 / 스케일 OFF | 85.5% | 1.375 | 0 |
| 1334 / 스케일 OFF | 64.5% | 1.010 | 0 |

## B3. 씰·반증·바이트 동일성

로그 루트는 격리 트리의 `godot/.godot/pw2_b/`다. 아래 최종 GREEN은 반증 복구 이후 소스다.

| 게이트 | 증거 | 결과 |
| --- | --- | --- |
| PW-1 9 + A 4 + rev1 3 + B 3 + 공 owner 3 + 변신 HUD 2 | `final_smokes.log` | `PASS=24 FAIL=0 TOTAL=24`, exit 0 |
| 접촉 GDScript 22개 | `final_warnings.log` | checked 22/22, no warnings, exit 0 |
| headless load | `final_load.log` | passed / tree_quit, exit 0 |
| CI/pre-push immutable inventory | `final_inventory.log` | 556 / allowed 5 / new 0, exit 0 |
| 세 해상도 Vulkan | `final_vulkan.log` | 3 PASS, native 및 wrapper exit 0 |
| 기준선..코드 tip 및 stage된 파일 diff check | Git | exit 0 |

| 지정 반증 | 로그 | 실제 RED |
| --- | --- | --- |
| a. stepper의 HUD detector 호출 제거 | `reverse_a_no_detector_call.log` | 씰 7, 0 PASS / 1 FAIL, exit 1 |
| b. owner-state 주입 제거 | `reverse_b_no_context_injection.log` | 씰 7 접근/사각/20접촉 실패, 760·분리 방향 음성 레그 유지, exit 1 |
| c. 공용 gauge x를 147→157 | `reverse_c_shift_gauge.log` | A 씰 1 + B 씰 6 함께 0 PASS / 2 FAIL, exit 1 |
| d. 여백 훅을 기존 대칭 여백으로 복원 | `reverse_d_remove_margin_hook.log` | A 씰 1, 0 PASS / 1 FAIL, exit 1 |

임시 hunk를 원위치로 되돌린 뒤 detector 호출 파일·context·anchor·margin owner의 SHA-256이 반증 전 값과 모두 같았다. reset/checkout/stash/clean을 사용하지 않았다.

760 바이트 비교는 **실제 시작 기준 f4862d8cb**의 네 공 owner(context/stepper/detector/event processor)를 임시 적용해 같은 fixture를 실행했다. 760 컨텍스트 키 + 세 발사 × 12스텝의 위치·속도·전체 step 결과를 직렬화한 SHA-256은 후보와 기준선 모두 다음 값이다. 이 값을 씰 7(d)에 고정했다.

`3afce33d2fc2fd9b31527065c6e9b14a088c212f52fb6fb68a0fd86731980677`

기준선 로그 `baseline_760_trace.log`는 B 기능이 없으므로 전체 씰 7은 예상대로 exit 1이며, 760 레그는 같았다. 760의 모든 게임 상황을 전수 비교했다는 뜻은 아니다. 기존 레이아웃 바이트 씰도 최종 24종 안에서 통과했다.

## B4. A4 미러 표와 실제 화면 수치

B는 착지된 A 및 x=147 정정을 이어받았다. `offset`은 전장 원점, `s=game_size.y/750`, W=1334다.

| 요소 | 기존 760 경로 | 현재 와이드 전장 좌표/정책 |
| --- | --- | --- |
| 기력구슬 | 왼쪽 외부 열, PW-1 화면 클램프 | **(147,650), r55** |
| 일반 초식구슬 | 게이지 주변 기존 궤도 | 같은 궤도, r24, 설정 max_slots; 활성 폼은 실제 대체 궤도 |
| 플레이어 활주구슬 | 오른쪽 외부 열 / 하단 | **(W-91,653), r55** |
| 보스 활주구슬 | 오른쪽 외부 열 / 상단 | **(W-91,112), r55** |
| 액티브 트레이 | 아래 가로 | 우측 세로, 오른쪽 끝 W-34, 중심 y390 |
| 보스 카드·망펫 레일 | 왼쪽 필러 중앙 스택 | 왼쪽 x24, 실제 top_limit+8, 현재 카드 크기 |
| 퍽 스트립 | 왼쪽 외부 열 | offset.x+6s, 기존 y52s/폭52s |
| 상태 오브 | 기력/활주구슬 추종 | 공용 새 중심 추종 |
| 통화·M/TAB | 바깥 plaque/fallback | 전장 안 왼쪽 plaque, 기존 hit rect 게시 |
| 점수·불씨 | 상단 여백 | 전장 위 overlay, 범퍼 대상 아님 |
| 툴팁·튜토리얼 | 기존 anchor 및 화면 clamp | 공용 오브/슬롯 rect를 추종, clamp 유지 |

Rect 표기는 (x,y,width,height), framebuffer px다. 캡처는 달지 기본 오브 5칸/아이템 용량 3칸이다.

| 뷰 | 전장 rect (px) | 상단 board / 보스 hitbox 교차 높이 |
| --- | --- | --- |
| 1920x1080 | (0.00, 0.27, 1920.00, 1079.46) | 23.02px |
| 2020x1246 | (0.00, 55.16, 2020.00, 1135.68) | 24.14px |
| 2560x1600 | (0.00, 80.36, 2560.00, 1439.28) | 30.02px |

16:9 상단 board와 보스 hitbox의 실제 교차 높이는 **23.02px(약 15.99 전장 단위)**다. 지시문 A2의 초기 추정 11단위보다 크다. 이는 rect 교차 측정이며 스프라이트 알파 픽셀 전수 가림 면적은 아니다. 실제 캡처로 함께 확인했고 보스 y는 이동하지 않았다.

| 요소 | 1920x1080 | 2020x1246 | 2560x1600 |
| --- | --- | --- | --- |
| 기력구슬 | (132.41, 856.64, 158.32, 158.32) | (139.31, 956.13, 166.57, 166.57) | (176.55, 1222.19, 211.09, 211.09) |
| 플레이어 활주구슬 | (1709.86, 860.96, 158.32, 158.32) | (1798.92, 960.68, 166.57, 166.57) | (2279.82, 1227.95, 211.09, 211.09) |
| 보스 활주구슬 | (1709.86, 82.31, 158.32, 158.32) | (1798.92, 141.47, 166.57, 166.57) | (2279.82, 189.75, 211.09, 211.09) |
| 아이템 트레이 | (1799.10, 462.28, 71.96, 198.62) | (1892.80, 541.23, 75.71, 208.97) | (2398.80, 696.37, 95.95, 264.83) |
| 보스 카드 | (34.54, 80.87, 198.36, 171.72) | (36.34, 139.96, 208.80, 180.60) | (46.06, 187.83, 264.48, 228.96) |
| 초식구슬 0 | (14.37, 944.84, 69.09, 69.09) | (15.12, 1048.93, 72.68, 72.68) | (19.16, 1339.79, 92.11, 92.11) |
| 초식구슬 1 | (16.88, 849.22, 69.09, 69.09) | (17.76, 948.33, 72.68, 72.68) | (22.50, 1212.30, 92.11, 92.11) |
| 초식구슬 2 | (71.06, 770.39, 69.09, 69.09) | (74.76, 865.39, 72.68, 72.68) | (94.74, 1107.19, 92.11, 92.11) |
| 초식구슬 3 | (159.43, 733.79, 69.09, 69.09) | (167.73, 826.88, 72.68, 72.68) | (212.57, 1058.38, 92.11, 92.11) |
| 초식구슬 4 | (266.27, 758.45, 69.09, 69.09) | (280.14, 852.83, 72.68, 72.68) | (355.02, 1091.27, 92.11, 92.11) |

## B5. 최종 Vulkan 증거

Godot 4.6.2, Forward Mobile / Vulkan 1.4.325, NVIDIA GeForce RTX 5070. 요청한 실제 framebuffer 크기와 1334×750 GPU readback을 확인했다. wrapper는 `-AllowDuringPlay`, 고유 로그 및 APPDATA 격리, finally 복구를 유지한다. 콘솔 shim의 자식 엔진이 Normal로 생성될 수 있어 최종 wrapper는 **실제 엔진 PID에 BelowNormal을 설정·검증**한다(21240 / 32864 / 18740).

최종 native 로그: `godot/.godot/pw2/run_33536_20260915092953255/stage1_<해상도>.log`.
PNG/geometry: `godot/.godot/pw2/captures/pw2_b_sealed_dalji_*`.

서브·랠리·비접촉 범퍼·실제 범퍼 접촉·벽 FX·전리품·ROUTE 전후 프레임을 각 해상도에서 저장했다. 범퍼 접촉은 실제 `battle_scene_ball_update_driver.update_ball`에 기력구슬 방향의 공을 보내고, 반사/상태 등록 뒤 framebuffer를 읽었다. 고정된 동일 공 위치의 비접촉 프레임과 링 띠를 비교했다. RGB 합 증가 >0.12인 픽셀 수는 다음과 같다.

| 해상도 | 밝아진 링 픽셀 / 측정 픽셀 | 캡처 시 남은 pulse | 장애물 수 / build 수 | native exit |
| --- | --- | --- | --- | --- |
| 1920x1080 | **2918 / 2939** | 0.3312 | 10 / 1 | 0 |
| 2020x1246 | **3215 / 3263** | 0.2352 | 10 / 1 | 0 |
| 2560x1600 | **5114 / 5219** | 0.1056 | 10 / 1 | 0 |

세 최종 범퍼 이미지를 직접 확인했다. 실제 카드 rect와 범퍼 rect의 스크린 변환도 모두 일치했다. pulse의 초기값 0.60, 125ms의 0.30, 250ms의 0은 씰 8에서 별도로 잠갔다.

- [1920x1080 범퍼 히트](../godot/.godot/pw2/captures/pw2_b_sealed_dalji_stage1_1920x1080_bumper_hit.png)
- [2020x1246 범퍼 히트](../godot/.godot/pw2/captures/pw2_b_sealed_dalji_stage1_2020x1246_bumper_hit.png)
- [2560x1600 범퍼 히트](../godot/.godot/pw2/captures/pw2_b_sealed_dalji_stage1_2560x1600_bumper_hit.png)

| PNG | SHA-256 |
| --- | --- |
| 1920x1080 | `537dcc3216bfa2c924491cd6875b1a30d164a28a5e061f355f5fe7536ca2a8b4` |
| 2020x1246 | `9e831cc20700e9949128238c8c012c88deb74a18db68effe4c31fdc9fe30bde8` |
| 2560x1600 | `1dfbf9ab4d2c1e845d59a6c20249a7e30ff620e3f8552f70c1c2e9cbd98bded4` |

초기 `vulkan_second.log`는 기능/픽셀 확인 후 native -1073741819, GPU RID 정리 오류로 RED였다. QA coroutine의 resource-bearing context/module 참조를 부모 종료 전에 비운 뒤 `vulkan_third.log`, 최종 `final_vulkan.log`가 exit 0이다. 최종에도 ObjectDB 경고는 남지만 signal 11/GPU RID 오류는 없었다. 변신 세 폼은 실제 renderer geometry와 owner 주입을 씰로 검증했으며 변신별 전체 Vulkan 전투 캡처는 별도로 실행하지 않았다.

## B6. 가정과 남은 범위

| 가정 | 현재 결과 |
| --- | --- |
| A1 | 폭1334 유지. 착지된 보스 폭 스케일 유지, 플레이어 속도 스케일 OFF 유지 |
| A2 | 정책 여백0, 종횡비 letterbox 유지. 상단 가림 실측은 B4 참고 |
| A3 | 착지된 장식 overlay 유지 |
| A4 | 착지 정정 x147 및 공용 앵커 사용. 대체 HUD 폼도 같은 geometry 경로 |
| A5 | 법선 탄성 반사·벽 소리·250ms 최소 펄스 적용. A9 때만 의도된 y 에너지 추가 |
| A6 | 보스 예측은 범퍼를 모름. 전체 범퍼 포함 가드율은 이 보고서의 GREEN 범위 밖 |
| A7 | 우상 보라 활주구슬이 보스 범퍼 |
| A8 | 760/ROUTE/tower 비전투 정책 유지, 온라인·모바일 확장 없음 |
| A9 | 통로 fixture 20회째 y=-1.5, 최종 Vulkan 시퀀스 0회. 자연 장기 발생률 미측정 |

전장 경계 밖 UI 잉크/장식의 모든 알파 외곽이 물리 경계는 아니다. 지정된 r55/r24 및 트레이 rect가 판정이다. 고급 범퍼 FX, AI 원 반사 예측, PW-3/PW-4는 후속 범위다. 일반 데스크톱 달지의 요청된 B 게이트에 미해결 기능 실패는 없다.

## B7. 접촉 파일

구현 접촉 27개 + 이 보고서 1개다. 캐시/PNG/로그는 ignored 증거이며 커밋하지 않았다.

- 공: `ball_motion_collision_detector.gd`, `ball_motion_stepper.gd`, `ball_motion_event_processor.gd`, `ball_update_context.gd`, `ball_round_cleanup.gd`.
- HUD: 새 `battle_hud_obstacle_layout.gd`, `battle_hud_obstacle_context.gd`, `hud_obstacle_hit_state.gd`, `hud_obstacle_feedback.gd`; 기존 `stage1_pillar_ui_layout.gd`, `horn_strawberry_skill_pillar_renderer.gd`, `odins_eye_skill_pillar_renderer.gd`, `baekrin_mount_skill_pillar_renderer.gd`, `stage1_pillar_hud_scene_drawer.gd`.
- 등록/프리웜: `gameplay_hud_module_catalog.gd`, `battle_boot_warmup_plan.gd`.
- 씰: 새 `battle_hud_obstacle_layout_smoke.gd`, `hud_obstacle_ball_bounce_smoke.gd`, `hud_obstacle_event_processor_smoke.gd`, `stage1_hud_obstacle_vulkan_qa.gd`, `tests/support/hud_obstacle_fixture.gd`; 기존 `tests/support/stage1_wide_boss_guard_fixture.gd`, `tools/stage1_full_bleed_vulkan_qa.ps1`.
- CI/문서: `.github/workflows/godot-ci.yml`, `godot/tools/run_pre_push_checks.ps1`, `docs/godot_port_architecture.md`, `docs/godot_module_ownership_ledger.md`, 이 보고서.

---

# 배치 A 보고서 이력 — 당시 기준/좌표/미실행 표기 보존

## 1. 판정과 착지 상태

**배치 A 구현 완료, `review_pending`. 착지는 관제탑.**

- **기능 GREEN:** PW-1 9종 + PW-2 A 4종 + 인접 HUD 18종, 합계 **31/31**, 래퍼 exit 0.
- **정적/로드 GREEN:** 접촉 GDScript **43개** warning scan, headless load, diff check exit 0. CI/pre-push 목록 **550종 락스텝**, 기존 허용 누락 5개, 새 누락 0개.
- **Vulkan GREEN:** 최종 소스의 달지 Stage 1 세 해상도와 산적 1920x1080, 합계 **4회**. 실제 framebuffer 크기, GPU 읽기, 테스트 terminal, 표준 종료 `tree_quit`, 래퍼 exit 0 확인.
- **의도된 RED:** 앵커 이동, 여백 복원, 상단 바 숨김, 테두리 복원, 슬롯 방향 회귀, 공용 초식구슬 앵커 우회 등 6가지 반증. 원상 복구 완료.
- **기준선 RED:** 추가 검사 `skill_orb_keyboard_tooltip_cycle_smoke` 1종은 T/Shift 계약 불일치로 실패. 부모 `eb384d42d`의 프로덕션 소스로 같은 11개 메시지와 exit 1 재현.
- **하네스 RED / 수정:** 이전 직접 quit 경로에서 캡처 후 GPU 리소스 누수와 signal 11이 한 번 발생. QA만 표준 `ApplicationQuitCoordinator` 경로로 수정했으며 최종 4회는 exit 0. **ObjectDB 종료 누수 경고는 남음.** 네이티브 엔진의 모든 종료 문제를 해결했다는 판정은 아님.
- **미실행:** 배치 B 물리/펄스/오디오/연속 왕복 검사, CI 550종 전체 실행, nightly 전체, 모바일 실기, 1600x1200 Vulkan, 독점 프로세스 성능 측정.

## 2. 기준선·브랜치·격리

| 항목 | 값 |
| --- | --- |
| 기준 HEAD | `26b8aea585933890be60efe8aaac722bf0040de5` — 시작 시 본 트리 최신 HEAD, 사용자 지정 하한 포함 |
| 브랜치 | `codex/stage1-playfield-full-bleed-20260915` |
| 격리 트리 | `C:/codex_gate_trees/frame_cost_p1_20260911` |
| 검증 코드 tip | `57ba069d79811127969ac9ec9d18401fd355ff6a` |
| 보고서 포함 tip | 위 코드 tip의 보고서 전용 후속 커밋. 최종 응답의 SHA 및 `git rev-parse codex/stage1-playfield-full-bleed-20260915`로 확인 |
| 본 트리 마지막 읽기 HEAD | `60bd5d8a55e7d7f93a1332bc21a23a91e997eb66` — 다른 세션의 동시 진행, 후보에 반입하지 않음 |
| 이전 PW-1 브랜치 | `codex/stage1-playfield-width-20260915` / `eb384d42d8a3378b1de6f4ccbdc3443c3bd4d14e` 유지 |

지시문에 따라 깨끗한 기존 PW-1 트리를 확인한 뒤 재사용했다. 새 전체 시딩 트리나 캐시를 만들지 않았으며 기존 격리 캐시만 사용했다. 본 트리 소스·인덱스 편집, 통합, 푸시, 미추적 아라울 PNG/배선 WIP 반입을 하지 않았다. 실행 중인 본 트리 에디터는 유지했다. 작업 트리와 ignored 검증 산출물은 관제탑 검토를 위해 보존한다.

### 구현 커밋

| 분리 | SHA |
| --- | --- |
| A 폭·여백·테두리 | `ed5ebc84c00dc409ed83116bc7d697e158f94a3e` |
| A 장식 오버레이 | `3df389c7b0c9689a9c4bf51c0467767b3e90dd00` |
| A HUD·슬롯·카드·공용 앵커 소비자 | `391a2e1dc288df1095c49c661d402cd65f1d30f7` |
| A 씰·Vulkan 래퍼 | `27ae593522742b53faf671323f3c2ec50fa61173` |
| CI 등록·소유권 문서 | `57ba069d79811127969ac9ec9d18401fd355ff6a` |

## 3. 구현과 소유자

### 폭·여백·테두리

`BattlePlayfieldWidthPolicy.STAGE1_PLAYFIELD_WIDTH = 1334.0`. 데스크톱 `width > 760`에서 여백 훅이 `Vector2.ZERO`를 반환한다. 760의 기존 뷰별 여백 계산을 정확히 유지하기 위해 `get_layout_margins_y(width, legacy_margin = 30.0)`에 기존 계산값을 넘긴다. 760의 전장 크기·원점은 네 해상도에서 `var_to_bytes` 동일성으로 잠갔다.

와이드에서 단청 비트맵/절차식 테두리, 후처리 그림자, 비네트 프레임 밴드, 바닥 경계 비네트, 한지 경계, 두 shine 호출, 산적 테두리를 끈다. 마지막 1px mood 외곽 사각형과 2개의 전고 cyber 선도 끈다. 중앙 조명·전체 색조·경기장 중앙선은 유지한다. 커밋된 python_v1 바닥을 중앙 760 + 좌우 미러 287씩으로 확장한다.

### 장식 오버레이

`stage1_pillar_background.draw_edge_decor_overlay`를 `battle_scene_drawer`의 전장 뒤, HUD 앞 스크린 패스에 연결했다. 이전 후면 패스는 와이드에서 구름·나무/꽃잎·나비를 건너뛰고 오버레이가 한 번만 그린다. 같은 director/quality/ambient 상태와 기존 텍스처를 사용한다. `WIDE_EDGE_INSET_BASE = 90.0`을 공유하며, 새 비트맵·draw 중 로딩·캐시 생성은 추가하지 않았다.

### HUD 공용 좌표

`stage1_pillar_ui_layout.get_field_anchors(width, height, character_type)`가 앵커를 반환하며, 실제 소켓 수·아이템 용량·동적 카드 상단 경계를 선택 인자로 받을 수 있다. 결과는 읽기 전용 캐시다. 760은 빈 Dictionary.

초식구슬 궤도는 이 함수에서 기존 `smasher_skill_orb_layout`을 **전장 단위**로 호출한다. 프로덕션 렌더러·호버·툴팁·튜토리얼·카드 회피 영역이 공용 결과를 전달받고, 화면 또는 retained 로컬 캔버스에서는 게이지 기준 변환만 한다. 화면에서 각도를 다시 계산하지 않는다. Smasher 165/33, Serin 155/32 및 여섯 번째 소켓을 씰로 확인했다. 변신 전용 대체 클러스터의 기존 표시 경로는 유지되며, 배치 B는 실제 활성 폼의 장애물 구성을 별도로 연결해야 한다.

세로 아이템 트레이는 `orientation = vertical`, 기존 42 단위 슬롯·2 간격·4 padding, overflow는 아래로 잇는다. 미리 만든 둥근 어두운 StyleBox와 기존 슬롯 프레임을 쓴다. 클릭·툴팁·튜토리얼은 모두 `slot_rects`를 읽으며, 실제 interaction controller의 슬롯 중심 hit 및 틈 miss를 확인했다.

보스 카드의 실제 필러 폭은 0이므로 기존 250 단위 UI 기준 열을 가상 metric 폭 `250 * s`로 사용했다. 카드 38:12 비율, 최소 크기·fit·cap 규칙을 유지하고 트레이 왼쪽을 전장 24, 위를 동적 top_limit + 8로 고정했다. 물리적 필러 폭에 따라 달라지던 이전 화면별 카드 크기 대신 기존 UI 기준 열을 채택한 선택이다. 달지/각시탈/포도대장 빌더, 산적 경로, 망펫 카드 레일이 공유한다.

### A4 앵커 이동 표

`offset`은 전장 화면 원점, `s = game_size.y / 750`, `W = 1334`. 별도 표시가 없으면 와이드는 전장 좌표다.

| 요소 | 기존 760/PW-1 경로 | 와이드 |
| --- | --- | --- |
| 기력구슬 | 화면 x = offset.x - 95s, PW-1 클램프 max 149s; y = offset.y + size.y - 65s | 중심 **(127,650)**, r55 |
| 초식구슬 | 게이지 주변 기존 궤도 | 같은 궤도를 공용 전장 좌표로 계산, r24, 실제 max_slots |
| 플레이어 신주구슬 | 오른쪽 외부 열, y = offset.y + size.y - 80s | 중심 **(W-91,653)**, r55 |
| 보스 신주구슬 | 오른쪽 외부 열, y = offset.y + 70s | 중심 **(W-91,112)**, r55 |
| 액티브 트레이 | 전장 아래 가로 슬롯 | 오른쪽 끝 **W-34**, 세로 중심 **390**; 3칸 Rect2(1250,321,50,138) |
| 보스 카드 | 왼쪽 필러 여유 구간 가운데 | 트레이 왼쪽 **24**, 위 **top_limit + 8**, 상단 정렬·전장 교집합 |
| 망펫 레일 | 보스 카드의 왼쪽 열 | 같은 와이드 보스 카드 레일 |
| 퍽 스트립 | 화면 x6 및 왼쪽 필러 내부 | x = offset.x + 6s, 기존 y52s 유지, 폭52s |
| 상태 오브 | 기존 게이지·신주 중심 추종 | 재앵커된 공용 중심 추종 |
| 통화 | 바깥 plaque 또는 fallback | 전장 안 왼쪽 plaque; 실제 chrome currency_rect 사용 |
| M/TAB | 왼쪽 외부 | 왼쪽 plaque 뒤에 M, 그 뒤 TAB; 동일 hit rect 게시 |
| 점수·불씨 상단 바 | 여백 안 배치, offset.y < 20이면 숨김 | field top에 overlay; 와이드에서만 숨김 가드 해제 |

상단 바는 기존 코드가 자동으로 겹쳐지는 상태가 아니었다. chrome·scoreboard 준비/그리기·불씨 row·통화 준비의 저여백 숨김 가드를 와이드에서 해제하고, 통화 자신이 자신의 plaque를 회피 대상으로 막는 경로를 제외했다. 최종 Vulkan에서 불씨 row draw 13회를 확인했다. 오른쪽 plaque는 기존 HUD 충돌 회피 규칙에 따라 end cap으로 대체된다.

## 4. 실제 Vulkan 캡처 및 화면 좌표

Godot 4.6.2, Forward Mobile / Vulkan, NVIDIA GeForce RTX 5070. 네이티브 window와 framebuffer가 요청 해상도인지 검사했다. Stage 1 GPU 캡처는 **1334x750, 4,002,000 bytes**로 실제 materialized 읽기를 확인했다.

Rect 표기는 **(x, y, width, height), framebuffer px**. 오브는 r55/r24 기하 rect이며 장식 프레임의 알파 외곽까지 포함하는 박스가 아니다.

| 뷰 | 실제 전장 rect | s | 위/아래 letterbox | 상단 board와 보스 hitbox 교차 높이 px |
| --- | --- | --- | --- | --- |
| 1920x1080 | (0.00, 0.27, 1920.00, 1079.46) | 1.439280 | 0.27 | 23.02 |
| 2560x1600 | (0.00, 80.36, 2560.00, 1439.28) | 1.919040 | 80.36 | 30.02 |
| 2020x1246 | (0.00, 55.16, 2020.00, 1135.68) | 1.514243 | 55.16 | 24.14 |
| 1600x1200 | (0.00,150.22,1600.00,899.55) — 레이아웃 씰 | 1.199400 | 150.22 | Vulkan 미실행 |

정책 여백 0이어도 종횡비 보존으로 16:10과 2020x1246의 letterbox는 남는다.

### 6종 HUD screen rect

초식구슬은 배열 전체를 기재했다. 아래 표의 0부터 시작하는 번호는 실제 소켓 순서다.

| 해상도 | 요소 | rect |
| --- | --- | --- |
| 1920x1080 | 기력구슬 | (103.63, 856.64, 158.32, 158.32) |
| 1920x1080 | 플레이어 신주구슬 | (1709.86, 860.96, 158.32, 158.32) |
| 1920x1080 | 보스 신주구슬 | (1709.86, 82.31, 158.32, 158.32) |
| 1920x1080 | 액티브 트레이 | (1799.10, 462.28, 71.96, 198.62) |
| 1920x1080 | 보스 카드 트레이 | (34.54, 80.87, 198.36, 171.72) |
| 1920x1080 | 초식구슬 0 | (-14.41, 944.84, 69.09, 69.09) |
| 1920x1080 | 초식구슬 1 | (-11.91, 849.22, 69.09, 69.09) |
| 1920x1080 | 초식구슬 2 | (42.27, 770.39, 69.09, 69.09) |
| 1920x1080 | 초식구슬 3 | (130.64, 733.79, 69.09, 69.09) |
| 1920x1080 | 초식구슬 4 | (237.48, 758.45, 69.09, 69.09) |
| 2560x1600 | 기력구슬 | (138.17, 1222.19, 211.09, 211.09) |
| 2560x1600 | 플레이어 신주구슬 | (2279.82, 1227.95, 211.09, 211.09) |
| 2560x1600 | 보스 신주구슬 | (2279.82, 189.75, 211.09, 211.09) |
| 2560x1600 | 액티브 트레이 | (2398.80, 696.37, 95.95, 264.83) |
| 2560x1600 | 보스 카드 트레이 | (46.06, 187.83, 264.48, 228.96) |
| 2560x1600 | 초식구슬 0 | (-19.22, 1339.79, 92.11, 92.11) |
| 2560x1600 | 초식구슬 1 | (-15.88, 1212.30, 92.11, 92.11) |
| 2560x1600 | 초식구슬 2 | (56.36, 1107.19, 92.11, 92.11) |
| 2560x1600 | 초식구슬 3 | (174.19, 1058.38, 92.11, 92.11) |
| 2560x1600 | 초식구슬 4 | (316.64, 1091.27, 92.11, 92.11) |
| 2020x1246 | 기력구슬 | (109.03, 956.13, 166.57, 166.57) |
| 2020x1246 | 플레이어 신주구슬 | (1798.92, 960.68, 166.57, 166.57) |
| 2020x1246 | 보스 신주구슬 | (1798.92, 141.47, 166.57, 166.57) |
| 2020x1246 | 액티브 트레이 | (1892.80, 541.23, 75.71, 208.97) |
| 2020x1246 | 보스 카드 트레이 | (36.34, 139.96, 208.80, 180.60) |
| 2020x1246 | 초식구슬 0 | (-15.16, 1048.93, 72.68, 72.68) |
| 2020x1246 | 초식구슬 1 | (-12.53, 948.33, 72.68, 72.68) |
| 2020x1246 | 초식구슬 2 | (44.47, 865.39, 72.68, 72.68) |
| 2020x1246 | 초식구슬 3 | (137.45, 826.88, 72.68, 72.68) |
| 2020x1246 | 초식구슬 4 | (249.85, 852.83, 72.68, 72.68) |

기계 판독 원본:

- [1920 geometry](../godot/.godot/pw2/captures/pw2_final_dalji_1920x1080_geometry.json)
- [2560 geometry](../godot/.godot/pw2/captures/pw2_final_dalji_2560x1600_geometry.json)
- [2020 geometry](../godot/.godot/pw2/captures/pw2_final_dalji_2020x1246_geometry.json)

### 장면과 판독

- 달지 세 해상도: 서브, 랠리, 확장된 오른쪽 벽 flash, 실제 승리 전리품 시작, ROUTE_AIM 진입 전/후.
- 벽 flash 영역의 밝은 픽셀은 1920 **1110**, 2560 **2142**, 2020 **1194**. 이는 PW-1 확장 FX 경계 증거이며 **HUD 범퍼 히트 증거가 아니다**.
- ROUTE_AIM 진입 후 프로덕션 width 정책이 **760**으로 돌아오는 것을 캡처와 단언으로 확인했다.
- 산적 1920 서브: 별도 바닥의 내부 테두리 제거와 동일 HUD 배치를 확인했다.
- Stage 2 760은 이전 `pw2_ember` Vulkan 실행에서 세 해상도 서브를 검사했다. 이후 와이드 앵커 소비 보완 뒤에는 760 씰/retained/tooltip 검사로 회귀 확인했다. 부모 대비 픽셀 0-diff를 주장하지 않는다.
- 서브/전리품/ROUTE_AIM/산적 최종 이미지를 실제로 열어 확인했다. 2560 이미지의 도구 미리보기 축소와 별개로 원본 framebuffer 크기는 검사했다.

### 관제탑 검토 사항

1. **정확한 지정 앵커와 기존 궤도가 왼쪽 초식구슬 2개를 일부 자른다.** 1920에서 원 rect의 x는 -14.41/-11.91px, 실제 프레임 클러스터는 약 -20.15px까지 나온다. 2560은 -19.22/-15.88px, 2020은 -15.16/-12.53px. 지시문 (127,650) 및 궤도를 우선했고 별도 보정 이동을 하지 않았다.
2. **상단 띠 겹침:** 1920에서 board y=0.27..59.27, 지시문 보스 hitbox y25..65의 화면 변환과 교차 높이는 **23.02px, 약 15.99 전장 단위**다. 가정 A2의 약 11단위와 다르다. 캡처에서도 보스 상단 겹침을 확인했다. 이 수치는 **레이아웃 사각형 교집합**이며 보스 스프라이트의 불투명 알파 픽셀을 따로 분리한 가림 높이 측정은 아니다.
3. 1920에서는 상단 chrome 원본의 돌출 장식 일부가 y=-6.38px까지 올라가 화면 끝에서 잘린다. board 자체는 field top에 있다.
4. 원본 아트와 코너 장식은 재사용했다. 아라울 새 바닥·나무 틀은 이 브랜치에 없다.
5. 760 수치 및 관련 기능 경로는 검증했지만 모든 장면의 픽셀 동일성·모바일·전체 nightly 통과 판정은 하지 않는다.

## 5. A1~A9 및 배치 경계

| 가정 | 배치 A 결과 |
| --- | --- |
| A1 | 폭1334 적용. 속도·패들 크기 등 밸런스 상수 변경 없음 |
| A2 | 정책 여백0 적용. 실제 상단 겹침은 위의 23.02px 교집합으로 보고; 11단위 가정과 차이 |
| A3 | 장식은 전장 뒤의 overlay에서 한 번. 90단위 inset |
| A4 | 지정 앵커 우선, 나머지 미러 표 적용. 왼쪽 소켓 잘림 검토 필요 |
| A5 | 범퍼 반사·wall sound·0.25초 펄스는 B, 미구현/미실행 |
| A6 | 보스 예측 모델 변경 없음. 범퍼 미도입 상태 |
| A7 | 우상 보라색 보스 신주구슬 배치 완료. 장애물 등록은 B |
| A8 | ROUTE_AIM 760·탑 비전투·다른 스테이지 정책 유지. 모바일 별도 경로 유지 |
| A9 | 연속 범퍼 20회 왕복/속도 보정은 B, 발생 여부 미측정 |

배치 B의 장애물 owner, ball context 주입, 충돌 detector/stepper/event processor, hit state 및 펄스는 추가하지 않았다. 따라서 범퍼 히트 캡처와 연속 왕복 결과는 **해당 배치 미실행**이다. `scenes/main.gd`, ball/AI 구현, 온라인·밸런스·보스 y 및 에셋 파일을 편집하지 않았다.

## 6. 검증 명령·종료·반증

작업 디렉터리는 이 격리 트리의 `godot/`. 저장 로그 루트는 `res://.godot/pw2/`. 모든 Godot 래퍼는 `-AllowDuringPlay`를 선언하고 BelowNormal 우선순위를 확인/복원하며 PID/시각별 child log를 쓴다. headless import는 실행하지 않았다.

| 검사 | 로그 | 실제 결과 |
| --- | --- | --- |
| 31종 focused smoke | [smoke_final.log](../godot/.godot/pw2/smoke_final.log) | `Smoke summary: PASS=31 FAIL=0 TOTAL=31`, `All Godot smoke tests passed.`, exit0 |
| 접촉 GD 43개 | [warning_final.log](../godot/.godot/pw2/warning_final.log) | `gd_warning_scan: checked 43/43`, `Godot warning scan passed with no GDScript warnings.`, exit0 |
| headless load | [load_anchor_final.log](../godot/.godot/pw2/load_anchor_final.log) | graceful shutdown / `Godot headless load check passed.`, exit0 |
| CI 목록 immutable tree | [inventory_staged.log](../godot/.godot/pw2/inventory_staged.log) | tree `41789377ec5ddd0ccc8489a3a492a7973783f393`, tests550 missing5 allowed5 new0 stale0 errors0, exit0 |
| 달지 Vulkan 3회 | [vulkan_final.log](../godot/.godot/pw2/vulkan_final.log) | 각 `PW-2 Batch A Vulkan PASS ... exit=0`, terminal + `tree_quit` |
| 산적 Vulkan 1회 | [vulkan_sanjeok_final.log](../godot/.godot/pw2/vulkan_sanjeok_final.log) | 같은 최종 exit0 및 종료 검증 |
| Stage 2 기존 경로 | [vulkan_ember.log](../godot/.godot/pw2/vulkan_ember.log) | 세 해상도 Stage2 PASS; 해당 로그는 Stage1의 이전 반복 검사도 포함 |
| diff | `git diff --check 26b8aea58..HEAD` | exit0 |

재실행 명령(격리 트리의 `godot/`에서):

~~~powershell
$pw2Tests = @(
    'res://tests/battle_playfield_width_policy_smoke.gd',
    'res://tests/stage1_playfield_width_context_parity_smoke.gd',
    'res://tests/stage1_playfield_width_ball_wall_smoke.gd',
    'res://tests/stage1_playfield_width_stage_entry_smoke.gd',
    'res://tests/stage1_playfield_width_layout_smoke.gd',
    'res://tests/stage1_floor_art_extension_smoke.gd',
    'res://tests/stage1_playfield_width_fx_clip_smoke.gd',
    'res://tests/stage1_playfield_width_highlight_smoke.gd',
    'res://tests/stage1_playfield_width_shared_bounds_smoke.gd',
    'res://tests/stage1_playfield_full_bleed_layout_smoke.gd',
    'res://tests/stage1_playfield_full_bleed_border_smoke.gd',
    'res://tests/active_item_hud_vertical_layout_smoke.gd',
    'res://tests/boss_skill_card_wide_anchor_smoke.gd',
    'res://tests/active_item_hud_mouse_interaction_smoke.gd',
    'res://tests/active_item_use_tutorial_hint_smoke.gd',
    'res://tests/active_item_pickup_use_hint_smoke.gd',
    'res://tests/ember_top_bar_chrome_smoke.gd',
    'res://tests/ember_top_bar_map_hint_smoke.gd',
    'res://tests/ember_top_bar_info_hint_smoke.gd',
    'res://tests/ember_top_bar_currency_tooltip_smoke.gd',
    'res://tests/ember_top_mini_row_smoke.gd',
    'res://tests/ember_top_bar_noncombat_surfaces_smoke.gd',
    'res://tests/ember_top_bar_node_modal_smoke.gd',
    'res://tests/ember_top_bar_node_modal_over_surface_smoke.gd',
    'res://tests/top_bar_frame_cost_smoke.gd',
    'res://tests/skill_orb_tooltip_tutorial_hint_smoke.gd',
    'res://tests/skill_orb_tooltip_hover_state_perf_smoke.gd',
    'res://tests/skill_orb_gamepad_tooltip_cycle_smoke.gd',
    'res://tests/pillar_hud_retained_smoke.gd',
    'res://tests/skill_orb_chosik_hud_reskin_smoke.gd',
    'res://tests/feedback15_n1_heavenly_cape_slot_clearance_smoke.gd'
)
./tools/run_smoke_tests.ps1 -Tests $pw2Tests
$pw2GdPaths = @(git diff --name-only 26b8aea58..HEAD -- '*.gd' | ForEach-Object { 'res://' + ($_ -replace '^godot/', '') })
./tools/run_warning_scan.ps1 -Paths $pw2GdPaths
./tools/run_headless_load_check.ps1
./tools/stage1_full_bleed_vulkan_qa.ps1 -Resolutions @('1920x1080','2560x1600','2020x1246') -Stages @(1) -Tag pw2_final
./tools/stage1_full_bleed_vulkan_qa.ps1 -Resolutions @('1920x1080') -Stages @(1) -Tag pw2_final -Variant sanjeok
~~~

인접 검사 18종(모두 `res://tests/<이름>_smoke.gd`):

`active_item_hud_mouse_interaction`, `active_item_use_tutorial_hint`, `active_item_pickup_use_hint`,
`ember_top_bar_chrome`, `ember_top_bar_map_hint`, `ember_top_bar_info_hint`,
`ember_top_bar_currency_tooltip`, `ember_top_mini_row`, `ember_top_bar_noncombat_surfaces`,
`ember_top_bar_node_modal`, `ember_top_bar_node_modal_over_surface`, `top_bar_frame_cost`,
`skill_orb_tooltip_tutorial_hint`, `skill_orb_tooltip_hover_state_perf`,
`skill_orb_gamepad_tooltip_cycle`, `pillar_hud_retained`, `skill_orb_chosik_hud_reskin`,
`feedback15_n1_heavenly_cape_slot_clearance`.

### 반증

| 일시적 회귀 | 로그 | 예상 실패 / exit |
| --- | --- | --- |
| 게이지 x +10 | [reverse_gauge_final.log](../godot/.godot/pw2/reverse_gauge_final.log) | gauge shared field anchor / 1 |
| 와이드 여백에 기존 여백 반환 | [reverse_margins_final.log](../godot/.godot/pw2/reverse_margins_final.log) | full bleed size/origin/screen anchors / 1 |
| offset.y <20 상단 바 hide 복원 | [reverse_topbar_final.log](../godot/.godot/pw2/reverse_topbar_final.log) | full bleed top bar remains visible / 1 |
| bitmap border + post shadow 복원 | [reverse_border.log](../godot/.godot/pw2/reverse_border.log) | bitmap border / post border shadow / 1 |
| 와이드 orientation horizontal | [reverse_slots.log](../godot/.godot/pw2/reverse_slots.log) | wide vertical / 1 |
| 초식구슬 공용 앵커 소비 우회 | [reverse_orbit_final.log](../godot/.godot/pw2/reverse_orbit_final.log) | smasher/viper production orbit from field / 1 |

모두 본 트리와 무관한 후보의 소유 hunk를 잠시 바꾸고 복구했다. 마지막 궤도 우회 복구 후 [restore_orbit_final.log](../godot/.godot/pw2/restore_orbit_final.log)에서 PASS1/FAIL0, exit0. 배치 B의 공용 앵커 장애물 씰과 동반 RED는 아직 B 범위다.

테두리 스모크는 실제 함수 본문을 읽어 CanvasItem 타입 주석만 제거한 fake canvas로 호출 수를 확인한다. 분기 본문은 바꾸지 않으며 실제 타입/렌더 경로는 Vulkan으로 별도 검사했다. helper의 ok만으로 렌더 통과를 판정하지 않는다.

### 기준선·하네스 실패 분리

- [smoke_anchor_accept.log](../godot/.godot/pw2/smoke_anchor_accept.log)의 확장 검사에서 키보드 1종 실패(PASS7/FAIL1). T를 기대하는 검사와 Shift(space_arrows)를 처리하는 기존 router가 맞지 않는다.
- `eb384d42d..26b8aea58 -- godot` 변경은 0개다. 후보에서 접촉한 **프로덕션 GD 30개만 부모 내용으로 임시 투영**해 같은 테스트를 실행한 [keyboard_baseline_eb384d42d.log](../godot/.godot/pw2/keyboard_baseline_eb384d42d.log)는 동일 11개 오류 / PASS0 FAIL1 / exit1. 다른 소스와 테스트는 이미 부모와 같았다. 30개를 복구한 뒤 SHA-256 전부 원상 일치와 최종 31종 GREEN을 확인했다. 본 트리 WIP나 별도 전체 시딩을 이용하지 않았다.
- [vulkan_sealed.log](../godot/.godot/pw2/vulkan_sealed.log)는 이전 QA 종료 실패 증거다. 이를 기준선 실패로 이름 바꾸지 않았다. 표준 종료 경로로 바꾼 최종 네 번만 승인 증거로 사용한다.
- 남은 ObjectDB 종료 경고 및 기존 Writhe 프리셋 경고는 로그에 보존했다. 전체 프로젝트 무경고 판정은 하지 않는다.

## 7. 캡처 SHA-256

PNG와 로그는 커밋하지 않은 ignored 산출물이다. 아래 링크는 보존된 격리 트리에서 열 수 있다. `pw2_final` 19개 PNG와 Stage2 회귀 3개, 총22개.

| 캡처 | SHA-256 |
| --- | --- |
| [pw2_final_dalji_stage1_1920x1080_rally.png](../godot/.godot/pw2/captures/pw2_final_dalji_stage1_1920x1080_rally.png) | `ce20c8a33378d25a331277d82e968689098b7a7ba47ba63dd2b47fc8680a988c` |
| [pw2_final_dalji_stage1_1920x1080_route_after.png](../godot/.godot/pw2/captures/pw2_final_dalji_stage1_1920x1080_route_after.png) | `188d1575c42476ce2954757b2f76ca7fc79d6866b11f0544556f961188c959f5` |
| [pw2_final_dalji_stage1_1920x1080_route_before.png](../godot/.godot/pw2/captures/pw2_final_dalji_stage1_1920x1080_route_before.png) | `5b7a4d4f98cc62b3dc61024a5a225f8cc5f218523fed77104e915470d1730658` |
| [pw2_final_dalji_stage1_1920x1080_serve.png](../godot/.godot/pw2/captures/pw2_final_dalji_stage1_1920x1080_serve.png) | `91f041aa7f86c4f64caddf6e7236b500749b920c14ebfd65d39e08772890c291` |
| [pw2_final_dalji_stage1_1920x1080_victory_loot.png](../godot/.godot/pw2/captures/pw2_final_dalji_stage1_1920x1080_victory_loot.png) | `8062b9e8b35163ae1512e0a89e294bde0dcaaa843aa7ff7af6f6da510d52ca40` |
| [pw2_final_dalji_stage1_1920x1080_wall_flash.png](../godot/.godot/pw2/captures/pw2_final_dalji_stage1_1920x1080_wall_flash.png) | `07f513eb0e59a7d309b8a65ba5ae2da6fb4da579e2323ae3b8a3ef7f36ffda2e` |
| [pw2_final_dalji_stage1_2020x1246_rally.png](../godot/.godot/pw2/captures/pw2_final_dalji_stage1_2020x1246_rally.png) | `76e1373aea2be4c2ad4fcc80086a82099a8732327ec1554ed563cea792c8c21d` |
| [pw2_final_dalji_stage1_2020x1246_route_after.png](../godot/.godot/pw2/captures/pw2_final_dalji_stage1_2020x1246_route_after.png) | `d55ae04a360d90c020c75f9005539f1e14afbf81b373e11f484956cbc075cae0` |
| [pw2_final_dalji_stage1_2020x1246_route_before.png](../godot/.godot/pw2/captures/pw2_final_dalji_stage1_2020x1246_route_before.png) | `0c22d991ae42bb59288cac200590a7ff24a911a9b854ff87ddadd6418aaa8f30` |
| [pw2_final_dalji_stage1_2020x1246_serve.png](../godot/.godot/pw2/captures/pw2_final_dalji_stage1_2020x1246_serve.png) | `4eed3f714fe7abc0551b085d9a3b005f9cbc326b00672a37a3627e4bcad47be4` |
| [pw2_final_dalji_stage1_2020x1246_victory_loot.png](../godot/.godot/pw2/captures/pw2_final_dalji_stage1_2020x1246_victory_loot.png) | `e8710cba5f99b88d7967c73bde8914f8d84f7a88a8fab19e1d8d17a5355c8cd4` |
| [pw2_final_dalji_stage1_2020x1246_wall_flash.png](../godot/.godot/pw2/captures/pw2_final_dalji_stage1_2020x1246_wall_flash.png) | `a568f89b777b4d2a13bad0e7c2200f931bfcd620efa3a512f5b9d4e33c186d13` |
| [pw2_final_dalji_stage1_2560x1600_rally.png](../godot/.godot/pw2/captures/pw2_final_dalji_stage1_2560x1600_rally.png) | `826b93160d286202698dd158b168f3d924029f8c979f7189702369be9ca183f4` |
| [pw2_final_dalji_stage1_2560x1600_route_after.png](../godot/.godot/pw2/captures/pw2_final_dalji_stage1_2560x1600_route_after.png) | `d52f5cf2f4708aa8ade9e7e99911c182390916705d307f4226eb947532439a49` |
| [pw2_final_dalji_stage1_2560x1600_route_before.png](../godot/.godot/pw2/captures/pw2_final_dalji_stage1_2560x1600_route_before.png) | `a7e84a8ea9382621c9fd66ce8f2d210bd5f1044abf4fd772c460f6aafee975c6` |
| [pw2_final_dalji_stage1_2560x1600_serve.png](../godot/.godot/pw2/captures/pw2_final_dalji_stage1_2560x1600_serve.png) | `98d80b44774500c4b5b94ae17d65ba4f2df441c22dc0740d9439836f102cd046` |
| [pw2_final_dalji_stage1_2560x1600_victory_loot.png](../godot/.godot/pw2/captures/pw2_final_dalji_stage1_2560x1600_victory_loot.png) | `2d106312988d9a6bc3bf963e420b97c3edcb216ee84ccbc8b736a90e0202129d` |
| [pw2_final_dalji_stage1_2560x1600_wall_flash.png](../godot/.godot/pw2/captures/pw2_final_dalji_stage1_2560x1600_wall_flash.png) | `7ff4a77422471c9af4cc5981b204faab4e4e2093ec3c3edeb368950b14e0ed9b` |
| [pw2_final_sanjeok_stage1_1920x1080_serve.png](../godot/.godot/pw2/captures/pw2_final_sanjeok_stage1_1920x1080_serve.png) | `beb464b8680b331a2bd3680d120c3ab344599d36b3b15609e6c1033b062723c6` |
| [pw2_ember_dalji_stage2_1920x1080_serve.png](../godot/.godot/pw2/captures/pw2_ember_dalji_stage2_1920x1080_serve.png) | `4e28442f007f293fdf6102cafeead0b57f5f3341bc42ed23adb188c073e22ae5` |
| [pw2_ember_dalji_stage2_2020x1246_serve.png](../godot/.godot/pw2/captures/pw2_ember_dalji_stage2_2020x1246_serve.png) | `3c434d3d0fec1ec3584d878e61dceeaafe5618e1c100cb96ef94a52e174d6b29` |
| [pw2_ember_dalji_stage2_2560x1600_serve.png](../godot/.godot/pw2/captures/pw2_ember_dalji_stage2_2560x1600_serve.png) | `9c503549dff0860ca277e1db6db464170ca7be94e1c77be7a392869b0bd2209e` |

## 8. 접촉 파일

코드 tip 기준 48개. 이 보고서 1개를 더한 최종 후보는49개다.

- `.github/workflows/godot-ci.yml`
- `docs/godot_module_ownership_ledger.md`
- `docs/godot_port_architecture.md`
- `godot/scripts/core/battle_playfield_width_policy.gd`
- `godot/scripts/core/battle_scene_drawer.gd`
- `godot/scripts/core/battle_view_layout.gd`
- `godot/scripts/hud/active_item_hud_layout.gd`
- `godot/scripts/hud/active_item_hud_panel_renderer.gd`
- `godot/scripts/hud/active_item_hud_renderer.gd`
- `godot/scripts/hud/ember_top_bar_chrome.gd`
- `godot/scripts/hud/ember_top_bar_info_hint.gd`
- `godot/scripts/hud/ember_top_bar_map_hint.gd`
- `godot/scripts/hud/ember_top_mini_row_renderer.gd`
- `godot/scripts/hud/runtime_perk_hud_strip_renderer.gd`
- `godot/scripts/hud/scoreboard_renderer.gd`
- `godot/scripts/hud/scoreboard_top_mini_renderer.gd`
- `godot/scripts/hud/skill_orb_tooltip_hover_state.gd`
- `godot/scripts/hud/skill_orb_tooltip_tutorial_hint_geometry.gd`
- `godot/scripts/hud/smasher_skill_orb_layout.gd`
- `godot/scripts/hud/smasher_skill_orb_renderer.gd`
- `godot/scripts/hud/smasher_skill_orb_tooltip_renderer.gd`
- `godot/scripts/hud/stage1_pillar_ui_layout.gd`
- `godot/scripts/hud/stage1_pillar_ui_renderer.gd`
- `godot/scripts/stages/common/boss_skill_card_hud_spec.gd`
- `godot/scripts/stages/stage1/stage1_dalji_boss_skill_hud_renderer.gd`
- `godot/scripts/stages/stage1/stage1_gaksital_boss_skill_hud_renderer.gd`
- `godot/scripts/stages/stage1/stage1_pillar_background.gd`
- `godot/scripts/stages/stage1/stage1_pillar_cloud_renderer.gd`
- `godot/scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd`
- `godot/scripts/stages/stage1/stage1_pillar_layer_geometry.gd`
- `godot/scripts/stages/stage1/stage1_pillar_scene_drawer.gd`
- `godot/scripts/stages/stage1/stage1_playfield_renderer.gd`
- `godot/scripts/stages/stage1/stage1_pododaejang_boss_skill_hud_renderer.gd`
- `godot/tests/active_item_hud_vertical_layout_smoke.gd`
- `godot/tests/battle_playfield_width_policy_smoke.gd`
- `godot/tests/boss_skill_card_wide_anchor_smoke.gd`
- `godot/tests/stage1_floor_art_extension_smoke.gd`
- `godot/tests/stage1_playfield_full_bleed_border_smoke.gd`
- `godot/tests/stage1_playfield_full_bleed_layout_smoke.gd`
- `godot/tests/stage1_playfield_width_ball_wall_smoke.gd`
- `godot/tests/stage1_playfield_width_context_parity_smoke.gd`
- `godot/tests/stage1_playfield_width_fx_clip_smoke.gd`
- `godot/tests/stage1_playfield_width_highlight_smoke.gd`
- `godot/tests/stage1_playfield_width_layout_smoke.gd`
- `godot/tests/stage1_playfield_width_shared_bounds_smoke.gd`
- `godot/tests/stage1_playfield_width_stage_entry_smoke.gd`
- `godot/tools/run_pre_push_checks.ps1`
- `godot/tools/stage1_full_bleed_vulkan_qa.ps1`
- `docs/stage1_playfield_full_bleed_pw2_report_2026_09_15.md`

관제탑은 구현/검증 코드 tip과 보고서 후속 커밋을 함께 검토해 착지할 수 있다. 본 작업은 후보 커밋과 `review_pending` 인계까지이며 통합·푸시를 실행하지 않았다.

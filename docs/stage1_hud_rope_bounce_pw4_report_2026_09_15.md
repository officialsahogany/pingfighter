# PW-4 HUD 구슬 링 로프 구현 보고서

## 인계 상태

- **review_pending** — 착지·통합·푸시는 관제탑 소유입니다.
- 기준 HEAD: `59f74585639a943c3bd98c90bdb30864d543ed78` (PW-2 배치 B).
- 구현 tip: `7e15a932afab9193a7a61a4741592532f2d8e742`.
- 브랜치: `codex/stage1-hud-rope-bounce-20260915`.
- 재사용 트리: `C:/codex_gate_trees/d0_render_timing_20260912`.
- 최종 전달 tip은 이 보고서 후속 커밋이며 최종 응답 및
  `godot/.godot/pw4/delivery_receipt.json`의 `tip`에 기록합니다.

초기 트리는 `git status --porcelain` 0건, 잠금 없음, 점유 프로세스 없음으로
확인했습니다. 이전 `e2e4fd8155715775ffbe54d46e69fa021a4ba17a`와 기존 브랜치를
보존하고 지정 브랜치로 전환했습니다. `frame_cost_p1_20260911` 및 잠긴
`mi_e_bf763d0_20260910`는 재사용하지 않았습니다. 메인 트리는 읽기 전용으로
접근했습니다. 새 완전시딩·새 Git 워크트리 생성은 하지 않았습니다.

## 게이트 판정

| 분류 | 결과와 실제 종료 증거 |
| --- | --- |
| 기능 GREEN | 최종 `run_smoke_tests.ps1`: **PASS=10 FAIL=0 TOTAL=10**, wrapper exit 0, `All Godot smoke tests passed.` |
| 의도한 RED | resolver 제거: 플레이어·보스 2/2 실패. 저항 재적용: 플레이어 거리 실패. AI clamp 제거: 가드율 실패. 접근 제한 제거: 재접촉 0회 씰 실패. 각 wrapper exit 1 확인 후 복구 |
| 경고 GREEN | `run_warning_scan.ps1 -Paths`: 변경 GDScript **19/19**, wrapper exit 0, `Godot warning scan passed with no GDScript warnings.` |
| 로드 GREEN | `run_headless_load_check.ps1`: wrapper exit 0, graceful shutdown + `Godot headless load check passed.` |
| Vulkan GREEN | 1920×1080, Forward Mobile / Vulkan / RTX 5070, engine 및 wrapper exit 0, `PW-4 Vulkan QA passed`, `tree_quit` |
| 목록 GREEN | 커밋된 CI/pre-push inventory: **559 tests, missing=5, allowed=5, new=0, stale=0, errors=0**. 기존 허용 항목 유지 |
| diff GREEN | `git diff --check`, staged diff check exit 0 |
| 기준선 RED | 기존 `player_knockback_immunity_smoke.gd`: 우박·Volty 관련 기존 assertion 실패. 엔진 exit 0이어도 오류 분류기가 wrapper를 exit 1로 판정. 테스트의 실제 literal preload/load GDScript 의존 **73개**를 기준 HEAD와 직접 대조해 동일함을 확인; 이번 변경과 교집합 **0개** |
| 미실행 | 전체 nightly 및 전 프로젝트 warning scan. 전 캐릭터의 모든 독립 스킬/변신 조합을 플레이한 결과로 확대 해석하지 않음 |

최종 10개는 신규 resolver/player/boss 씰 3개와 기존 player width, boss profile,
boss guard rate, status effect, PW-2 B layout/ball bounce/event processor 씰 7개입니다.
기존 player width 씰은 넓은 화면에 추가된 로프 의존 키만 제외하고 종전 이동
설정의 바이트 비교를 유지하며, 760에서 로프 키가 없음을 별도로 검사합니다.
기존 rev1 가드 하네스의 기본값은 계속 로프 없는 비교입니다.

## 구현과 A1~A8

| 계약 | 판정·구현 |
| --- | --- |
| A1 | PASS. PW-2 `build_obstacles`와 live HUD geometry adapter를 재사용. 패들 띠와 원의 현 또는 사각이 교차하는 후보·AI 경계를 geometry key에 함께 캐시. 초식구슬/아이템 트레이 제외 |
| A2 | PASS. 접선으로 밀어낸 후 4/0.80 소반동, 실측 **19.7694px**, 접촉 쿨 10f, 무음. 별도 `hud_rope_motion_state`로 저항·정화·적대 넉백 면역 경로와 분리 |
| A3 | PASS. 실제 dash state 취소, 후딜 0, 토큰 소모 유지, 5f 정지 후 14/0.86 반동 **99.6758px**. 반동 중 이동·새 대시 입력 잠금, 종료 다음 틱 즉시 입력 재개 |
| A4 | PASS. 플레이어·보스가 같은 resolver/motion owner 사용. 보스 소반동·좌측 카드 rect 대칭·우측 dash 대반동 검증. 폭 배율은 반동에 미적용. 예측/대시 목표/서브 페인트/혼란 목표는 `boss_rope_left/right` 소비 |
| A5 | PASS. 대반동은 5f 스태거 해제 시 기존 `play_trampoline_bounce(14.0)` 1회. 소반동 무음, 새 오디오 없음 |
| A6 | PASS. `register_paddle_hit(id, kind, from_side, now)` 추가, 기존 hit-state 메서드 수정 없음. 기존 링 패스가 walk 0.4 / dash 1.0 강도를 소비. 찌그러짐 아트는 Claude 후속 레인 |
| A7 | PASS. 스태거 중 실제 공 update/bounce owner의 반사 확인. actor driver는 weather update를 계속 호출하면서 로프 좌표·속도를 보존; weather spy 6회와 정지 위치 확인. 공/PW-3 페이로드 코드 변경 없음 |
| A8 | PASS. 실제 Nimbus `FLY` 및 Jetpack `is_airborne()` 상태로 명시 제외 검사. 지상은 정상 로프 판정 |

저항 0%, 50%, 100%에서 걷기·대시 반동 거리가 동일했습니다. 실제 부동갑주를
100% 발동 설정으로 장착하고 적대 넉백 차단을 먼저 확인한 상태에서도 같습니다.
`reset()`은 로프 속도·스태거·접촉 쿨·대기 오디오 참조를 함께 비웁니다.
기존 hit-state reset의 timestamp 삭제로 패들 펄스도 무효화됩니다.

원 경계는 패들 띠에서 가장 가까운 Y의 현을 씁니다. 예를 들어 1334 보스 우측
중심 한계는 `1243 - sqrt(55² - 47²) - 50 = 1164.4343`입니다.
일반 AI가 이 경계를 목표로 할 때 마지막 이동을 접선 **0.5px 안쪽**에서
멈추도록 제한합니다. 목표만 클램프하면 관성이 반복 충돌을 만들기 때문입니다.
다른 목표를 향한 이동, 대시, 반동 자체에는 이 접근 제한을 적용하지 않습니다.

## 캐릭터별 대시 소유 상태

| 캐릭터 | 호출 경로 | 공통 상태 |
| --- | --- | --- |
| 한미량 / smasher | `smasher_player_controller` → shared dash controller | `smasher_dash_state` |
| 세린 / viper | jetpack 이동 설정 후 `shared_controller.update` | 동일; 공중 제외 |
| 포수 / commando | 총기 이동 배율 반영 후 `shared_controller.update` | 동일 |
| 대장장이 / blacksmith | `shared_controller.update` | 동일 |
| optimus | `shared_controller.update` | 동일 |

`player_character_runtime.get_dash_state_key()`가 전 캐릭터에 같은 키를 반환합니다.
공통 실제 controller/state 및 actor driver는 테스트했고, 16:9 아트 캡처는
한미량·달지 전투로 수행했습니다.

## 가드율과 재접촉

rev1과 같은 seed `20260915`, 200회, 공 속도 18, 각도 ±60°, 정규화 시작 위치
0.1~0.9를 사용했습니다. 공의 HUD 범퍼 반사는 비교에서 제외한 종전
wall-only 조건을 유지하고, 보스 로프만 비교했습니다.

| 1334 조건 | 가드 | 가드율 | 랠리당 방향 반전 | timeout |
| --- | ---: | ---: | ---: | ---: |
| 로프 없음 | 168/200 | 84.0% | 1.655 | 0 |
| 로프 + AI clamp + 접근 제한 | 162/200 | **81.0%** | **1.515** | 0 |
| 로프만, AI clamp 없음 | 157/200 | 78.5% | 1.700 | 0 |

허용 하한 79.0%보다 2%p 높습니다. 별도 600f 고정 코너 추적은 최종 구현에서
**접촉 0 / 방향 반전 0**, clamp 제거 시 **접촉 24 / 방향 반전 47**입니다.
접근 제한만 제거하는 반증에서는 **접촉 23 / 반전 45**가 재현되어 새 씰이
실패합니다. 초기 목표 clamp만 적용한 중간 측정 79.0%는 최종 결과가 아닙니다.

## 실제 렌더 및 증거

접촉 때 기존 링의 밝아진 픽셀 **2,901개**, 반동 종료 위치 **99.6758px**를
실제 화면에서 확인했습니다. 종료 캡처는 60Hz 논리 틱을 시간 경과와 함께
전진시켜 펄스 만료와 이동 후 위치를 확인합니다.

- [접촉 화면](../godot/.godot/pw2/captures/pw4_22956_20260915102824146_dalji_stage1_1920x1080_rope_dash_contact.png)
- [반동 종료 화면](../godot/.godot/pw2/captures/pw4_22956_20260915102824146_dalji_stage1_1920x1080_rope_rebound_end.png)
- [Vulkan 엔진 로그](../godot/.godot/pw4/vulkan_22956_20260915102824146/engine.log)
- 최종 wrapper 로그: `godot/.tmp_pw4_green_acceptance.log`,
  `.tmp_pw4_warning_acceptance.log`, `.tmp_pw4_load_acceptance.log`,
  `.tmp_pw4_vulkan_acceptance.log`, `.tmp_pw4_inventory.log`.
- 반증 로그: `godot/.tmp_pw4_red_resolver.log`, `.tmp_pw4_red_resist.log`,
  `.tmp_pw4_red_clamp.log`, `.tmp_pw4_red_settle.log`.
- 기준선 오류 로그: `godot/.tmp_pw4_regression.log`.

Vulkan wrapper는 serious engine error 0 및 정상 `tree_quit`로 통과했습니다.
누락 BGM, 기존 `smasher_void_phantom_writhe` preset, 종료 ObjectDB 경고는
남아 있습니다. 무경고 전체 프로젝트나 누수 검사 통과로 보고하지 않습니다.

## 자원 준비·보존 범위

전체 시딩 대신 리터럴 preload, 실제 로그의 누락 경로, 해당 전투의 명시적
리소스 manifest에서만 준비했습니다. 복사기 receipt 합계는 **601,745,243 bytes**.
메인과 소스·sidecar가 일치할 때만 해당 임포트 캐시를 복사했습니다. 메인의
dirty 이미지와 일치하지 않는 17개는 별도 최소 프로젝트의 **창 모드 에디터**로
준비해 source/cache SHA를 검사했습니다. 메인 에디터는 종료하거나 변경하지
않았고, headless `--import`도 실행하지 않았습니다. 에디터·Vulkan 도구는
`-AllowDuringPlay`, BelowNormal 실측, 고유 로그, caller priority finally 복구를
사용합니다.

203개의 실물화 자산은 기존 raw HEAD blob과 SHA-256 동일하지만 Git LFS clean
filter 때문에 status에 M으로 보입니다. `materialized_source_audit.json`에
원본/실물 SHA를 보존했습니다. **자산·캐시를 커밋하지 않았습니다.** 작업 트리의
전체 status가 깨끗하다고 주장하지 않으며, 구현·보고서 외 dirty 자산 표시는
이 준비 과정의 HEAD 동일 실물화입니다. 캐시와 캡처는 검토를 위해 잠긴 게이트
트리에 유지합니다. 이번 변경의 착지·통합·푸시는 수행하지 않았습니다.

별도 작업의 기존 lifecycle owner 기록은 덮어쓰지 않고
`D:/codex_tmp/agent_storage_registry/pw4_handoff_20260915/` 아래 인계 기록을
추가했습니다. 인계 조회 시 메인 HEAD는 다른 세션 작업으로
`5acfc5d1eed6fd6d1421d76383d5c7b6b4fcad04`로 전진했습니다. 후보 기준선은
작업 시작 시 확인한 `59f74585639a943c3bd98c90bdb30864d543ed78`을 유지합니다.

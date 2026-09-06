# 세린 선풍각 유도 — Codex 결과 (2026-09-07)

브랜치: `codex/serin-whirlwind-homing-20260907`.
기준: 발행 커밋 `e2d695c682748448aedc332179f94adb1798ab8a`의 부모
`2d03862ea418d35f09b1c8349d4f1302b037babb`.
격리 트리: `D:/codex_tmp/bosspong_serin_whirlwind_20260907`.
본 트리 편집·통합·푸시는 하지 않았다. 브랜치 tip은 최종 답변에 기록한다.

## 구현과 좌표 결정

활주 실이동 반경/세로 도달 조건이 맞으면 공 진행 방향 뒤쪽 패들 반 칸으로
이동하며, 기존 홀로그램 hit rect와 겹친 공에 발동 프레임 타격을 1회 적용한다.
범위 밖·세로 밖·거리 0은 기존 복귀 계산을 그대로 사용한다. 연계 방향은 발동 전
플레이어에서 공 쪽이며, 기존 속도/커브/퍽/골드/쿨다운 소유자를 유지한다.

핸드오프의 중심/좌상단 혼용을 정리했다. 반경은 좌상단끼리 비교한 실이동량이다.
목적지 공식은 패들 중심 기준으로 해석하고, Godot 좌상단 좌표로 변환한다.
이 변환 없이는 왼쪽 진행 공이 즉시 타격 범위 밖에 놓인다.
`shadow_lockon_target_x`는 클램프된 **좌상단 x**이므로 Claude 실루엣 중심에는
패들 폭/2를 더해야 한다. [상세 계약](serin_whirlwind_kick_homing_contract.md).

기존 각도 함수는 전역 난수를 두 번 소비하여 최초 RNG 씰이 실패했다. 유도 타격은
같은 제한/퍽 bias 공식에 27.5도/37.5도의 결정적 구간 중간값을 공급한다.
비유도 타격의 난수 경로는 보존했다. 속도 감쇠가 빠지지 않도록 입력 단계의 실제
의존성 빌더에 `ball_physics`도 연결했다.

## 목적지 표

패들 폭 155, 레인 y=680, 플레이어 좌상단 x=350, 활주 시작 x=200인 씰 기준.

| 공 중심 | 공 vx | 목적지 중심 x | 저장되는 좌상단 x | 방향/결과 |
|---|---:|---:|---:|---|
| (500,700) | +6 | 422.5 | 345 | +1 / 즉시 1회 |
| (380,700) | -6 | 457.5 | 380 | -1 / 즉시 1회 |
| (500,700) | 0 | 500 | 422.5 | +1 / 즉시 1회 |
| (700,700) | +6 | 277.5 | 200 | 반경 밖 복귀 |
| (427.5,629) | +6 | 277.5 | 200 | 세로 밖 복귀 |
| 좌벽 공 x=20 | +6 | 77.5 | 0 | 클램프 / 즉시 1회 |
| 우벽 공 x=740 | -6 | 682.5 | 605 | 클램프 / 즉시 1회 |

벽 행은 각각 시작/현재 x=(180,30), (430,580)이다. 기본 활주 상한은 210px,
20프레임·거리배율 1.5의 실제 활주 스냅샷 상한은 570px로 검증했다.

## 씰과 게이트

| 요구 | 증거 / 결과 |
|---|---|
| a/d 좌·우·정지 공, 즉시 타격, 연계 | `[Lockon a/d/g]` 3행, 각 hits=1 |
| b/c/f 반경 밖·세로 밖·거리 0 | `[Lockon b radius/c vertical/f zero]`, 복귀 및 hit=false |
| e 벽 클램프 | `[Lockon e]` x=0 / 605 |
| g 중복 타격 방지 | 35회 후속 업데이트에도 골드 16·타격음 1·읽기 이벤트 1 |
| h 상한·보너스 | `[Lockon h/pending]`, `[Lockon h/bonus]` |
| i 초기화 | active/grace/expiry/reset_round/reset=PASS |
| j RNG | 게임 RNG 인스턴스 state와 전역 다음 값의 발동 전/후 비교 PASS; 피드백은 기존 테스트 더블 사용 |
| 실제 입력 | KEY_S → BattleSceneInputController → ViperInputReader → command tracker → hit PASS |
| 기존 입력 게이트 | 횡입력 차단, 눌린 down의 지연 발동 없음, 새 edge 발동 PASS |
| 감쇠 소유자 | 실제 deps builder → apply_dampened_multiplier 호출/결과 PASS |
| 반증 | 유도 분기만 false로 제거: a/d 목적지·즉시 타격 등 실패, 래퍼 exit=1 |
| 복구 | 복구 후 집중 회귀 4/4, 래퍼 exit=0; 입력 리더 추가 씰도 exit=0 |
| 회귀 | shadow_step_port / core_flip_port / practice_mode / lockon PASS |
| 경고 | 접촉 .gd 10개, 10/10 검사, 경고 0, exit=0 |
| 전체 로드 | graceful headless shutdown complete, load wrapper exit=0 |
| CI/pre-push | 양쪽 429개 목록 동일, 신설 씰 등재 |
| Vulkan | Mobile/Vulkan RTX 5070, 760×750 PNG 3장, SERIN_QA_OK exit=0 |
| diff | git diff --check PASS |

원문 로그: [락온 GREEN](qa/serin_whirlwind_homing_20260907/lockon_green.log),
[제거 RED](qa/serin_whirlwind_homing_20260907/lockon_removed_red.log),
[회귀 GREEN](qa/serin_whirlwind_homing_20260907/regression_green.log),
[경고](qa/serin_whirlwind_homing_20260907/warnings.log),
[로드](qa/serin_whirlwind_homing_20260907/headless_load.log),
[실창](qa/serin_whirlwind_homing_20260907/vulkan.log).

## 실제 장면 자동 재현 플레이

모든 시도는 실제 키 입력으로 활주하여 실이동 180px를 만든 뒤 재입력했다.
공 위치/속도는 결정적 QA 픽스처다. 각 시도 발동 직후 공 속도 반전과 단일 타격
이벤트를 검사했다. 사람의 전시회 플레이 성공률이나 난이도 확정 자료는 아니다.

| 시도 | 공 x | 공 vx | 목적지 좌상단 x | 즉시 성공 |
|---:|---:|---:|---:|---|
| 1 | 492.5 | +4 | 337.5 | O |
| 2 | 419.5 | -5 | 419.5 | O |
| 3 | 498.5 | +6 | 343.5 | O |
| 4 | 413.5 | -7 | 413.5 | O |
| 5 | 504.5 | +8 | 349.5 | O |
| 6 | 407.5 | -9 | 407.5 | O |
| 7 | 510.5 | +10 | 355.5 | O |
| 8 | 401.5 | -11 | 401.5 | O |
| 9 | 516.5 | +12 | 361.5 | O |
| 10 | 395.5 | -13 | 395.5 | O |

합계 **10/10**. 실제 장면의 패들 레인은 y=700, 공 중심 y=715였다.

캡처: [범위 안 발동 직후](qa/serin_whirlwind_homing_20260907/01_in_range_activation.png),
[범위 밖 복귀](qa/serin_whirlwind_homing_20260907/02_out_of_range_return.png),
[무영발 연계](qa/serin_whirlwind_homing_20260907/03_marshal_chain.png).
세 장 모두 실제 프레임버퍼를 직접 열어 플레이어/공/홀로그램/연계 위치를 확인했다.

## 환경 및 남은 한계

완전 체크아웃 후 형제/본 트리의 소스와 .import가 일치하는 캐시 2,322건을
씨딩했다. 첫 실창 실행은 아직 생성되지 않은 수호령 캐시 6건 때문에 serious
error 18개로 래퍼 RED였다. 6건의 생성 확인 후 재실행에서 serious error 0,
래퍼 exit=0을 확인했다.

전체 임포트 래퍼는 자산 생성을 마친 뒤 비접촉 테스트 2개의 파싱 오류
(serious 8개)로 exit=1이었다. `lingpet_mokrin_transform_registration_smoke`의
`is_mokrin_transform_engaged()` API 누락과 `smasher_void_phantom_smoke`의
`VOID_PHANTOM_REVEAL_DASH_MAX_DISTANCE` 상수 누락이다. 두 테스트 및 관련
`smasher_player_controller`/`boss_ai_state`는 기준 HEAD와 diff가 없다.
[임포트 baseline RED 로그](qa/serin_whirlwind_homing_20260907/import_baseline_red.log).
따라서 **세린 범위 GREEN / 전체 임포트 baseline RED**로 판정하며 전체 저장소가
무오류라고 인증하지 않는다.

실창 로그에는 기존 `WritheEmberMaterial` 프리셋, Tower seed fallback,
`active_item_hud_interaction` 모듈 키 경고 및 종료 ObjectDB leak 경고가 남는다.
이를 세린 수정 완료로 덮지 않는다. 전체 nightly·사람의 체감 플레이·Claude 표식
드로우는 이번 검증 범위 밖이다. 임포트가 생성한 비접촉 UID/sidecar 변경은
작업 커밋에 포함하지 않는다.

## 접촉 경로

- 런타임: `godot/scripts/characters/viper_skill_geometry.gd`,
  `viper_skill_shadow_step_runtime.gd`, `viper_skill_runtime.gd`,
  `viper_skill_reset_runtime.gd`, `viper_skill_snapshot_builder.gd`,
  `viper_player_controller.gd`.
- 의존성: `godot/scripts/core/battle_update_player_control_deps_builder.gd`.
- 씰: `godot/tests/viper_shadow_step_port_smoke.gd`,
  `godot/tests/viper_shadow_step_lockon_smoke.gd`와 신규 UID.
- QA: `godot/tools/serin_whirlwind_lockon_visual_qa.gd`와 신규 UID,
  `godot/tools/run_serin_whirlwind_lockon_visual_qa.ps1`.
- 등록: `.github/workflows/godot-ci.yml`, `godot/tools/run_pre_push_checks.ps1`.
- 문서: 본 보고서/상세 계약, `docs/character_skill_perk_checklist.md`,
  `docs/godot_module_ownership_ledger.md`, `docs/godot_port_architecture.md`,
  `docs/qa/serin_whirlwind_homing_20260907/` 증거 10개.

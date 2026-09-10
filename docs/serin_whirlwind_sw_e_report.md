# SW-E 세린 선풍각 세로 도달거리 및 2D 전진

## 후보와 기준

- 기준: `21cdf29d2107e4c2d1b299b92c9ad41a17efa37e` (SW-C/SW-D 착지 포함).
- 후보 브랜치: `codex/serin-vertical-reach-20260910`.
- 재사용 트리: `D:/claude_tmp/bosspong_serin_kick_20260909`.
- 시작 시 porcelain/index/diff 모두 깨끗했다. 기존 detached tip
  `bef54480f9e89be06121f37434114060422bff24`는
  `codex/serin-pre-sw-e-preserved-20260910`에 보존했다.
- 본 저장소 최초 관측 HEAD는 `0cb849ab27ef1da8a949c4aa8000b3d12ba112e7`였다.
  본 저장소의 WIP 및 HEAD는 이 작업에서 변경하지 않았다.
- 기존 임포트 캐시를 재사용했으며, 현재 `.import`가 참조하는 캐시 결손은 0건이다.
  이전 owner의 저장공간 기록을 보존하고 별도 `agent_storage_registry/sw_e_20260910`
  아래에 이번 작업 기록을 남겼다.

## 결과와 수치 정정

`SHADOW_STEP_VERTICAL_REACH_RATIO=1.8`: 기본 가로 반경 210px를 유지하고
세로 반경을 378px로 확장한다. 바닥 패들 중심 y=725에서 바로 위 y=347까지
유도할 수 있다. 기존 원은 y=515까지였으며, 바닥까지의 도달 띠는 235px에서
403px로 늘어난다. 활주 거리 배율은 두 축에 함께 적용한다.

인계서의 기본 활주 예시는 산술상 정정이 필요했다. 타원 판정값은
`(200,-150)`에서 1.064499874, `(200,-180)`에서 1.133786848로 모두 1보다 크다.
세로 약 380px 목표를 유지하고 기본 유도 사례를 `(190,-150)` / `(180,-180)`으로
검증한다. 원래 두 좌표도 기본 범위 밖과 rx=240에서 유도됨을 각각 검사한다.
이 정정은 구현 중 사용자에게 알렸으며, 기본 도달거리를 임의로 591px로 확대하지 않았다.

타원 밖에서는 현재 공 방향으로 타원 경계까지 즉시 이동한다. 목적지를 x 경계와
천장/바닥으로 제한하고 기존 제트팩 오프셋 투영으로 y를 반영한다. 별도 전개나
추진/홀드/충전/파티클 틱을 추가하지 않으며, 이후 정상 제트팩 하강으로 착지한다.
각도는 목적지에서 현재 공을 향한다. 공 비활성/활주 0은 기존 복귀를 유지한다.

## 파일별 변경

| 파일 | 변경 |
|---|---|
| `godot/scripts/characters/viper_skill_geometry.gd` | 공개 세로 비율, 타원 판정. Vector4.x는 계속 rx. |
| `godot/scripts/characters/viper_skill_shadow_step_runtime.gd` | 타원 경계까지 2D 전진, 공 방향 각도, 제트팩 위치 투영, 실제 유도 타격의 `(2rx,2ry)` 강도 인수. |
| `godot/tests/viper_shadow_step_lockon_smoke.gd` | 안팎 경계/대각선/거리 배율/목적지/제트팩 다음 틱/착지/클램프/강도 인수/전역 및 주입 RNG 차분. |
| `godot/tests/viper_shadow_step_angled_kick_smoke.gd` | 활주 0 우향 복귀 및 공 비활성 좌향 복귀의 실제 발동 각도를 렌더 씰에 전달. 기존 쿼드·잔상 픽셀 검사 유지. |
| `godot/tests/viper_shadow_step_port_smoke.gd` | 공중 연계 fixture에 실제 제트팩 소유자 사용. 기존 파동 접촉·보상·헛침 폐쇄 검사는 유지. |
| `godot/tools/serin_whirlwind_windup_visual_qa.gd` | 실제 main/입력/컨트롤러/공 경로를 이용하는 SW-E 캡처 5개 추가. 기존 SW-C 시나리오도 계속 검사. |
| `docs/serin_whirlwind_kick_homing_contract.md` | 최종 타원/전진/강도/복귀 계약과 예시 좌표 정정. |
| 이 보고서 | 기준, 반증 및 검증 증거, 후보/착지 구분. |

강도 검증에서는 `finish_homing`이 실제 `_apply_shadow_step_hit`에 넘긴 크기를
관측한다. 정상 근접 타격은 공과 y가 같으므로, 이동거리가 먼 공만 두고서는
세로 감쇠 인수를 검증할 수 없다. 관측한 크기로 dy=0/100/250/350/378/500의
프로파일을 평가하고 기대값·범위·가까울수록 강한 순서를 단언한다.

## 검증

모든 실행은 기존 래퍼를 사용하고 BelowNormal 우선순위를 확인했다.
Godot 프로세스별 PID/시각 고유 로그를 사용했다.

| 검사 | 결과/증거 |
|---|---|
| 집중 스모크 7개 | `Smoke summary: PASS=7 FAIL=0 TOTAL=7`, wrapper exit 0. [로그](../godot/.tmp/sw_e/green_axis_exact.log) |
| 5개 반증 원복 후 락온 재검사 | `PASS=1 FAIL=0 TOTAL=1`, wrapper exit 0. [로그](../godot/.tmp/sw_e/green_restored.log) |
| 접촉 GDScript 6개 경고 검사 | `checked 6/6`, 경고 0, wrapper exit 0. [로그](../godot/.tmp/sw_e/warning_final.log) |
| Headless load | `graceful headless shutdown complete`, `Godot headless load check passed.`, wrapper exit 0. [로그](../godot/.tmp/sw_e/load_final.log) |
| 작업 diff 및 스테이지 diff | `git diff --check`, `git diff --cached --check`로 검사. 커밋 직전 HEAD/index/정확한 경로를 다시 확인. |
| 실창 Vulkan | **BLOCKED (기준 트리의 공통 FX 의존성 누락)**. 5개 SW-E + 5개 SW-C 캡처와 시나리오 단언은 완료했으나 엔진 serious 오류 4개로 래퍼 exit 1. [첫 실행](../godot/.tmp/sw_e/visual_final.log), [재실행](../godot/.tmp/sw_e/visual_retry.log) |

집중 목록은 `viper_shadow_step_lockon_smoke`, `viper_shadow_step_angled_kick_smoke`,
`viper_shadow_step_port_smoke`, `short_hitstop_smoke`, `stutter_b_boot_warmup_smoke`,
`viper_jetpack_port_smoke`, `viper_jetpack_tutorial_hint_smoke`다.
RNG 차분은 락온 씰 내부의 시드 17/91007/20260909로 재실행했다.
유도는 전역/주입 스트림 불변, 2D 폴백 발동은 전역 불변, 비유도 접촉은
기존 전역 난수 2회 및 주입 스트림 불변을 확인했다.

각도 씰은 281개 검사, 프레임당 9쿼드(잔상 8+몸 1)를 통과했다.
복귀 경로의 기존 축 정렬 rect 대비 최대 모서리 오차는 `0.000015259px`다.
새 스모크 이름을 추가하지 않았으므로 CI/pre-push의 기존 등록을 유지했다.
전체 nightly 및 성능 인과 실험 완료를 주장하지 않는다.

초기 실행에서 `hit_size` 타입 추론 오류를 발견해 `Vector2`를 명시했고,
가로 전용 방향의 역수 계산에서 발생하던 소수점 오차는 정확한 기존 rx를
사용하도록 수정했다. 수평 좌표의 기존 동등성 단언은 완화하지 않았다.

## RED 반증

각 반증은 이 격리 트리의 한정된 임시 패치로 실행하고 원복한다.
각 로그는 실제 단언 실패와 `Smoke summary: PASS=0 FAIL=1 TOTAL=1`,
`wrapper_exit=1`을 포함한다. 파서 오류나 환경 BLOCKED를 반증 성공으로 세지 않았다.

| 임시 결함 | 실제 RED 인용 | 로그 |
|---|---|---|
| 원형 판정 복구 | `ERROR: SW-E ellipse diagonal eligible offset=(180.0, -180.0) rx=210.0`; `(190,-150)`도 실패 | [RED 1](../godot/.tmp/sw_e/red1_circle.log) |
| 세로 비율 1.0 | `ERROR: SW-E ellipse boundary offset=(0.0, -378.0) expected=true actual=false rx=210.0` | [RED 2](../godot/.tmp/sw_e/red2_ratio_one.log) |
| 이동 방향을 가로 전용으로 복구 | `ERROR: SW-E 2D destination offset=(300.0, -450.0) expected=(511.3265, 458.0103) actual=(560.0, 700.0)` | [RED 3](../godot/.tmp/sw_e/red3_horizontal.log) |
| 제트팩 투영 없이 결과 player_pos에 목적지 직접 기록 | `ERROR: SW-E jetpack ownership expected_offset=-241.990 actual=0.000`; `expected=461.010 actual=700.000` (다음 틱) | [RED 4](../godot/.tmp/sw_e/red4_direct_y.log) |
| 강도 크기를 정사각형으로 복구 | `ERROR: SW-E production hit_size expected=(420,756) actual=(420.0, 420.0)`; `dy=250.0 expected=0.338624 actual=0.000000` | [RED 5](../godot/.tmp/sw_e/red5_square_strength.log) |

## 실창 캡처

760×750, Vulkan, `content_scale_mode=DISABLED`.
NVIDIA RTX 5070 / Vulkan Forward Mobile에서 생성한 다음 5장을 직접 열어
우상단/수직 상승, 공 방향 회전, 자연 착지, 수평 복귀를 확인했다.
단, 아래 이미지는 **부트 오류가 있는 기준 환경의 픽셀 증거**이며 Vulkan 게이트
GREEN이나 전체 부트/성능 승인을 의미하지 않는다.

1. [우상단 공 유도 상승](../godot/.tmp/sw_e/visual/E01_upper_right_homing.png)
2. [바로 위 먼 공 유도 상승](../godot/.tmp/sw_e/visual/E02_far_above_homing.png)
3. [타원 밖 공 방향 2D 전진](../godot/.tmp/sw_e/visual/E03_outside_ellipse_2d_advance.png)
4. [폴백 자연 착지 후](../godot/.tmp/sw_e/visual/E04_fallback_landed.png)
5. [공 비활성 원점 복귀](../godot/.tmp/sw_e/visual/E05_inactive_ball_return.png)

실창 측정: `(280,-450)` 폴백의 기대/실제 목적지는 모두
`(536.6469,448.246)`, 각도 `-1.014197`, 제트팩 오프셋 `-251.754`였다.
공 비활성 복귀는 원점/실제 `(200,700)`, 각도 `3.141593`이었다.
기존 시나리오의 실제 S 입력 → 무영발 발동도 확인했다.

## 착지 및 보류

후보 브랜치 커밋 대상이며 본 저장소 착지/푸시는 이번 작업 범위 밖이다.
구현 후 검증을 시작할 때 외부 성능 측정 레인이 점유되어 래퍼가 실행을
차단했다. 이는 환경 BLOCKED이며 테스트 RED로 세지 않는다.
레인 해제 후 검사를 재개했으며 토큰 복제/플래그 삭제/가드 우회는 하지 않았다.

**[착지 차단] 공통 FX 의존성 누락:** 기준 `21cdf29d2`의
`stage7_akamu_afterimage_fx_host.gd`는 `battle_field_fx_host.gd`를 상속하지만
기준 트리에는 해당 파일과 `battle_field_fx_scope.gd`가 없다. 해당 소비자와
`battle_pso_prewarmer.gd`는 SW-E에서 바뀌지 않았다. 두 경로의
`git cat-file -e HEAD:<path>`는 모두 exit 128이다.
[기준 증거](../godot/.tmp/sw_e/baseline_block.log).

실창 재실행도 `Could not resolve script ...stage7_akamu_afterimage_fx_host.gd`
→ PSO 프리워머 컴파일 실패 → `new` 호출 실패로 동일하게 종료했다.
별도 경고 검사에서 `Could not resolve super class path
"res://scripts/core/battle_field_fx_host.gd"`를 직접 확인했다.
본 저장소에는 호스트 파일의 untracked WIP가 존재하지만, 그 파일 하나만으로는
누락 스코프와 registry/PSO 연결까지 완결되지 않는다. 이 공통 FX 마이그레이션을
SW-E에 부분 편입하거나 가짜 베이스로 우회하지 않았다.

관제탑에서 공통 FX 마이그레이션의 누락 의존성과 연결을 완결한 기준을 제공한 뒤,
같은 `run_serin_whirlwind_windup_visual_qa.ps1`의 wrapper exit 0까지 확인해야
착지할 수 있다. 현재 후보는 **기능/RED/경고/load 검증 완료, Vulkan 최종 승인 보류**다.

후속 관측: `green_typed.log`의 부트 프리웜 스모크는 한 번 `ObjectDB instances
leaked at exit`로 실패했다. 최종 `green_axis_exact.log`에서는 같은 부트 스모크가
누수 없이 통과했다. 이 간헐 관측의 원인은 확정하지 않았으며 baseline 결함이나
SW-E 회귀로 단정하지 않는다. 해당 프리웜 소유자는 변경하지 않았다.

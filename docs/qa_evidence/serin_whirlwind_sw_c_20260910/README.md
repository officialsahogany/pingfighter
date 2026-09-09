# 세린 선풍각 SW-C 후보 보고

- 기준: `cb5d28ad78250c6a8c8c7a0b04943a67d02a27ff` (SW-A/SW-B 통합 포함).
- 브랜치: `codex/serin-whirlwind-advance-20260910`.
- 재사용 트리: `D:/claude_tmp/bosspong_serin_kick_20260909`.
  시작 시 tracked/untracked 더티 0을 확인했습니다. 기존 SW-B ref를 보존하고
  지정 기준에서 새 브랜치만 만들었습니다. 새 트리/캐시 복사본은 만들지 않았습니다.
- 상태: 구현·반증·최종 집중/로드/경고/실창 게이트 완료. 이 보고서를 포함하는 커밋이 후보입니다.
  main 착지와 push는 수행하지 않습니다. SW-D 트리는 접촉하지 않았습니다.

## 구현 결과

활성 공이 반경 밖이면 공 방향으로 반경만큼 전진합니다. 반경 안에서는 9프레임 동안
예측 공 위치 옆으로 접근한 뒤 타격합니다. 공은 계속 이동하며, 실점 라인에 먼저
닿을 상황이면 기존 공 모션 경로에서 타격을 앞당깁니다. 높이와 착지는 제트팩이
소유하고, 골드의 공중 판정은 상승 전 발동 순간의 값을 유지합니다.

| 파일 | 변경 내용 |
|---|---|
| `godot/scripts/characters/viper_skill_geometry.gd` | 51px 사거리·9프레임 상수, 예측 공/근접 목적지 계산, 현재 공 방향 좌표 |
| `godot/scripts/characters/viper_skill_shadow_step_runtime.gd` | 반경 밖 전진, 전개 이동, 실제 공 위치에서 1회 타격, 높이 소유자 연결, 타이머/취소 |
| `godot/scripts/characters/viper_skill_activation_runtime.gd` | 전개 중 입력 엣지를 갱신하고 다른 스킬보다 진행 중 접근을 처리 |
| `godot/scripts/characters/viper_skill_shadow_step_ball_motion_runtime.gd` | 실점 직전 타격 및 전개 중 파동/홀로그램 조기 타격 차단 |
| `godot/scripts/characters/viper_skill_contact_runtime.gd` | 전개 중 패들 폴백 조기 타격 차단 |
| `godot/scripts/ball/ball_frame_motion_controller.gd` | 공 패스에서 제트팩이 산출한 위치를 scene snapshot으로 전달 |
| `godot/scripts/characters/viper_jetpack_state.gd` | 전개 중 추력 차단, 200px 이상 스킬 상승 후 추력 재개 시 순간 하강 방지 |
| `godot/scripts/characters/viper_skill_runtime.gd` | 전개 상태/좌표/반경 저장, 진행 중 공격 판정 |
| `godot/scripts/characters/viper_skill_reset_runtime.gd` | 전개 상태/좌표/반경 초기화 |
| `godot/scripts/characters/viper_skill_snapshot_builder.gd` | 전개 잔여 프레임·목적지·유도 여부 관측 |
| `godot/scripts/characters/viper_skill_shadow_effect_renderer.gd` | 유도 몸 중심 앵커, 9프레임째 발을 뻗는 4번 셀, 기존 비유도 표시 유지 |
| `godot/tests/viper_shadow_step_lockon_smoke.gd` | 전진/근접/높이/전개/실점/연계/골드/착지/RNG/입력/리셋의 생산 경로 검증 |
| `godot/tests/viper_shadow_step_port_smoke.gd` | 폐기된 반경 밖 복귀 기대를 전진으로 교체하고 기존 접촉·연계·헛침 씰 유지 |
| `godot/tools/serin_whirlwind_windup_visual_qa.gd`, `.gd.uid` | 실제 main과 입력/컨트롤러/공/결과 적용 경로의 5장 캡처 및 실제 무영발 입력 |
| `godot/tools/run_serin_whirlwind_windup_visual_qa.ps1` | AllowDuringPlay, 검증된 BelowNormal, 고유 엔진 로그, finally 우선순위 복구 |
| `docs/serin_whirlwind_kick_homing_contract.md` | 반경 밖 복귀·바닥 고정·즉시 타격 계약 폐기, 새 좌표/전개/연계/착지 계약 |
| `docs/character_skill_perk_checklist.md` | 승인된 SW-C 파리티 예외 반영 |
| `docs/godot_port_architecture.md` | 기존 런타임·제트팩·공 결과 브리지의 책임 기록 |
| `docs/godot_module_ownership_ledger.md` | 전개/높이/실점 앞당김/표시 소유자 기록 |

새 스모크 이름은 추가하지 않았습니다. 기존 lockon 씰을 확장하고 port 기대값을 갱신했으며,
CI/pre-push 목록은 각각 455개, 실제 `comm -3` 출력은 빈 값이고 exit 0입니다
([락스텝 증거](logs/ci_lockstep.txt)).
새 `get_instance` 조회는 추가하지 않았습니다.

## 사거리와 착지 근거

기존 공격 원본은 640×320, 명시된 4열×2행/8프레임, 셀 160×160입니다.
4번 셀의 몸/골반 중심을 육안으로 (80,112)에 고정하고, alpha ≥ 128의 발끝을
측정했습니다. 오른쪽은 (131,112)로 51px, 왼쪽은 (28,112)로 52px입니다.
y=108..115의 8개 행에서 같은 발끝 x가 검출됩니다. 런타임은 51px을 사용하며
왼쪽 1px 차이는 기본 공 반경 14.3px 안입니다. 확대 패들에는 기존 시트 배율을 씁니다.

- [원본 해시·픽셀 측정값](reach_measurement.json)
- 재현: `py -3.12 docs/qa_evidence/serin_whirlwind_sw_c_20260910/measure_reach.py`
- 소스 이미지는 변경하지 않았습니다. 경계 클램프에서는 정확한 51px 간격이 제한될 수 있습니다.

착지는 **자연 하강**을 선택했습니다. 기본 3px/프레임, EMP 홀드 배율, 기존 추력 재개,
홀드 시간/과열/충전 경로를 그대로 사용합니다. `force_land()`의 즉시 바닥 이동과
과열 초기화를 피합니다. 추가 검사에서 높은 공을 따라 200px 한계보다 올라간 뒤
추력 키를 누르면 기존 clamp가 순간 하강시키는 문제를 재현했고, 그 경우에도
기존 하강 속도로 한계에 접근하도록 수정했습니다.

## 반증

필수 반증 5개는 각각 생산 코드에 임시 결함을 주입하고 실제 래퍼 exit 1 및
`Smoke summary: PASS=0 FAIL=1 TOTAL=1`을 확인한 뒤 `apply_patch`로 원복했습니다.
세 번째 반증의 최종 로그에는 fixture 예외가 없으며 행동 단언으로 실패합니다.
추가 6번은 기존 추력 경로의 실제 결함을 새 경계 단언으로 재현한 RED입니다.

| 반증 | RED 로그의 실제 실패 문구 | 로그 |
|---|---|---|
| 목적지를 dash origin으로 복원 | `SW-C out-of-range advance direction=-1` 및 `direction=1` | [RED 1](logs/red1_return.log) |
| 제트팩 대신 player_pos 직접 반환 | `SW-C owner update retains height instead of restoring floor` | [RED 2](logs/red2_direct_y.log) |
| 전개 상수를 0으로 복원 | `SW-C exact windup hit frame=9` | [RED 3](logs/red3_zero_windup.log) |
| 실점 앞당김 제거 | `SW-C loss-line hit accelerated before nine frames` | [RED 4](logs/red4_no_loss_guard.log) |
| 사거리를 77.5px로 복원 | `SW-C impact body within measured reach on both axes` | [RED 5](logs/red5_old_reach.log) |
| 추가: 한계 높이 위에서 추력 재개 | `SW-C held thrust above jetpack ceiling descends gradually instead of snapping to 200px` | [RED 6](logs/red6_high_thrust.log) |

기본 유도는 프레임 0에 미타격, 9에 타격하며 소리/보상/킥 이벤트는 1회입니다.
실점 씰은 실제 BallMotionStepper에서 원래 하강 경로의 `boss_scored`와
앞당긴 타격 경로의 `none`을 대조합니다. RNG 시드 17/91007/20260909에서
유도는 전역/주입 난수 불변, 비유도 타격은 기존 전역 난수 정확히 2회입니다.

## 검증 결과

- 최종 복구 후 집중 5개: **PASS=5 FAIL=0**, 래퍼 exit 0,
  `All Godot smoke tests passed.`
  대상: lockon / port / angled kick(277 checks) / jetpack port / stutter B boot warmup.
- 확장 검증: 제트팩을 참조하는 기존 스모크 [48개 목록](jetpack_tests.txt) +
  angled kick / stutter B / core flip = **51개 중 44 PASS, 7 FAIL**, 래퍼 exit 1.
  이를 전체 GREEN이나 nightly 완료로 보고하지 않습니다.
- [최종 집중 로그](logs/final_focused.log): 래퍼 exit 0, 5/5 통과.
- [headless load](logs/headless_load.log): 래퍼 exit 0,
  `graceful headless shutdown complete`, `Godot headless load check passed.`
- [최종 경고 스캔](logs/final_warnings.log): 접촉 GDScript 14개, 경고 0, 래퍼 exit 0.
- [최종 Vulkan](logs/final_vulkan.log): `SERIN_QA_OK exit=0`, 5장 모두 760×750,
  DISABLED, 실제 S 입력 → 무영발 활성화 확인.
- `git diff --cached --check`: 스테이지된 후보 전체 통과, exit 0.
  보관 로그는 UTF-8·줄바꿈·행 끝 공백만 정규화했으며, 공백을 제외한 내용은 원본과 동일합니다.

### 기준 실패의 분리

SW-C의 **런타임 변경만** 임시로 걷어내 `git diff --quiet -- godot/scripts` exit 0을
확인하고, 실패한 7개만 기준 `cb5d28ad7` 코드로 재실행했습니다. 이후 저장해 둔
SW-C diff와 정확히 일치하도록 복구했습니다. 새 작업 폴더나 Git reset/checkout/stash는
사용하지 않았습니다.

| 기준에서도 실패한 테스트 | 비교 결과 |
|---|---|
| `battle_boot_resource_prewarm_smoke` | 프리웜 단계 관련 오류 8개 동일 |
| `character_selection_viper_start_smoke` | 이름/분류/초상화/모션 데이터 오류 81개 동일 |
| `horn_strawberry_mask_port_smoke` | 필드 파괴의 반사 계수 오류 1개 동일 |
| `lingpet_egg_runtime_smoke` | 영펫 공개/슬롯 타격 단계 오류 6개 동일 |
| `stage3_map_port_smoke` | Stage 3 시트/단계 오류 8개 동일 |
| `viper_air_blade_venom_edge_fallback_smoke` | 블레이드 쿨다운 폴백 오류 3개 동일 |
| `match_score_event_controller_smoke` | 후보 120초/기준 300초 모두 시간 초과. 기준 엔진 로그는 테스트 312행 배열 인덱스 오류 기록 |

6개 의미 오류의 문구 집합이 정확히 일치합니다. 시간 초과 항목은 별도 종료 실패이며
동일한 종료 실패가 기준에서도 재현됐다는 범위로만 판정합니다.

- [후보 확장 로그](logs/focused_all_jetpack.log)
- [기준 7개 재실행 로그](logs/baseline_failed_tests.log)
- [오류 집합 비교](baseline_comparison.json)
- [기준 런타임 동일성](logs/baseline_runtime_identity.txt)
- [점수 테스트 기준 엔진 오류](logs/baseline_match_score_engine.log)

## 760×750 Vulkan 캡처

실제 main 장면, Vulkan/Forward Mobile, `content_scale_mode=0` (DISABLED).
전개 중간 캡처는 `hit=false, windup=5`이고 공이 계속 하강합니다. 타격 직후와
바닥 복귀를 확인했으며, 실제 S 입력으로 무영발 발동까지 검사합니다.

1. [반경 밖 오른쪽 전진](visual/01_advance_right.png)
2. [반경 밖 왼쪽 전진](visual/02_advance_left.png)
3. [유도 근접 타격](visual/03_homing_contact.png)
4. [전개 4프레임, 미타격](visual/04_windup_frame4_unhit.png)
5. [착지 복귀 후](visual/05_after_landing.png)

## 보류와 착지 경계

- **SW-C 수정/후보 커밋 대상:** 전진·9프레임 전개·근접 타격·높이/착지·실점 방지.
- **기준 실패로 보류:** 위 7개 기존 테스트. 이 배치에서 관련 없는 소유자를 수정하지 않았습니다.
- **별도 런타임 경고:** 실창 로그에는 기존 프리웜 소유자의 unknown preset/module 경고와
  종료 시 ObjectDB leak 경고가 있습니다. 해당 소유자의 원인 분석/수정은 이번 범위에
  포함하지 않았으며, 접촉 GDScript 경고 0 및 실창 래퍼 통과와 구분합니다.
- **착지 보류:** main 통합은 별도입니다. SW-D 히트스톱은 포함하지 않았으며,
  공유 런타임 파일을 통합할 때 각 배치 변경을 보존해야 합니다.
- **증거 범위:** 자동 기능/픽셀 QA입니다. 사람의 타격감 판정이나 독점 성능 측정은 아닙니다.

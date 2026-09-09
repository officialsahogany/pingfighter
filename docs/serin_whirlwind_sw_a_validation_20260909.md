# 세린 선풍각 SW-A 검증 기록 (2026-09-09)

상태: **구현·기능 검증 완료 / 최종 Vulkan 승인 BLOCKED / 착지 보류**.

기준: `e5c0b9c83618315453e4b593a5d163feacf57543`.
브랜치: `codex/serin-whirlwind-range-20260909`.
격리 트리: `D:/claude_tmp/bosspong_serin_range_20260909`.
커밋·메인 착지·푸시는 하지 않았다. SW-B의 모션 회전과 원 표식 제거는 별도 배치다.
[후보 패치](../godot/.tmp/sw_a/runtime_candidate.patch), SHA-256:
`b3bb19899a7337369e761ad05d6aa53064424b25f8d36b0c04b9ad2613763afc`.
[접촉 파일 해시](../godot/.tmp/sw_a/candidate_hashes.json).

## 변경과 소유자

| 파일 | 변경 |
|---|---|
| `godot/scripts/characters/viper_skill_geometry.gd` | 반경을 이번 활주 총거리 스냅샷으로 변경하고 세로컷 삭제. 2D 원, 양수 반경, 목적지 좌상단 x 계약 유지 |
| `godot/scripts/characters/viper_skill_shadow_step_runtime.gd` | 유도 발동의 즉시 확정 타격, 초기화 전 반경 포착 및 지름 기반 강도, 도착지 패들 중심 기준 각도 1회 확정 |
| `godot/scripts/characters/viper_skill_runtime.gd` | `shadow_kick_angle` 단일 필드 소유 |
| `godot/scripts/characters/viper_skill_reset_runtime.gd` | 라운드/전체 리셋에서 각도 0 |
| `godot/scripts/characters/viper_skill_snapshot_builder.gd` | 각도 관측 필드 노출 |
| `godot/tests/viper_shadow_step_lockon_smoke.gd` | 앞/뒤·높은 공·짧은 활주·무효 티켓·고정 각도·강도·RNG 차분 검사 추가, 폐기된 세로컷/실이동거리 기대값 개정 |
| `godot/tools/serin_whirlwind_lockon_visual_qa.gd` | 실제 main 입력/컨트롤러/결과 적용 경로의 높은 앞쪽 공 및 뒤쪽 공 캡처, 범위 밖 복귀, 각도 로그 |
| `docs/serin_whirlwind_kick_homing_contract.md` | 총거리 반경·세로컷 폐지·확정 타격·각도 피벗·SW-B 표시 계약 |

기존 입력 리더 → 컨트롤러 → 스킬 발동 → `_apply_shadow_step_hit` → 결과 딕셔너리
적용 경로를 유지한다. 새 모듈/의존성/프리웜 키가 없다. 비용 100, 골드 16, 쿨다운,
화랑/무영발 연계 창, 단 한 번의 타격/사운드/보상, 보스 리턴 속도 복원 50%를
검증했다. 범위 밖 복귀의 파동/홀로그램/패들 폴백 소유자는 수정하지 않았다.

## 집중 검증과 회귀 반증

[복구 후 집중 스모크 로그](../godot/.tmp/sw_a/focused_final.log):
`Smoke summary: PASS=4 FAIL=0 TOTAL=4`, `WRAPPER_EXIT=0`.

- `viper_shadow_step_lockon_smoke`: 통과.
- `viper_shadow_step_port_smoke`: 통과.
- `viper_shadow_step_lockon_indicator_smoke`: 표시 RNG/실제 드로우 경로 포함 98 checks 통과.
  이것은 SW-A가 기존 드로우 소유자를 훼손하지 않았다는 증거이며 SW-B 표식 제거의 증거가 아니다.
- `stutter_b_boot_warmup_smoke`: 통과.

각 반증은 격리 트리의 해당 코드 한 부분만 임시 패치하고 같은 생산 경로 스모크를
실행했다. 각각 스크립트 단언 실패와 래퍼 종료 1을 확인한 뒤 패치를 역적용했다.
컴파일 오류나 환경 실패를 반증으로 계산하지 않았다.

| 반증 | 실제 RED 로그 인용 |
|---|---|
| 실이동 반경 복원 | [red_1_radius.log](../godot/.tmp/sw_a/red_1_radius.log): `ERROR: SW-A short dash 30 reaches 200 in either direction` |
| 세로컷 복원 | [red_2_vertical.log](../godot/.tmp/sw_a/red_2_vertical.log): `ERROR: SW-A front high ball in total radius without vertical cut` |
| 홀로그램 교차 조건 복원 | [red_3_intersection.log](../godot/.tmp/sw_a/red_3_intersection.log): `ERROR: SW-A front high ball guaranteed hit outside hologram rect` |
| 각도 0 고정 | [red_4_angle.log](../godot/.tmp/sw_a/red_4_angle.log): `ERROR: SW-A angle expected=-1.5707963267949`, `ERROR: SW-A angle expected=-0.78539816339745` |
| 이전 강도 박스 복원 | [red_5_strength.log](../godot/.tmp/sw_a/red_5_strength.log): `dy=180.0 center_t=0.000000 expected=0.142857` 및 `ERROR: SW-A near hit stronger; far hit retains nonzero center_t` |

다섯 로그 모두 `Smoke summary: PASS=0 FAIL=1 TOTAL=1`, `WRAPPER_EXIT=1`.
복구 후 실제 각도는 바로 위 `-1.570796`, 우상향 45도 `-0.785398`이며 공을
이동시키고 35프레임 진행해도 고정된다. 거리별 `center_t`는 80px에서
`0.619048`, 180px에서 `0.142857`.

RNG 차분 시드 `17 / 91007 / 20260909`: 앞·뒤 유도 발동과 효과 업데이트는 전역
난수 소비 0, 비유도 복귀 후 실제 접촉은 기존 전역 난수 2회, 의존성으로 전달한
게임플레이 RNG 상태는 모두 동일했다. 표시 전용 RNG 씰도 별도 통과했다.

인계서의 +150px / 패들 상단보다 180px 위 사례는 155x50 패들의 중심 간 거리가
약 254.02px이므로 기본 반경 210px 밖이다. 해당 사례에는 기존 거리 배율 1.5의
315px 스냅샷을 사용했고, 기본 210px 반경에서는 중심 바로 위 200px 공의 확정
타격을 별도로 검증했다. 생산 활주 관측 경로의 기본 210px 및 유효 보너스 570px도 유지됐다.

## 동일 표본 유도 빈도

[재실행 가능한 측정 코드](../godot/.tmp/sw_a/frequency.gd)와
[측정 로그](../godot/.tmp/sw_a/frequency.log). 변경 전 계산은 기준 커밋에서
추출한 geometry 원문을 로드했다. 현재 패들 중심 기준 x 거리 30~270px(30 간격),
y 오프셋 -210~0px(30 간격), 앞/뒤, 실이동 30/90/150px, 반경 상한 210px의
고정 격자 432개다.

| 실이동 | 방향당 표본 | 개정 전 방향당 성립 | 개정 후 방향당 성립 |
|---|---:|---:|---:|
| 30px | 72 | 1 | 37 |
| 90px | 72 | 7 | 37 |
| 150px | 72 | 13 | 37 |
| 앞·뒤 합계 | 432 | 42 (9.7222%) | 222 (51.3889%) |

증가량은 180건, 41.6667%p다. 이 수치는 공간 표본의 유도 자격률이며 사람 플레이
성공률이 아니다. 같은 현재 위치 상대 격자에서는 개정 전 geometry도 앞·뒤 수가
같다. 기존 뒤쪽의 추가 우위는 유도 실패 후 복귀 파동/홀로그램 접촉 경로에서 온다.

## 나머지 게이트와 실창

- [헤드리스 로드](../godot/.tmp/sw_a/load_final.log):
  `Godot headless load check passed.`, `WRAPPER_EXIT=0`.
- [접촉 7개 GDScript 경고 검사](../godot/.tmp/sw_a/warnings_final.log):
  `Godot warning scan passed with no GDScript warnings.`, `WRAPPER_EXIT=0`.
- `git diff --check`: 통과.
- Vulkan 760x750 캡처: **BLOCKED**. 캐시 보충 후 재실행은
  [레인 가드 로그](../godot/.tmp/sw_a/vulkan_final.log)의
  `Serin QA waits for performance lane release`, `WRAPPER_EXIT=1`로 차단됐다.
  `D:/tmp/stutter_audit_0902/LANE_BUSY.flag`는 21:39:38 생성 후 21:48:39 KST까지
  반복 확인에서 유지되었다. 타 세션의 잠금은 변경하지 않았다.

승인 가능한 실창 3장은 아직 없다. 캐시 누락 실행의 관측용 이미지만 다음 경로에
별도로 보존했다. **아래 이미지는 렌더 GREEN이나 SW-B 모션 승인 증거가 아니다.**

- [앞쪽 높은 공 유도 관측](../godot/.tmp/sw_a/initial_missing_cache/01_front_high_homing.png)
- [뒤쪽 유도 관측](../godot/.tmp/sw_a/initial_missing_cache/02_rear_homing.png)
- [범위 밖 복귀 관측](../godot/.tmp/sw_a/initial_missing_cache/03_out_of_range_return.png)

레인 소유 세션이 잠금을 해제한 뒤, 이 트리의 `godot/`에서 다음을 실행한다.

```powershell
./.tmp/sw_a/run_gate.ps1 -Gate vulkan -Label vulkan_final
```

`SERIN_QA_OK exit=0`와 `WRAPPER_EXIT=0`을 확인하고
`godot/.tmp/sw_a/visual/{01_front_high_homing,02_rear_homing,03_out_of_range_return}.png`
3장을 직접 검사해야 렌더 게이트가 닫힌다. `content_scale_mode=0` (DISABLED),
실제 픽셀 760x750을 QA가 기록한다. 추가 캐시 누락이 나오면
`seed_missing.ps1 -LogName <해당 로그>`의 80GiB 예산 검사를 먼저 통과해야 한다.

## 환경과 착지 상태

워크트리 생성 전 저장소 예산 검사를 통과했다. 동시 작업 중 D: 여유가 약
149GiB에서 83GiB로 줄어 전체 캐시 복사를 중단했다. 중단한 것은 이 작업이
시작한 robocopy 한 개뿐이며 기존 트리/프로세스는 정리하지 않았다.
이후 오류 로그가 지목한 캐시만 80GiB reserve 예산 검사를 거쳐 선택 복사했다.
헤드리스 `--import`는 실행하지 않았다.

첫 집중 검사에서 프리웜이 폰트/음원/텍스처 캐시 6개 누락으로 실패했으나 약
2.5MiB 보충 후 통과했다. 첫 로드는 메뉴 안개 텍스처 3개 누락으로 실패했으나
약 0.375MiB 보충 후 통과했다. 이 환경 실패를 코드 회귀로 분류하지 않았다.
체크아웃의 LFS 경고 366개가 있었지만 작업 범위 밖 자산 변경은 만들지 않았다.

첫 Vulkan 실행은 실제 입력 10/10 타격과 3장 저장까지 진행했으나 캐시 누락으로
래퍼가 `exit=0 serious=2054`를 검출해 실패했다. 해당 캡처는 시각 승인에 사용하지
않는다. 로그에 지목된 337개 캐시(할당 추정 1,391,853,568 bytes)를 예산 검사 후
보충했다. 대부분 main 캐시를 복사했으며, main에 없는 기존 `nekuring_cutin_anim`
캐시는 `D:/codex_tmp/bosspong_f_gate_ce663e4c`의 기존 아티팩트를 사용했다.
보충 후 D: 여유는 약 81.56GiB였다.

이 후보의 판정 검증과 SW-B 모션/표식 제거 검증은 별개다. 메인 착지와 커밋·푸시는
수행하지 않았으며, 전수 nightly 및 인계서에 나열된 무관 선재 RED 3종도 실행하지 않았다.

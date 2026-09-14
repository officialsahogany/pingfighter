# NR-6 허공환영 충전 중 근두운비행 유지 — 검토 후보

사용자 실플레이 NR-6 지시를 구현했다. 근두운 집중 스모크와 되돌림 반증,
접촉 경고 검사, headless load, 실창 검증을 완료했다. 허공환영 전체 스모크는
수정 전후 동일한 기준선 파싱 RED로 분리한다. 착지와 push는 관제탑 소유다.

## 기준과 격리

- 브랜치: `codex/smasher-nimbus-void-hold-20260914`.
- 지정 게이트 `C:/codex_gate_trees/mi_e_bf763d0_20260910`을 재사용했다.
  시작 detached HEAD는 `31605b5c8b3c8c888031cc5be4704a84b05c00f5`였다.
- 시작 시 본 트리 최신 HEAD를 재스냅샷하여
  `e2c563b10ade7cff158180f445600d3ef07fceff`를 후보 기준으로 삼았다.
- 스테이징 준비 시 본 트리 HEAD는 `a9474c7e68e2ea1cf26eed7d92e747e37eab474a`로
  진행했다. 추가 커밋은 타워 모달 제목 수정이며, 이번 접촉 파일 및 기준선 RED의
  `boss_ai_state.gd`/`smasher_void_phantom_smoke.gd`와 겹치지 않는다.
- 본 트리 `D:/main/bosspong`은 읽기만 했다. 기존 게이트 잠금과 상속 status 949건
  (시딩 자산 916건, 미추적 import 33건)을 보존했다. 새 워크트리, 완전 시딩,
  캐시 재수화, headless import는 하지 않았다. 초기 index는 비어 있었다.
- 후보 범위는 컨트롤러, 집중 스모크, 실창 QA와 wrapper, 캡처 1장, 이 보고서의
  정확한 6경로다. CI/pre-push 등록 목록은 변경하지 않았다.

## 변경과 생산 경로

`smasher_player_controller.update`에서 허공환영 충전 query를
`nimbus_land_lock`에서 `nimbus_hold_lock`으로 옮겼다. 착지 락은 공유 스턴과
`player_skill_input_locked`, 유지 락은 아이템 런타임과 허공환영 충전이다.
다른 컨트롤러 분기와 근두운 상태 구현은 바꾸지 않았다.

기존 락 경로가 실제 입력 snapshot을 근두운 `update_input`에 전달하고
`finalize_position`까지 수행한다. 유지 락은 W/S를 무시하고 더블탭 버퍼를 버리며,
비행 드레인과 잔상 갱신은 계속된다. S+좌클릭의 허공환영 접촉 소유권 및
근두운 더블탭 양보는 기존 NR-02와 NR-22의 실제 접촉 claim으로 확인했다.

## 값으로 확인한 씰

NR-22는 실제 `Void.try_launch_on_player_hit`로 충전을 시작하고 실제
`BallFrameMotionController.apply_smasher_void_phantom_charge`로 충전 시계를 진행한다.
충전 60프레임 중 앞 40프레임은 fixture 준비이며, 마지막 20프레임을 컨트롤러와
함께 측정했다. 허공환영 발동 비용을 제외한 비행 드레인만 비교한다.

| 씰 | 관측값 |
| --- | --- |
| NR-22 최고 고도 | 20프레임 모두 FLY(2), offset 350, physical y=350, tap buffer=-1 |
| NR-22 드레인 | 219.5 → 209.5, 합계 10.0. 충전 종료 시 lock=false, ball skip=false |
| NR-22 중간 고도 | 175에서 W/S 교대 입력 20프레임 모두 offset 175·y=525 유지 |
| NR-22 해제 다음 프레임 | W로 175 → 179·y=521·FLY. 최고 고도 350에서는 상한 350 유지 |
| NR-18 스턴 | 다음 프레임 LAND·y=374, 24px/frame 단조 낙하. 15프레임 후 y=700·IDLE·쿨 6초 |
| NR-20 투척 | 12프레임 FLY·offset 350 유지, 드레인 6.0, 잔상 2 → 1 자연 만료 |
| NR-20 해제 | W로 offset 179. 벽 설치/아이템 자동조작 유지 및 스킬 락의 착지 우선순위 통과 |

## 의도한 RED 반증

로그 루트: `D:/tmp/nr6_20260914/`. `red_void_as_land.log`는 생산 컨트롤러의
두 줄만 원래 분류로 되돌려 실행했다. 테스트 기대값은 바꾸지 않았다.
실제 wrapper exit 1을 확인한 뒤 국소 패치로 복구하고 GREEN을 재확인했다.

```text
NR-22 RED void_hold altitude=350.0 frame=1 locked=true phase=3 offset=326.0 y=374.0 buffer=-1 gauge=219.5
NR-22 RED void_hold 20_frames drain=0.0 charge_released=true ball_skip=false
NR-22 RED void_hold released next W altitude=175.0 offset=0.0 expected=179.0 y=700.0 phase=0
smasher_nimbus_ride_smoke: FAIL failures=44
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

## 기준선 RED 분리

수정 전 `void_baseline.log`와 수정 후 `smoke_final.log` 모두
`smasher_void_phantom_smoke.gd:1551`, `:1606`, `:1666`에서 아래 상수를 찾지 못해
파싱 단계에 실패했다. 수정 전 wrapper exit 1, PASS=0 FAIL=1 TOTAL=1;
수정 후 두 테스트 묶음도 wrapper exit 1, PASS=1 FAIL=1 TOTAL=2다.
근두운은 `ok failures=0`이고 실패한 테스트는 허공환영 전체 스모크 하나다.

```text
SCRIPT ERROR: Parse Error: Cannot find member "VOID_PHANTOM_REVEAL_DASH_MAX_DISTANCE" in base "res://scripts/ai/boss_ai_state.gd".
at: GDScript::reload (res://tests/smasher_void_phantom_smoke.gd:1551)
```

사용자 지시대로 이 기준선은 수정하지 않았다. 이번 NR-22가 통과한 것은 실제
허공환영 충전과 근두운 컨트롤러 결합 경로이며, 허공환영 전체 스모크 통과를 뜻하지 않는다.

## 최종 게이트

| 게이트 | 결과 / 로그 |
| --- | --- |
| 근두운 단독 스모크 | wrapper exit 0, `smasher_nimbus_ride_smoke: ok failures=0`, `PASS=1 FAIL=0 TOTAL=1` / `nimbus_final.log` |
| 허공환영 스모크 | 위 기준선 RED / `void_baseline.log`, `smoke_final.log` |
| 접촉 warning `-Paths` | GDScript 3개, wrapper exit 0, 경고 0 / `warning_final3.log` |
| headless load | wrapper exit 0, graceful shutdown 완료 / `headless_final.log` |
| 실창 Vulkan 760×750 | wrapper exit 0, `ok captures=1 void_hold` / `windowed_void_hold.log` |
| CI/pre-push 목록 | 535개 lockstep, 기존 allowlist 5개, new=0 stale=0 errors=0 / `inventory.log` |
| diff | 정확한 6경로의 `git diff --cached --check` exit 0 |

모든 런타임 wrapper는 `-AllowDuringPlay` 및 BelowNormal 검증, 고유 엔진 로그,
finally 우선순위 복원을 사용했다. 전체 CI/nightly는 실행하지 않았다.

실창 QA는 생산 main scene 부트 후 QA 소유 프레임만 제어하고 생산 컨트롤러,
결과 적용기, 실제 허공환영 상태와 렌더러를 사용한다. 충전 첫 20프레임 후
`lock=true phase=2 offset=350 drain20=10.0`, physical `(270,350)`을 기록했다.
[캡처](qa/smasher_nimbus_ride_20260914/18_fly_void_charge_hold.png)에서 공중 캐릭터와
충전 공을 직접 확인했다. 재현 명령은 `./tools/run_nimbus_ride_windowed_qa.ps1 -VoidHold`다.

실창 로그에는 GPU 이미지 포맷 변환, `smasher_void_phantom_writhe` unknown preset,
타워 map_seed, 종료 ObjectDB leak 등의 비치명 경고도 있다. wrapper의 치명 오류 검사는
통과했지만 실창 전체 로그를 경고 0으로 보고하지 않는다. 해당 경로는 이번에 수정하지 않았다.

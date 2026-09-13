# S9 — 재개 경로 공의 오래된 렌더 보간 구간 수리

기준 `c15e052a254933e7e0cb417c16554d95273c3538`, 브랜치
`codex/autosave-s9-resume-route-serve-20260912`.
사용자가 지정한 `D:/codex_tmp/bosspong_autosave_s10_20260913` 트리를 재사용했다.
S10 참조 `338c357a401eda1645a89d52f4145a4ea3c5023c`는 변경하지 않았다.
본 트리 편집·통합·푸시는 하지 않았다. 후보 상태는 `review_pending`이다.

## 진단과 원인 판정

**공 크기 ≈400 가설은 재현되지 않았다. 원인은 물리 좌표와 표시 좌표의 불일치다.**
수정 전에 실제 `main.tscn`을 부트하고 전투 물리 틱을 거친 대조군에서
득점 이벤트로 승리한 뒤 정상 승리 완료 콜백으로 지도에 진입했다.
seed 16의 연결된 guardian-spring에 도착한 NODE_MODAL을 실제 Store로 저장하고,
같은 private user dir을 사용하는 별도 프로세스에서 Entry.install → 부트 → 재개했다.
수정 전 Forward+/Vulkan 원본은 증거 루트의
`tower_s9_outer_34148_20260913082408998.wrapper.log`이다. 래퍼 exit **1**,
`Smoke summary: PASS=0 FAIL=1 TOTAL=1`: 아래 렌더 오차 단언이 실제로 실패했다.

물리·효과 owner 비교 원문:

```text
S9_OWNER_DIFF {}
S9_INTERPOLATION_BEFORE mode=normal previous=(380.0, 375.0) last_physics_usec=65136510 reset=true
S9_INTERPOLATION_BEFORE mode=resume previous=(380.0, 375.0) last_physics_usec=0 reset=true
S9_MAX_RENDER_GAP mode=normal gap=0.0
S9_MAX_RENDER_GAP mode=resume gap=283.115570068359
S9_CHILD_CHECKS mode=normal assertions=20 failures=[]
S9_CHILD_CHECKS mode=resume assertions=17 failures=["render remains within one real physics step"]
```

첫 서브 직전 공 크기 28.6, boost 1, 속도 (0,0), player_pos (302.5,700),
패들 155×50은 같았다. milk/long/strange scale=1, stopwatch 타이머=0/active=false,
brick_walls/trampolines=[], pending_brick_wall={}도 같았다.
임시 `BattleSceneState.set_value("ball_size")` 변경 추적에서 확대 쓰기는 없었다.
추적 코드는 후보에서 제거했다. scale들은 패들 크기를 바꾸며 공 크기 생산자는
effects result applier와 Alice size-shift다. S5 owner schema는 공 크기나 물리 보간
시계를 저장하지 않는다. stage 2의 이 재현에서 Alice 확대 쓰기는 관측되지 않았다.

원인 호출 경로:

1. `battle_physics_gate_coordinator._update_tower_ascent_flow()`가
   `flow.update_selective()` 뒤 전투 물리 처리를 조기 반환한다.
2. 경로 서브는 실 `ball_motion_stepper`로 움직이지만 일반
   `ball_update_controller.update()`의 `BallRenderInterpolation.begin_physics_step()`을
   거치지 않는다. `ball_pos_prev`와 `ball_interp_last_physics_usec`가 갱신되지 않는다.
3. 정상 전투를 거쳤으면 오래된 양수 timestamp의 elapsed fraction은 1로 포화된다.
   정상 지도는 이 우연으로 현재 물리 위치에 그려졌다.
4. 재개는 timestamp=0이므로 Engine의 매 프레임 interpolation fraction을 사용한다.
   일반 serve가 남긴 `ball_pos_prev=(380,673.3825)`가 전체 비행 동안 유지된다.
   drawer가 일회성 reset을 소비한 다음부터 이 오래된 출발점과 현재 위치를 섞는다.
5. 실제 소비자는 `BattlePlayfieldSceneDrawer.draw_tower_route_selector_ball()` →
   `BattleDrawContext.build_scene_context/build_ball_draw()` →
   `BattleDrawBallContext` → `BallRenderInterpolation` → `BallRenderer`다.
   진단은 이 실제 builder/registry/owner의 결과와 framebuffer를 함께 읽었다.

fraction=0.5라면 물리 왼쪽 벽 x=14.3이 화면상 `(380+14.3)/2=197.15`에 나타난다.
또한 테스트의 실제 서브는 raw speed=411 px/s, boost=2.05,
effective speed=842.55 px/s였다. 표시 이동량이 절반이면 약421 px/s다.
이는 지시문의 x≈200 반전·영상속도≈411·멀리 떨어진 픽업을 같은 기전으로 설명한다.
이 산술은 영상 원본을 다시 측정한 결과가 아니다. 역사적 영상의 프레임별 fraction은
보존되지 않았으므로 숫자 일치는 설명 근거이며, 원인 확정은 위 생산 재현/역레그에 둔다.

## 수리 소유자

`tower_ascent_route_serve_runtime.update()`의 실 비행 결과 반환 직전에 기존
`_reset_owner_ball_interpolation()`을 호출한다. 이는 battle shell을 통해 기존
`BallRenderInterpolation.reset_ball_interpolation_on_owner()`로 연결된다.
일반 serve/teleport도 쓰는 소유자이며 재개 여부를 검사하지 않는다.
기존 bottom-wrap 내부 호출은 공통 반환 경로로 옮겨 중복 호출을 없앴다.
정상·재개 모두 각 실 경로 틱에서 현재 공 위치를 표시한다.

공 크기·raw speed·impact boost·바람·충돌·픽업·패들·저장 스키마는 바꾸지 않았다.
기존 wrap 씰은 reset의 누적 횟수가 아니라 각 update가 정확히 한 번 현재 위치를
게시함을 검사하도록 변경했다. 일반 전투의 부드러운 보간 소유자는 변경하지 않았다.

## 생산 전제와 씰 범위

- 공 기본 지름: `BattleSceneState.DEFAULT_VALUES.ball_size=28.6`; 물리 반경14.3.
- 경로 nominal speed: `TowerAscentTuning.TEMP_ROUTE_AIM_SERVE_SPEED_PER_SECOND=411`.
  실 serve의 boost는 기존 BallPhysics 정책에서 읽고 trace에 별도로 기록한다.
- stage 2/viper/champion NODE_MODAL 재개, seed16. 전투 종료 애니메이션·보상 선택은
  자동 플레이하지 않고 accepted victory 뒤 실제 presentation 완료 콜백을 호출한다.
  목적은 보상 UI가 아니라 전투를 거친 물리 owner와 재개 owner 비교다.
- checkpoint 씰은 실제 stage 1/smasher owner에 생성 그래프 전투 노드를 배치하고,
  실제 우유 사용·트램펄린 설치·득점 캡처 → durable cfg → 새 부트 로더 → 복원된
  점수로 승리 → 정상 지도 콜백을 검사한다. private frozen 복사본을 읽으므로
  대조군의 이후 자동저장이 reader의 입력을 바꾸지 않는다.
- 불씨는 환경 문자열뿐 아니라 실제 `match_score_state.is_ember_mode()`와 목표 점수를
  검사한다. 전투 준비는 생산 `configure_ember_battle()`을 사용한다.
- 첫 비행 비교는 정상 지원 시나리오인 calm wind와 같은 RNG seed912를 고정한다.
  명중은 생성된 실제 노드/생산 hit_radius를 사용한다. 일반 바람·패들 불변은 기존
  `tower_ascent_route_serve_smoke`로 별도 검사한다.
- 물리 owner diff는 지시문의 size/boost/velocity/player/paddle와 실제 effect owner의
  scale/stopwatch/설치물 상태를 비교한다. 비저장 presentation particles와 Object
  instance ID는 동일성 계약이 아니다. checkpoint fixture가 이 구분을 명시한다.
- 설치물은 item owner에 남을 수 있지만 route motion context는 이를 받지 않는다.
  따라서 단순히 설치물을 남기는 역레그 대신 금지된 context 주입으로 충돌 검출을
  실제 RED로 만든다. 반경/속도 변조는 별도 작은 geometry 씰로 격리한다.
- headless checkpoint는 framebuffer가 없는 loading-drawn 장벽만 fixture에서 승인한다.
  실제 로딩 단계/owner 복원은 그대로 실행한다. Vulkan 레그에는 이 승인이 없다.
- 모든 실행은 private project/user dir을 autoload 이전부터 적용했다. 실 저장 경로를
  변경하거나 교체하지 않았다. AllowDuringPlay·BelowNormal·고유 로그·priority 복구를
  기존 래퍼와 S9 어댑터에서 사용한다.

## 검증 결과

최종 래퍼 exit·단언·픽셀 증거는 아래 표에 기록한다. 초기 진단/fixture 오류 로그도
삭제하지 않고 별도로 남겼으며, 성공 표에 포함하지 않는다.

아래 로그 이름은 모두 증거 루트 아래 `tower_s9_outer_<표의 로그 ID>.wrapper.log`다.
성공 항목의 실패 배열은 전부 `[]`; child의 실제 exit=0도 supervisor가 검사한다.

| 씰 | 불씨 | 래퍼 exit | 실제 단언/terminal | 로그 ID |
|---|---|---:|---|---|
| 첫 크기·owner parity·첫 비행·픽업·렌더 (Vulkan) | off | 0 | normal25 / resume22, supervisor18; PASS=1 FAIL=0 TOTAL=1 | `31636_20260913084830092` |
| 같은 씰 (Vulkan) | on | 0 | supervisor18; PASS=1 FAIL=0 TOTAL=1 | `42752_20260913084907206` |
| 명중 전후 추가 픽셀 캡처 (Vulkan, 최종 코드) | on | 0 | normal31 / resume28, supervisor18; PASS=1 FAIL=0 TOTAL=1 | `39556_20260913085353291` |
| 체크포인트 → 복원 → 승리 → 지도 (Vulkan) | off | 0 | writer27 / reader26; PASS=1 FAIL=0 TOTAL=1 | `48232_20260913083900819` |
| 일반 재개 + 체크포인트 (Vulkan) | on | 0 | normal25/resume22 + writer27/reader26; 각 supervisor12; PASS=2 FAIL=0 TOTAL=2 | `1596_20260913084049963` |
| 보간 리셋 생략 역레그 | off | **1** | resume17, 실패=`render remains within one real physics step`, gap429.7258 | `50804_20260913083422737` |
| 보간 리셋 생략 역레그 | on | **1** | resume18, 같은 단일 실패, gap472.0529 | `34500_20260913084039723` |
| 지름400 역레그 | off/on | **1/1** | 각8단언, 지름·픽업·x200·벽 반경 4실패; `far180` 접촉 | `42060_20260913083944923` / `39076_20260913084202119` |
| boost0.5 역레그 | off/on | **1/1** | 각8단언, `live route motion retains velocity/boost contract` 단일 실패 | `51048_20260913084026105` / `47484_20260913084324973` |
| trampoline context 주입 역레그 | off/on | **1/1** | 각8단언, `route excludes installation collision inputs` 단일 실패; event=trampoline | `43612_20260913084128024` / `50204_20260913084436288` |
| geometry + 기존 route serve + 기존 interpolation | off | 0 | PASS=3 FAIL=0 TOTAL=3, 각 `*_smoke: ok` | `43696_20260913083310172` |
| S4 + S5(input wait 포함) + S7 + geometry | on | 0 | supervisor9 / supervisor16 / S7 84 / geometry8; PASS=4 FAIL=0 TOTAL=4 | `50064_20260913084401128` |
| S4 + S5(input wait 포함) + S7 + headless checkpoint | off | 0 | supervisor9 / supervisor16 / S7 84 / writer23·reader22·supervisor18; PASS=4 FAIL=0 TOTAL=4 | `49052_20260913084616104` |
| 헤드리스 로드 | off | 0 | `graceful headless shutdown complete`, `Godot headless load check passed.` | `33112_20260913083955076` |
| 접촉 .gd warning scan | off | 0 | checked7/7, no GDScript warnings | `46428_20260913084501810` |
| 이후 QA supervisor/fixture 변경 재스캔 | off | 0 | checked2/2, no GDScript warnings | `7836_20260913085156073` |

S4/S5/S7 off/on과 headless checkpoint까지 실제 래퍼 종료를 확인했다.
CI/pre-push의 smoke 경로 집합은 **519/519, 대칭차=[]**다.
`git diff --check`도 exit0이다. 전체 nightly/full warning scan을 실행했다고 주장하지 않는다.

실창 판정: Forward+ / Vulkan / RTX5070, 2020×1246. 일반 재개와 checkpoint 재개의
첫 비행에서 실제 draw context와 물리 좌표가 일치했다. on checkpoint의 양쪽은
frame33, `(236.6682,217.9601)`, 실제 타격 거리55.521214 / 합산 hit_radius63.3으로
같은 노드를 맞췄다. `tower_s9_36528_3225776` 및 `tower_s9_45264_3366298` private
user dir의 실제 PNG를 열어 확인했다. 이는 새 안정 경계의 시나리오 수용이며,
제공되지 않은 역사적 영상/저장 조합 전체를 재플레이한 판정은 아니다.

최종 `tower_s9_8504_1503155` 레그에서도 양쪽 명중은 같은 frame33·좌표·반경이었다.
`C:/Users/woduq/AppData/Roaming/tower_s9_8504_1503155/`의
`resume_f032.png`와 `resume_arrival.png`를 실제로 열어 명중 직전 공 위치와
생산 도착 연출 0.12초 뒤 왼쪽 표적의 금빛 피격 표시를 확인했다.
`normal_arrival.png`도 같은 표적을 표시했다. 이 레그의 모든 측정 프레임에서
정상·재개 각각 `S9_MAX_RENDER_GAP ... gap=0.0`이었다.

실창 자식은 호스트에서 부트 후 우선순위가 바뀌는 현상을 관측했다. 최종 S9
supervisor는 자신이 만든 PID/StartTime만 200ms마다 감시하고 BelowNormal을
재검증한다. off 최종 레그는 normal425 / resume374회 검증, 각1회 drift 교정,
monitor exit0/receipt 보존이다. 다른 게임·에디터의 우선순위나 수명은 건드리지 않았다.
최종 추가 캡처 on 레그도 normal250 / resume348회 검증, 각1회 drift 교정,
양쪽 monitor exit0이었다.

초기 fixture의 미완료 부트/typed Array 오류, 잘못 지정한 존재하지 않는
`tower_combat_save_input_smoke.gd`, 효과 scale 직접 주입으로 패들 sync를 빠뜨린
대조군은 폐기한 진단 실행이다. 최종은 우유의 실제 activation owner를 사용한다.
없는 import 캐시는 asset SHA와 `.import` 내용이 일치하는 **112개/162,267,136 bytes**만
기존 격리 캐시에 보충했다. 매 복사에서 80GiB reserve를 확인했고 editor import는
실행하지 않았다. cache receipt 4종을 보존한다. 초기 결손 로그와 이 준비 실패를
기능 회귀로 분류하지 않는다.

`WritheEmberMaterial: unknown preset 'smasher_void_phantom_writhe'`와 일부 full-main/
S4/S7 종료의 ObjectDB warning은 원본 로그에 남아 있다. 종료 경고를 zero-leak
수용으로 바꾸지 않았다. 기존 route serve의 zero-object-leak 씰은 통과했다.

## 실 저장 및 범위 밖

실 슬롯은 읽기 전용 복사 한 번만 수행했다. 당시 파일은 지시문의 gen1838/run f2229daf가
아닌 gen2578/run d74b66b4, stage1/smasher였다. 복사 전·후·복사본 SHA256은 모두
`758BF4BE066CD1F7E924DB6B8E8EE7C5C2A51A5FCC594595ADCE2B24B675DDAC`였다.
원본 재개 세션 로그도 현재 user logs에서 찾지 못했다. 이 작업의 결함 재현은
실 슬롯을 재생성하거나 쓰지 않고 위의 새 안정 경계를 사용했다.

S5 capture 성능, main의 Ponk WIP, 설치물 정리 정책, Alice 크기 효과, 경로 공 재튜닝,
S10 기능·참조·통합, 전체 nightly 수용 판정은 범위 밖이다. store/async/fanout의
실플레이 중 형제 성능 씰은 이 작업의 통과 주장에 포함하지 않는다.

증거 루트: `godot/.godot/s9_evidence/` (ignored, 사용자 저장 복사본 포함; 커밋 제외).
child 원본 로그/trace/PNG는 각 래퍼 로그가 기록한 private project/user dir에 보존한다.

## 후보 접촉 경로

이 보고서가 포함된 커밋이 후보 tip이며, 실제 SHA는 최종 작업 응답에 기록한다.
커밋 대상은 아래 13개 경로뿐이다.

- `.github/workflows/godot-ci.yml`
- `docs/godot_module_ownership_ledger.md`
- `docs/godot_port_architecture.md`
- `docs/tower_run_autosave_s9_implementation_report.md`
- `godot/scripts/tower_ascent/tower_ascent_route_serve_runtime.gd`
- `godot/tests/tower_ascent_route_serve_smoke.gd`
- `godot/tests/support/tower_route_resume_checkpoint_probe.gd`
- `godot/tests/support/tower_route_resume_serve_fixture.gd`
- `godot/tests/tower_route_resume_checkpoint_smoke.gd`
- `godot/tests/tower_route_resume_geometry_smoke.gd`
- `godot/tests/tower_route_resume_serve_smoke.gd`
- `godot/tools/run_pre_push_checks.ps1`
- `godot/tools/run_tower_route_resume_qa.ps1`

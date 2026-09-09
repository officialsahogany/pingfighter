# 세린 선풍각 유도 범위 대칭화 + 각도 킥 계약 (Codex 지시문 / 배치 SW-A)

- 기준 HEAD: `e5c0b9c83618315453e4b593a5d163feacf57543`
- 브랜치: `codex/serin-whirlwind-range-20260909`
- 격리 워크트리: `D:/claude_tmp/bosspong_serin_range_20260909`
  (D: 여유 150G 확인. C: 는 15G 뿐이니 쓰지 말 것.
  새 워크트리는 `.godot/imported` 를 형제 트리에서 robocopy 로 씨딩하고
  헤드리스 `--import` 는 돌리지 말 것 — 트리당 Godot 프로세스 1개.)
- 짝 배치: `docs/serin_whirlwind_angled_kick_motion_claude_handoff.md` (배치 SW-B, 드로우 담당)

## 1. 사용자 결정 (2026-09-09)

전시회 이후 도입한 선풍각 유도(9/7, `cfb414819`)를 실제로 써 보니 두 가지가 걸린다.

1. **앞쪽에는 사실상 유도가 안 걸린다.** 활주한 방향 뒤쪽만 잡힌다.
2. 유도로 맞혀도 **기존 선풍각처럼 반대로 틀어 차는 모션**이라 "유도해서 때렸다"는
   감각이 없다. 어떤 각도든 그 각도로 다리를 뻗는 발차기였으면 한다.
3. 활주 중 표시되는 락온 원이 거슬리니 없앤다.

확정된 설계 결정은 다음과 같다.

- **유도 범위 = 이번 활주의 최대(총) 이동거리 반경, 세로컷 제거.**
- **유도 타격은 바닥을 유지한 채 공 방향 각도로 다리를 뻗는다.** 패들이 y 로 뜨지 않는다.
- 락온 표식 원 제거는 배치 SW-B(드로우 레인)가 담당한다. 이 배치는 **판정·계약만** 만진다.

## 2. 실측된 결함 (관제탑, 2026-09-09)

핵심은 "앞쪽 유도가 약하다"가 아니라 **"뒤쪽은 유도가 없어도 원래 판정이 있다"** 이다.

- 뒤쪽: 유도가 안 걸리면 원본 동작(활주 시작점으로 복귀)이 그대로 남는다. 복귀 파동
  (`110x90` 이동 박스, 프레임당 25px)과 도착지 홀로그램(패들 + `60x50`)이 **지나온 복도
  전체를 훑는다.** 그래서 유도 여부와 무관하게 맞는다.
  근거: `scripts/characters/viper_skill_shadow_step_runtime.gd:38,66,71-72`,
  `scripts/characters/viper_skill_shadow_step_ball_motion_runtime.gd:41-48`
- 앞쪽: **락온이 걸렸을 때만** 판정이 생긴다. 그런데 락온 조건 두 개가 모두 앞쪽을 죽인다.
  근거: `scripts/characters/viper_skill_geometry.gd:310-312`

```gdscript
var radius := minf(absf(player_pos.x - dash_origin.x), maxf(0.0, max_distance))
var in_range := radius > 0.0 and center.distance_squared_to(ball_pos) <= radius * radius \
    and ball_pos.y >= dash_origin.y - 50.0
```

1. **반경 = "지금까지 실제 이동한 거리"** 다. 기본 활주 총거리는 210px
   (`DASH_BASE_SPEED=40`, `DASH_DECEL_FRAMES=20`, `DASH_BASE_DURATION_FRAMES=15` 의
   감속 커브 적분 = `SHADOW_STEP_LOCKON_MAX_DISTANCE := 210.0` 과 일치).
   원의 중심이 **현재 위치**이므로 뒤쪽은 시작점이 정확히 반경 위에 있어 지나온 복도가
   통째로 들어오지만, 앞쪽은 "아직 가지 못한 거리"를 덮어야 해서 구조적으로 거의 안 들어온다.
   활주 도중에 S 를 누르면(가장 흔한 조작) 반경이 더 작아져 앞쪽은 사실상 0 이다.
2. **세로 게이트 `ball.y >= dash_origin.y - 50`** 은 공이 패들 윗면보다 50px 위로만
   올라가도 락온을 전부 끈다. 공이 패들에 닿기 직전에만 유도가 성립한다.

## 3. 작업 항목

### A-1. 반경 규칙을 활주 최대거리로 (`viper_skill_geometry.gd:309-316`)

- `radius` 를 **실이동거리 대신 `maxf(0.0, max_distance)`** 로 바꾼다.
  `max_distance` 는 `viper_skill_runtime.gd:385` 에서 활주 시작 프레임에
  `ShadowDashDistance.compute_total_dash_distance(timer + elapsed_frames, dash_distance_multiplier)`
  로 한 번만 적분된다 = 이번 활주가 끝까지 갔을 때의 총 이동거리. 수련·샘터 기도·
  신비의 주사위의 `dash_distance` 배율이 이미 반영되어 있으므로 퍽 스케일은 자동으로 따라온다.
- `radius > 0.0` 가드는 유지한다(활주 0 = 유도 없음).
- **세로 게이트 `ball_pos.y >= dash_origin.y - 50.0` 을 삭제한다.** 이제 반경 원 하나가
  유일한 공간 조건이다(2D 거리이므로 위쪽 공도 반경 안이면 성립).
- 함수 주석의 좌표 계약(`z = 클램프된 패들 좌상단 x`)은 그대로 유지한다. 배치 SW-B 의
  드로우가 이 계약에 의존한다.

**반증 요구**: `dash_origin_valid` 가 거짓인데 `shadow_lockon_active` 가 참이 되는 경로가
없음을 확인하라. `max_distance` 는 활주 시작 시에만 갱신되므로, 활주 없이 이 값이 남아
쓰이면 "활주 안 했는데 210px 유도"가 된다. `update_lockon` 첫 줄의
`runtime.dash_origin_valid and runtime.dash_grace_frames > 0.0` 가 이미 막고 있다는 것을
씰로 고정하라(활주 0 레그).

### A-2. 유도 성립 = 확정 타격 (`viper_skill_shadow_step_runtime.gd:87-91`)

세로컷이 사라지면 공이 패들보다 200px 위에 떠 있어도 유도가 성립한다. 그런데 캐릭터는
바닥에 남으므로(사용자 결정) 현행 도착지 박스(패들 + `60x50`)로는 그 공에 닿지 못한다.
"반경 안이면 맞는다"가 유도의 계약이므로 **유도가 성립한 발동은 조건 없이 타격을 발행한다.**

- 현행:

```gdscript
if homing:
    var hit_rect := ViperSkillGeometry.shadow_step_hologram_hit_rect(...)
    if hit_rect.intersects(ViperSkillGeometry.ball_rect(config, config)):
        result.merge(runtime._apply_shadow_step_hit(...), true)
```

- 개정: `intersects` 조건을 제거하고 `homing` 이면 무조건 `_apply_shadow_step_hit` 을 발행한다.
- **강도 스케일 보정**: `_apply_shadow_step_hit` → `shadow_step_hit_profile` 의 `center_t` 는
  `hit_size` 대비 공까지의 거리로 계산된다. 공이 도착지 박스 밖이면 `center_t` 가 0 으로
  포화되어 항상 최소 배율이 된다. `hit_size` 를 **`Vector2(락온반경 * 2.0, 락온반경 * 2.0)`**
  으로 넘겨 "유도 거리가 가까울수록 강한 킥"이 유지되게 하라. 락온 반경은
  `clear_lockon()` 이 0 으로 지우기 **전에** 지역 변수로 포착해야 한다
  (현행 코드는 `clear_lockon(runtime)` 이 `result` 조립보다 앞에 있다).
- 비유도(범위 밖) 경로의 파동/홀로그램 판정과 5초 패들 폴백은 **손대지 않는다**(원본 파리티).

이것은 밸런스 변경이다. 지시문에 명시된 사용자 결정("유도가 걸리면 앞이든 뒤든 맞는다")의
직접 결과이며, 임의 상향이 아니다. 보고서에 유도 성립 빈도 변화를 수치로 남길 것.

### A-3. 킥 각도 필드 노출 (`viper_skill_runtime.gd`, `viper_skill_shadow_step_runtime.gd`)

배치 SW-B 가 발차기 스프라이트를 이 각도로 회전시킨다. **런타임이 단일 진실 원천이다.**

- 신규 필드 `var shadow_kick_angle := 0.0` (`viper_skill_runtime.gd` 의 shadow_* 필드 근처).
- 발동 프레임에 1회 확정하고 이후 고정한다(프레임마다 공을 쫓지 않는다).
  - 유도: `shadow_kick_angle = (shadow_lockon_ball_pos - shadow_target_center).angle()`
  - 비유도: `shadow_kick_angle = 0.0 if shadow_reverse_dir > 0 else PI`
    (원본 수평 킥과 픽셀 동일해야 한다)
- **각도 기준점 계약**: 원점은 **도착지 패들 중심**(`shadow_target_center`), 라디안,
  `+x = 0`, 화면 y 는 아래가 양수이므로 **위쪽 공은 음수 각도**다. 이 문장을 그대로
  `docs/serin_whirlwind_kick_homing_contract.md` 에 옮겨 적어라. SW-B 가 이 기준점으로
  스프라이트 피벗을 잡는다.
- `viper_skill_reset_runtime.gd` 에 `shadow_kick_angle = 0.0` 초기화를 추가한다.
- `viper_skill_snapshot_builder.gd` 에 `"shadow_kick_angle"` 을 추가한다(씰 관측면).

### A-4. 계약 문서 개정

`docs/serin_whirlwind_kick_homing_contract.md` 에 반영: 반경 규칙 변경(실이동 → 활주 총거리),
세로컷 제거, 유도 = 확정 타격, `shadow_kick_angle` 계약, 그리고 **락온 표식은 폐지되어
표시가 없다**는 사실(배치 SW-B).

## 4. 함정

- **`ViperSkillRuntime` 필드 재선언 금지 (9/7 실사고)**: 씰·QA 픽스처가
  `extends ViperSkillRuntime` 로 `shadow_kick_angle` 을 재선언하면
  "member already exists in parent class" 로 파싱 3중 RED 가 난다. 스텁이 필요하면
  `RefCounted.new()` + `get()` 기반으로 짜라.
- **RNG 차분 시드**: `aimed_kick_launch_angle` 의 **비유도** 경로는 전역 난수를 2회 소비한다
  (9/7 기록). 확정 타격으로 유도 성립 빈도가 오르면 비유도 난수 소비 횟수가 줄어 기존
  RNG 씰이 흔들릴 수 있다. 연출 난수가 권위 게임플레이 RNG 를 진행시키지 않는지
  **차분 시드 테스트를 반드시 재실행**하라.
- **프리웜 키 씰 동반 (9/7 회귀 `41619c086`)**: deps 빌더에 `get_instance(...)` 를 새로
  추가하면 `battle_scene_update_prewarm_plan.get_player_control_context_keys` 를 같은
  커밋에서 갱신하고 `stutter_b_boot_warmup_smoke` 를 돌려라. 이 배치는 새 인스턴스가
  필요 없을 것으로 보이지만, 필요해지면 위 규칙이 적용된다.
- **GRT-049 (Ball-Path Owner-Snapshot Stat-Refund)**: 충돌 중 `owner.set(...)` 로 스탯을
  쓰지 말고 반드시 `result` 딕셔너리로 돌려라.
- **GRT-016 (VISIBLE vs LIVE)**: 이 배치는 가시성 조건을 건드리지 않는다. 만지게 되면
  배치 SW-B 와 락스텝이 깨진다.
- `git add -A` 금지. 경로 인자 커밋(`git commit -- <경로>`) 금지 — 워킹트리 내용을 취해
  무관한 WIP 이 딸려 들어간다.

## 5. 씰 (`godot/tests/viper_shadow_step_lockon_smoke.gd` 개정)

레그를 추가하라. 모두 결정적이어야 한다.

1. **앞쪽 유도**: 오른쪽으로 활주, 공이 진행 방향 +150px·패들 윗면보다 180px 위
   → `in_range == true`, 타격 발행, `shadow_kick_angle` 이 음수(위쪽)이고 우상향.
2. **짧은 활주 앞쪽**: 실이동 30px 만 한 상태에서 앞쪽 200px 공
   → `in_range == true`. **반경이 실이동거리가 아님을 못 박는 레그다.**
3. **뒤쪽 유도**: 기존 레그 유지, 회귀 없음.
4. **범위 밖**: 활주 총거리 + 60px 지점의 공 → `in_range == false`, 원본 복귀 동작
   (도착지 = `dash_origin_pos`, `shadow_kick_angle` 이 `0.0` 또는 `PI`).
5. **활주 0**: `dash_origin_valid == false` → 유도 없음, `max_distance` 잔값이 새지 않음.
6. **각도 단언**: 공이 바로 위 → `-PI/2` 근처(±0.15rad), 우상단 45° → `-PI/4` 근처.

**반증 (각각 RED 를 실제로 확인하고 보고서에 붙일 것)**

1. 반경을 `minf(실이동, max_distance)` 로 되돌리면 레그 2 가 RED
2. 세로컷 `ball.y >= dash_origin.y - 50` 을 되살리면 레그 1 이 RED
3. 확정 타격을 `intersects` 조건부로 되돌리면 레그 1(높은 공)이 RED
4. `shadow_kick_angle` 을 항상 `0.0` 으로 고정하면 레그 6 이 RED
5. `hit_size` 를 현행 도착지 박스로 되돌리면 원거리 유도의 `center_t` 가 0 으로 포화됨을
   단언하는 레그가 RED

## 6. 게이트

`godot/` 에서:

1. 집중 스모크: `viper_shadow_step_lockon_smoke`, `viper_shadow_step_port_smoke`,
   RNG 차분 시드 씰, `stutter_b_boot_warmup_smoke`
2. `./tools/run_headless_load_check.ps1`
3. `./tools/run_warning_scan.ps1 -Paths <접촉 파일>` (전체 스캔 선재 실패는 분리 보고)
4. `git diff --check`
5. **실창 캡처 3장** (760x750): 앞쪽 유도 성립 / 뒤쪽 유도 성립 / 범위 밖 복귀.
   `content_scale` 은 DISABLED 로 두어라 — 논리 해상도 축소로 before/after 가 같아지는
   공허 GREEN 이 재발한다.

선재 RED 로 알려진 것(이 배치와 무관, 기준 HEAD 에서 바이트 동일하게 재현되면 통과 처리):
`viper_air_blade_venom_edge_fallback_smoke`,
`lingpet_mokrin_transform_registration_smoke`, `smasher_void_phantom_smoke`.

## 7. 보고 요구

- 파일별 변경 요약과 각 반증의 RED 로그 인용
- 유도 성립 빈도 변화 수치(개정 전/후, 동일 시나리오)
- 실창 캡처 3장 경로
- 착지 보류/블록된 항목이 있으면 명시적으로 분리해서 적을 것

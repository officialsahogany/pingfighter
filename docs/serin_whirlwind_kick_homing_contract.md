# 세린 선풍각 유도 계약 (2026-09-09, SW-A / SW-B)

선풍각(`shadow_step`)은 이번 활주 총이동거리 반경 안의 공으로 유도한다. 이는 Python의
복귀 전용 동작에 대한 의도된 설계 변경이다(GRT-053). 락온 실패 시 기존
`clamp_player_pos(dash_origin_pos, ...)` 복귀 계산과 기존 타격 창을 보존한다.

## 좌표와 판정

- Godot `player_pos`와 `dash_origin_pos`는 모두 패들 좌상단이다. 반경은
  `maxf(0.0, shadow_lockon_max_distance)`이며 현재까지의 실이동거리와 무관하다.
  유효 활주 티켓(`dash_origin_valid` + 양수 유예)이 없으면 잔여 최대거리 값으로
  유도할 수 없다. 최대거리 0 역시 유도 불가다.
- 목적지 공식 `ball.x - sign(ball_vel.x) * width/2`는 패들 **중심**을 뜻한다.
  저장하는 좌상단 x에는 폭/2를 다시 빼고 `clamp_player_pos`를 적용한다.
  y는 활주 시작 레인으로 고정한다. 정지 공이면 패들 중심이 공 x와 일치한다.
- 현재 패들 중심과 공 중심의 2D 거리가 반경 이하여야 한다. 세로컷은 없다.
  `ball_active=false`, 유효 활주 티켓 부재, 유예 만료는 락온을 닫는다.
  유도가 성립하면 홀로그램 사각형과 공 사각형의 교차 여부와 무관하게 발동
  프레임에 확정 타격한다. 패들은 시작 레인 y를 유지한다.
  강도 프로파일에는 도착지 패들 중심과 `Vector2(반경 * 2, 반경 * 2)`를 넘긴다.
  반경은 `clear_lockon()` 전에 포착한다. 기존 프로파일의 축별 거리 비율
  `center_t = 1 - min(1, max(abs(dx), abs(dy)) / 반경)`을 유지하므로 가까울수록
  강하다. 원 밖 비유도 복귀의 파동/홀로그램/패들 폴백 판정과 시간창은 유지한다.
- 상한은 활주 시작을 관측할 때 `timer + elapsed_frames`와
  `dash_distance_multiplier`를 기존 감속 곡선에 넣어 한 번 계산한다. 기본
  15프레임 활주는 210px이며 하프 활주와 유효 퍽 보정도 해당 스냅샷을 따른다.
- 연계 방향은 발동 전 패들 중심에서 공 쪽을 향한다. 정확히 같은 x는 +1이다.

## 킥 각도와 표시 계약

원점은 **도착지 패들 중심**(`shadow_target_center`), 라디안,
`+x = 0`, 화면 y 는 아래가 양수이므로 **위쪽 공은 음수 각도**다.

- `shadow_kick_angle`은 발동 프레임에 한 번만 정하며 이후 공 이동을 쫓지 않는다.
  유도는 `(shadow_lockon_ball_pos - shadow_target_center).angle()`,
  비유도는 `0.0 if shadow_reverse_dir > 0 else PI`다.
- 런타임이 각도의 단일 소유자다. 스냅샷으로 관측하며 `reset_round`와
  `reset`에서 0으로 초기화한다. SW-B가 이 중심을 스프라이트 피벗으로 사용한다.
- 최종 표시 계약: **락온 표식은 폐지되어 표시가 없다.** 원 제거와 발차기 회전은
  SW-B 드로우 배치의 구현 범위다. SW-A 단독 후보는 판정·각도·계약만 변경하므로
  SW-B 결합 전 캡처를 새 발차기 모션이나 표식 제거 완료의 증거로 사용하지 않는다.

## 소유자와 소비자

`viper_skill_geometry.shadow_step_lockon_target`는 순수 계산이며 Vector4로
반경/판정/목적지 좌상단 x/방향을 반환한다. `viper_skill_shadow_step_runtime`
소유자가 매 프레임 스칼라 필드를 갱신하고, 발동 시 다시 계산한다. 새 컨테이너
할당은 없다. 이동 후 갱신에는 `viper_player_controller`의 실제 이동 config를
전달한다. 발동 직전에도 갱신하여 다른 스킬의 조기 반환으로 오래된 표식이 남지
않게 한다.

발동 프레임에 기존 `_apply_shadow_step_hit(..., "hologram", ...)`를 호출하고
반환 결과를 컨트롤러/`BattleSceneActorUpdateResultApplier`까지 전달한다.
`battle_update_player_control_deps_builder`가 `ball_physics`를 제공하므로 기존
공 업데이트 타격과 같은 감쇠 배율을 사용한다. 속도/커브, 강화 퍽, 골드, 쿨다운,
게이지 및 `core_flip`/무영발 창은 기존 소유자가 처리한다.

기존 초기 발사각 함수는 전역 난수 두 개를 소비한다. 유도 발동에서 시작된
타격(즉시/지연 모두)은 같은 방향 제한/퍽 bias 공식에 방향별 반구간 중간값
27.5도와 회피 구간 중간값 37.5도를 공급한다. 속도/커브 프로파일은 그대로이며
유도 궤적은 결정적이다. 범위 밖 복귀 타격의 기존 난수 경로는 보존한다.

런타임/스냅샷 관측 필드(락온 필드의 관측 가능성과 표식 표시는 별개):

| 필드 | 의미 |
|---|---|
| `shadow_lockon_active` | 공 활성 + 유효 활주/유예 창 |
| `shadow_lockon_radius` | 이번 활주 총이동거리 반경 |
| `shadow_lockon_in_range` | 2D 반경 판정, 세로컷 없음 |
| `shadow_lockon_ball_pos` | 공 중심, 게임 좌표 |
| `shadow_lockon_target_x` | 클램프된 **패들 좌상단** 목적지 x; 실루엣 중심에는 폭/2를 더함 |
| `shadow_kick_angle` | 도착지 패들 중심 기준의 고정 발차기 각도(라디안) |

발동/유예 만료/공 비활성 및 `viper_skill_reset_runtime.reset_round`에서 락온 5개 필드가
즉시 비활성/0으로 돌아간다. `reset()`은 같은 라운드 초기화 소유자를 호출한다.
득점/라운드 전환의 기존 초기화 경로를 이용하며 새 별도 드로어나 FX는 없다.

## 검증 소유자

- `viper_shadow_step_lockon_smoke`: 좌/우/정지 공, 벽, 앞/뒤 대칭, 높은 공,
  짧은 활주, 반경 밖/유효 활주 없음/거리0, 각도 고정과 리셋, 반경 기반 강도,
  즉시 1회 타격, 이후 중복 없음, 상한/유효 보너스, 상태 만료/리셋, RNG,
  컨트롤러 결과 및 실제 의존성 빌더의 감쇠 소유자.
- `viper_shadow_step_port_smoke`: 범위 밖 발동 후 기존 파동/공 접촉의 파리티.
- `serin_whirlwind_lockon_visual_qa`: 실제 main 장면에서 입력 라우터/실제 리더/
  커맨드/활주/결과 적용을 통과하는 자동 재현 플레이 10회와 Vulkan 캡처.
  자동 재현 성공률은 사람의 전시회 플레이 난이도 판정을 대신하지 않는다.
- SW-A 반증: 실이동 반경 복귀 / 세로컷 복귀 / 사각형 교차 조건 복귀 /
  각도 0 고정 / 이전 강도 박스 복귀 각각의 RED와 복구 GREEN을 별도 기록한다.

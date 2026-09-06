# 지시문 세린 선풍각 유도(활주 반경 락온) — 런타임 규칙·연계·씰 (Codex)

발행: 관제탑 2026-09-07. 사용자 결정: 전시회에서 세린 선풍각 진입장벽이 높았다 → 활주 거리 반경 안에 공이 있으면 공 뒤쪽으로 유도해
선풍각을 맞힌다. 유도 목적지 = **공 뒤쪽 패들 반 칸**(사용자 선택). 표식(반경 원·공 마커)은 별도 Claude 지시문
`docs/serin_whirlwind_kick_lockon_indicator_claude_handoff.md` 소유 — 이 배치는 상태 필드만 노출한다.
기준 HEAD: 발행 커밋의 부모. 격리 워크트리 신규 `codex/serin-whirlwind-homing-20260907`.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 **커밋** 후 보고(미검증이어도 커밋). 완전 체크아웃 + 형제 트리 임포트 캐시 씨딩.
레인 플래그(`D:\tmp\stutter_audit_0902\LANE_BUSY.flag`) 있으면 Godot 게이트 대기.

## 관제탑 확정 현황 (선풍각 = `shadow_step`, ko "선풍각", 비용 100, 쿨 15초)
- 활주 시작 기록: `scripts/characters/viper_skill_runtime.gd:364-368` — `dash_origin_pos = before_player_pos`, `dash_origin_valid`,
  `dash_grace_frames = SHADOW_STEP_DASH_GRACE_FRAMES`(활주 직후 유예), 매 프레임 감소.
- 발동: `viper_skill_shadow_step_runtime.gd:7-56 try_dash_activation` — 게이트(pressed_edge·dash_origin_valid·grace>0·횡입력 없음·게이지) →
  `shadow_target_pos = clamp_player_pos(dash_origin_pos, play_left, play_right, paddle_width)`(**활주 시작 위치로 복귀**), `reverse_dir` =
  target/origin x 비교, 활주 취소, 홀로그램·파동·킥 타이머 세팅(`ready_frames 60`, `kick_ready_frames 300`, `phantom_frames 18`), 반환
  `{player_pos: shadow_target_pos, player_speed: 0, …}`.
- 타격: `viper_skill_shadow_step_ball_motion_runtime.gd:37-54` — 파동 rect(`shadow_step_wave_motion`, `wave_speed 25`)가 공과 겹치거나
  홀로그램 히트 rect(`shadow_step_hologram_hit_rect(target, paddle_size, padding)` + 충돌 크기 (120,160))가 공과 겹치면
  `_apply_shadow_step_hit` → `viper_skill_shadow_step_runtime.gd:59+ apply_hit`(`shadow_hit_consumed` 1회, `shadow_step_hit_profile` 로
  속도/커브, `ball_physics.apply_dampened_multiplier`, 퍽 보너스, core_flip 연계 창).
- 연계 방향 소비자: `shadow_hologram_kick_dir`·`shadow_wave_dir`·`phantom_strike_curve_dir`(무영발/혈영참/마셜 연계, 렌더러
  `viper_skill_shadow_effect_renderer.gd:32-33` 파동 좌우).
- 상수 묶음: `viper_skill_runtime.gd:441 _get_shadow_step_hit_constants`, `SHADOW_STEP_*`. 지오메트리 `viper_skill_geometry.gd`
  (`ball_rect :300`, `get_ball_pos`, `clamp_player_pos :662`, `shadow_step_* :306-375`).
- 씰: `viper_shadow_step_port_smoke`(파리티 씰, GRT-053), `viper_core_flip_port_smoke`, `viper_practice_mode_smoke` 등. 원본 Python
  `shadow_step`(쉐도우 백스텝)은 복귀 전용 — 유도는 **의도된 설계 이탈**이며 파리티 씰에 설계 결정으로 기록한다.

## 설계 규칙 (결정적, RNG 0)
1. 발동 프레임에 `dash_distance = |player_center.x − dash_origin_pos.x|`(활주 실이동), 상한 = 캐릭터 활주 최대 거리(감속 커브 총합
   `compute_total_dash_distance` 계열, 없으면 튜닝 상수). `dash_distance ≤ 0` 이면 유도 없음.
2. 락온 판정: `distance(ball_center, player_center) ≤ dash_distance` **그리고** 공이 홀로그램 히트 rect 의 세로 도달 범위 안(공 y 가
   패들 레인 상단 − padding.y 이상). 둘 다 참일 때만 유도. 아니면 현행 복귀 동작 그대로(파리티 경로 불변).
3. 유도 목적지: `x = ball_center.x − sign(ball_vel.x) × paddle_width × 0.5`(공 진행 방향 뒤쪽 패들 반 칸; `ball_vel.x == 0` 이면 `ball.x`),
   `clamp_player_pos` 로 클램프, y 는 레인 고정. `reverse_dir`/`shadow_wave_dir`/`phantom_strike_curve_dir` = 공이 플레이어 기준 오른쪽이면
   +1, 왼쪽이면 −1(연계 방향이 공 쪽을 향하게).
4. 유도 타격: 발동 직후 같은 프레임에 홀로그램 히트 rect 와 공 겹침 판정을 **즉시 1회** 수행(겹치면 `_apply_shadow_step_hit` 홀로그램 소스,
   `shadow_hit_consumed` 로 이중 타격 방지). 겹치지 않으면(공이 빠르게 이탈) 현행 파동·홀로그램 창이 그대로 이어받는다. 속도/커브
   프로파일·퍽 보너스·core_flip 연계 창은 변경 없음.
5. 표식용 상태 노출(런타임 필드, 매 프레임 갱신, 프레젠테이션 전용): `shadow_lockon_active: bool`(활주 중 또는 유예 창), `shadow_lockon_radius:
   float`(현재 dash_distance), `shadow_lockon_in_range: bool`, `shadow_lockon_ball_pos: Vector2`, `shadow_lockon_target_x: float`(유도 예정 x).
   기존 스냅샷/HUD 경로에 실어 Claude 드로어가 `get()` 으로만 읽게 한다. 리셋/득점/라운드 전환에서 초기화(`viper_skill_reset_runtime`).
6. 게임플레이 RNG·다른 스킬 게이트·게이지 비용·쿨다운 불변. 연습 모드(`viper_practice_mode`)에서도 동일 규칙.

## 지시
1. `try_dash_activation` 에 락온 분기 추가(규칙 1~4). 지오메트리 계산은 `viper_skill_geometry.gd` 에 `shadow_step_lockon_target(...)`
   static 으로(순수 함수, 씰 단위 검증 가능). 기존 복귀 분기는 바이트 수준으로 유지.
2. 규칙 5 필드 추가 + `_get_shadow_step_hit_constants` 에 상한 상수 등록. 매 프레임 갱신은 기존 활주 추적(:364-368) 옆에서, 할당 0.
3. 씰: `viper_shadow_step_port_smoke` 에 설계 결정 기록 + 신설 `viper_shadow_step_lockon_smoke` — (a) 공이 반경 안·세로 도달 범위 안 →
   목적지 x = 공 뒤쪽 반 칸(좌/우 진행 각각), 같은 프레임 히트 1회, 연계 dir 이 공 쪽; (b) 반경 밖 → 현행 복귀(목적지 == 활주 시작 위치,
   히트 없음); (c) 반경 안이지만 세로 밖 → 복귀; (d) `ball_vel.x == 0`; (e) 클램프(벽 근처); (f) 활주 거리 0 → 복귀; (g) 이중 타격 0
   (`shadow_hit_consumed`); (h) 상한 캡; (i) 리셋에서 락온 필드 초기화; (j) 게임플레이 RNG 상태 불변(전/후 스냅샷). 역방향: 락온 분기 제거 시
   (a) RED. 실제 입력 리더 경로(`BattleSceneInputController` → 스킬 커맨드 버퍼, GRT-050) 관통 레그 1개. CI/pre-push 등재.
4. 실창 캡처(Vulkan 760×750): 반경 안 발동 직후 프레임(플레이어가 공 뒤에 서 있고 홀로그램 발차기 중), 반경 밖 발동(복귀), 연계(무영발)
   1장. 실플레이 로그: 유도 발동 10회 중 타격 성공 횟수 표(전시회 난이도 판단 자료).
5. 표준 게이트 전체(접촉 .gd 경고 스캔, headless load, diff --check). 접촉 파일에 타 세션 WIP 가 있으면 최소 헝크.

## 범위 밖
표식 드로우(Claude), 선풍각 아트/사운드, 다른 초식 유도, 비용/쿨다운 밸런스.

## 보고
규칙별 씰 라인, 유도 목적지 표(입력 → x), 캡처 3장, 실플레이 성공률 표, 브랜치 tip SHA·접촉 경로.

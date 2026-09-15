# PW-8 — 와이드 전장 실플레이 6차 피드백: 지속 게이지 바 위치·플레이어 하단 잘림 (Codex 지시문, 2026-09-16)

기준선: 본 트리 `cc48bdccf` 이후 최신 HEAD. **한 세션·한 배치. PW-7(로프·페이로드, d0 트리)과 파일이 겹치지 않으므로 병렬.**
지정 트리 `C:/codex_gate_trees/m6_highlight_20260911` 에서 브랜치 `codex/wide-bottom-hud-pw8-20260916` 을 기준선에서 만들어
작업하고 커밋해 SHA 를 보고하라. 트리의 ` M godot/assets/**` 는 LFS 유령 더티다: 손대지 말고 커밋 제외. 그 외 porcelain 0 확인.
**본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 착지는 관제탑.** `git read-tree -u`·`checkout`·`sparse-checkout reapply` 금지.

사용자 피드백 원문(2026-09-16 실플레이 6차, 스크린샷): 1) 지속형 아이템·지속형 초식의 게이지 바가 우측 활주구슬에 가려짐
→ 바를 왼쪽으로. 2) 플레이어 캐릭터가 하단에 아주 살짝 잘려 보임 → 조금 위로.

## 1. 지속 게이지 바 스택을 활주구슬 왼쪽으로 (피드백 1)
- 소유: `hud/horizontal_timer_gauge_stack.gd` `get_timer_bar_position(row, field_width)` = `(W − 150 − 16, 750 − 28 − row·18)`.
  1334 에서 x 1168..1318, y 722 → 활주구슬(중심 (W−91, 653), r 55, 프레임 장식 포함 ≈ r 67) 바로 아래·뒤에 걸린다.
  소비자: `sustained_timer_gauge_drawer.gd`(`DURATION_GAUGE_FRAME_*` 장식 프레임이 채널보다 크다), 지속 아이템/초식 타이머
  렌더러 10곳(`active_item_timer_gauge_renderer`, `viper_skill_timer_gauge_renderer`, `smasher_recovery/cleanse`, `dalji_vision_chosik`,
  `runtime_perk_hyeonmun_charyeok`, `mythic_item_armor_field`, `horn_strawberry_timer_gauge`, `smasher_wheel_state`, `warp_gate_presentation`).
- 계약(풀블리드만): 스택 오른쪽 끝을 활주구슬 프레임 왼쪽 끝에서 ≥ 12 field px 왼쪽에 둔다. 앵커는 `stage1_pillar_ui_layout.get_field_anchors`
  의 `player_dash_center`/`PILLAR_ORB_RADIUS_BASE` 에서 유도(중복 상수 금지): x_right = (W − 91) − 55 − 12 − 프레임 장식 여유 → 1334 에서
  채널 x ≈ 1000..1150. y 는 유지(722, 위로 쌓임). 760 은 무변(`(594, 722)`).
- 프레임 장식(`DURATION_GAUGE_FRAME_ALPHA_BOUNDS` 기준 실제 그려지는 폭)까지 포함해 겹침 0 을 기하 JSON 으로 증명. 지속형 초식
  (예: 달지 비전 초식 타이머)과 아이템 타이머가 2줄 이상 쌓일 때도 모두 왼쪽 앵커를 쓴다(스택 전체가 한 앵커).
- 씰: `horizontal_timer_gauge_stack_smoke`·`feedback16_t5_active_item_duration_gauge_smoke` 개정(1334 좌표·760 무변), 반증 1
  (앵커를 옛 값으로 → RED). Vulkan 캡처 1(지속 아이템 + 지속 초식 동시 활성, 활주구슬 옆).

## 2. 플레이어 열 살짝 위로 (피드백 2)
- 현행 `PLAYER_Y := 700`(`battle_scene_config.gd` + 중복 상수: `ball_update_static_config`, `smasher_plasma_state`,
  `battle_draw_playfield_scene_context`, `stage_ball_spawn_intro`), 패들 높이 50 → 패들 바닥 = 750 = 풀블리드 화면 바닥.
  캐릭터 스프라이트(근두운 등)가 패들 rect 아래로 내려가는 만큼 화면 밖으로 잘린다.
- 정책: 배치 A 의 보스 열과 대칭으로 `battle_playfield_width_policy.get_player_lane_y(width)` (풀블리드 = 700 − 12 = 688, 760 = 700).
  모든 PLAYER_Y 소비자가 정책/owner `player_pos.y` 를 읽게 감사(공 충돌·서브 원점·경로 선택 서브 원점 `HEIGHT − 85`·로프 밴드
  `750 − paddle_height`·활주/스킬 원점·그림자·하이라이트). 760 무변(반증: 760 에서 player_pos.y == 700).
- 수용: 5캐릭터 스프라이트의 알파 하단이 화면 바닥 위 ≥ 4 field px(기하 JSON, 근두운 탑승 포함), 가드율 하네스 무변(보스 기준),
  `player_rope_bounce`·`warp_gate_hud_anchor`(로프 밴드 y 변경 반영) GREEN. 오프셋 12 는 관제탑 가정 — 스프라이트 실측으로 최소값
  +4 여유가 12 를 넘으면 그 값으로 하고 보고.
- 씰: `stage1_wide_player_row_smoke.gd`(풀블리드 688·760 700·소비자 동기), 반증 1(정책 오프셋 0 → RED). Vulkan 4해상도 캡처
  (1920x1080·2560x1600·3838x2157·3840x2160) 하단 잘림 0.

## 공통 게이트
- focused 스모크(신규+개정)·반증·`run_headless_load_check.ps1`·`run_warning_scan.ps1 -Paths`·`git diff --check`·CI/pre-push 락스텝
  (`verify_focused_smoke_inventory.ps1`)·Vulkan 캡처. 보고: SHA·씰·반증 로그·캡처·기하 JSON·가정.

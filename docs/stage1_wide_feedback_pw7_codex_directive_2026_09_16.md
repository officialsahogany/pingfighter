# PW-7 — 와이드 전장 실플레이 5차 피드백: 범퍼 페이로드·로프 조작감 (Codex 지시문, 2026-09-16)

기준선: 본 트리 `a4219f4b5` 이후 최신 HEAD. **한 세션·한 배치.**
지정 트리 `C:/codex_gate_trees/d0_render_timing_20260912`(스파스, 어제 재실체화 완료) 에서 브랜치
`codex/wide-rope-feel-pw7-20260916` 을 기준선에서 만들어 작업하고 커밋해 SHA 를 보고하라.
트리의 ` M godot/assets/**` 는 LFS 유령 더티다: 손대지 말고 커밋 제외. 그 외 porcelain 0 확인.
**본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 착지는 관제탑.** `git read-tree -u`·`checkout`·`sparse-checkout reapply` 금지
(실체화 자산이 지워진다). 브랜치 전환은 `git branch <새> <기준>` + `git symbolic-ref HEAD` + 변경 경로만 파일로 갱신.

사용자 피드백 원문(2026-09-16 실플레이 5차): 1) 액티브 아이템 슬롯에 공이 맞으면 발동되는 것 제거.
3) 기력구슬/활주구슬에 A·D 이동으로 닿아 튕길 때 한동안 조작 불능인 것 제거. 4) 기력구슬/활주구슬에 활주로
부딪혔을 때 튕겨나가는 거리 2배. (2 큰 구슬 아래 반사 실점 방지·5 눌림 깊이 2배는 Claude 레인.)

## 1. 아이템 슬롯 발동 제거 (피드백 1)
- 소유: `ball/hud_obstacle_payload_resolver.gd` 의 `item_slot_` 분기(`use_slot`). 제거한다(공은 여전히 슬롯 rect 에
  반사하고 PW-2 B 링 펄스·wall_hit 큐는 그대로). `applied` 에 `item_slot_*` 가 더 이상 오르지 않으므로
  `ball_motion_event_processor` 의 `play_gauge_full` 게이트(`not item_slot_`)는 정리해도 된다.
- 씰: `hud_bumper_payload_resolver_smoke` PW3_ITEM 레그를 "누구 공이든 발동 없음"으로 개정(positive control =
  기력구슬 충전은 유지), `hud_obstacle_event_processor_smoke`·`route_aim_bumper_payload_gate_smoke` 의 슬롯 기대 정리,
  `hud_bumper_gauge_refund_smoke` 무변 확인. 지시문 PW-3 §아이템 항목은 폐기로 표기(docs).
- 반증: 분기 복원 → 아이템 레그 RED.

## 2. 이동 접촉 = 조작 불능 없음 (피드백 3)
- 현행 `characters/hud_rope_motion_state.gd`: 걷기 접촉은 `start(WALK_SPEED 4 × dir, WALK_DECAY 0.80)` 이고
  `is_active()` 가 `|velocity| > 0.05` 인 동안 true → `smasher_player_controller` 의 `rope_locked` 로 약 20프레임 입력이
  막힌다(4×0.8^n < 0.05). 사용자가 느낀 "통제 불능".
- 계약: 걷기 접촉은 **입력 잠금 없음**. 반동(≈20px)은 위치 밀림으로만 남기되 입력이 즉시 이긴다 — 예: 접촉 프레임에
  걷기 반동 거리를 4프레임에 걸친 위치 오프셋(`pending_walk_push`)으로 적립하고 `is_active()`(=잠금)는 활주 스태거/
  활주 반동에만 true. 로프 접촉 쿨다운(10f)·`register_paddle_hit`·소반동 큐는 유지. 걷는 중 구슬에 계속 밀어붙이면
  매 쿨다운마다 조금씩 밀려나지만 방향키는 항상 먹는다.
- 보스 로프(`boss_rope_*`, AI 클램프)는 무변.
- 씰: `player_rope_bounce_smoke` 개정 — 걷기 접촉 직후 프레임에 반대 방향 입력이 그대로 반영되고(`rope_locked` false),
  총 밀림 ≈ 19.8px 유지(±2). 반증: 잠금 복원 → RED.

## 3. 활주 접촉 반동 거리 2배 (피드백 4)
- `hud_rope_motion_state.gd` `DASH_SPEED 14 → 28`(감쇠 0.86 유지 → 거리 99.7 → ≈199.4px). 스태거 5f·후딜 0·트램펄린 큐
  유지. 벽/반대편 구슬을 넘지 않게 기존 클램프가 막는지 확인(1334 에서 활주 반동 200px 은 반대 로프까지 못 미친다).
- `player_rope_bounce_smoke` 의 `dash_px` 기대 99.6758 → 약 199.35(±1), 저항/면역 우회 채널 무변.
  `warp_gate_hud_anchor_smoke`(건곤환문 활성 중 로프 미발동) 무변 확인. 보스는 무변(사용자 언급 없음, 관제탑 가정).

## 공통 게이트
- focused 스모크(신규+개정) 재실행·반증 3, `run_headless_load_check.ps1`, `run_warning_scan.ps1 -Paths`, `git diff --check`,
  CI/pre-push 락스텝(`verify_focused_smoke_inventory.ps1`), Vulkan 캡처 1(활주 반동 200px 도달점).
- 보고: SHA·씰 목록·반증 로그·캡처 경로·가정. 기존 별건 RED(`warp_gate_port_smoke` 의 퍽 WIP 레그 등)는 분리 기록.

# 건곤환문 포탈 흡입·반대편 상단 배출 (WG-S1, Claude 세션 지시문, 2026-09-16)

사용자 요청 원문(2026-09-16): "건곤환문의 양쪽 포털이 액티브아이템 '흡인진'처럼 일정범위내 공이 내려오면 공을
빨아들임. 만약에 공을 빨아들이거나 공이 포털쪽에 착지하면, 왼쪽 포털이 흡입하였을 경우 1초 후에 우측 상단(보스
진영)에 포탈이 생기고 포탈에서 다시 공을 뱉어냄, 오른쪽 포털이 흡입하였을 경우 1초 후에 좌측 상단(보스 진영)에
포탈이 생기고 포탈에서 다시 공을 뱉어냄. 이 끌어당김 효과는 보스가 발사한 공에만 적용."

## 격리 조항 (필수)

- 작업 트리: `C:/codex_gate_trees/fb25_e3_fx_20260913` (클린, 스파스·LFS 스킵 트리). 본 HEAD `b92a986a2` 로 올려서
  시작한다. `read-tree -u` 금지(실체화 자산 삭제), `git checkout/reset/stash/clean` 금지, 브랜치 전환은
  `read-tree` + `symbolic-ref`. 새 브랜치 `claude/warp-gate-portal-suction-20260916`.
- `D:/main/bosspong` 본 트리 편집 금지(읽기만). 착지는 관제탑이 CAS 로 한다. 결과 = 격리 브랜치 커밋 SHA 보고.
- 커밋 메시지는 `-F <파일>`, 꼬리 `Co-Authored-By: Claude Opus 5 (1M context) <noreply@anthropic.com>`.
- 다른 세션의 진행 중 파일 금지: `stage1_playfield_renderer.gd`, `wide_floor_extension.gd`, `stage2_boss_skill_state.gd`,
  `smasher_plasma_fx_host.gd`(한령탄 WIP).

## 현재 구조 (읽고 시작)

- 건곤환문 = `scripts/characters/smasher_warp_gate_state.gd` (SKILL_NAME `warp_gate`, 기력 100, 20초, 좌우 벽 감기
  `wrap_player_position`, 포탈 프리젠테이션 `smasher_warp_gate_presentation.gd`, FX 호스트 `smasher_warp_gate_fx_host.gd`,
  잔상 `smasher_warp_gate_afterimage_state.gd`). 포탈 선 = `get_gate_lines()` (좌·우 x), 플레이어 열 y 는
  `PlayfieldWidthPolicy.get_player_y(owner)`. HUD 로프 `hud_rope_context.player_rope_left/right`.
- 흡인진(참고 구현) = `scripts/items/active_item_magnet_field_pull.gd` (`MAGNET_PULL_RADIUS 400`, `STRENGTH 0.125`,
  `apply_ball_pull(active, fps_scale, context)` 가 공 속도를 중심으로 당김) + `active_item_magnet_field_runtime.gd`.
- "보스가 친 공" 판정 = `ball_intensity.get_last_hit_by() == "boss"` (`ball_frame_motion_controller.gd:607` 참고),
  서브 직후는 `ball_serve_origin`.
- 공 경로/이펙트 경로 두 갈래(GRT-018): 공 위치·속도를 바꾸는 일은 공 경로(`ball_frame_motion_controller` /
  `ball_motion_event_processor`)에서, 타이머·FX 는 이펙트 경로(`battle_effects_update_controller`)에서.
- 새 런타임/상태를 추가하면 반드시 전수 등록: deps 빌더 3곳(`battle_update_effects_character_deps_builder`,
  `battle_update_match_player_skill_deps_builder`, `battle_update_player_control_deps_builder`) +
  `ball_dependency_context` 2곳(레거시 dict + `_get_round_instance`) + 정리 2곳(`ball_round_cleanup`,
  `match_reset_controller`) + `gameplay_actor_module_catalog` + `battle_boot_warmup_plan`. (피드백26 코덱스 리뷰가
  잡은 누락 유형, 다시 반복하지 말 것.)

## 계약 (씰이 이 문장을 그대로 검증한다)

1. 흡입 범위: 건곤환문 활성 중, 좌·우 포탈 중심(각 게이트 선 x, 플레이어 열 y) 반경 `WG_SUCTION_RADIUS`(가정 220,
   흡인진 400 보다 작게) 안에 **내려오는(vy > 0) 보스 타구**(last_hit_by == "boss")가 들어오면 흡인진과 같은 방식으로
   포탈 중심을 향해 당긴다. 플레이어 타구·서브 직후 공·올라가는 공은 당기지 않는다.
2. 포획: (a) 당겨진 공이 포탈 중심 `WG_CAPTURE_RADIUS`(가정 36) 안에 들어오거나 (b) 보스 타구가 포탈 x 띠
   (게이트 선 ± 포탈 반폭) 안에서 바닥(플레이어 열 아래)까지 내려오면 포획. 포획된 공은 화면에서 사라지고 그 프레임에
   실점 판정이 나지 않는다(공 경로에서 `skip_ball_motion_step`/비활성 처리, 실점 게이트보다 먼저).
3. 배출: 포획 1.0초(60틱 기준, fps_scale 보정) 뒤 **반대편 상단 모서리**(왼쪽 포탈 포획 → 우측 상단, 오른쪽 포탈
   포획 → 좌측 상단; 보스 열 y 아래 `WG_EXIT_Y`(가정 보스 열 + 90), x 는 벽에서 `WG_EXIT_INSET`(가정 110))에 배출
   포탈이 열리고 공을 뱉는다. 배출 방향 = 필드 안쪽·아래쪽 대각(가정 벽 반대 방향 x, 아래 y, 각 55도), 속력 = 포획
   당시 속력 보존(하한 = 서브 속력). 배출된 공의 `last_hit_by` 는 `"player"` 로 바꾼다(보스가 받아야 하고, 놓치면
   플레이어 득점). 결정 D1 참조.
4. 배출 포탈 수명 `PORTAL_LIFE_MSEC`(620) 재사용, 열림 → 배출 → 닫힘 3막. 배출 순간 `play_*` 큐 1회(기존 워프
   사운드 재사용; 새 WAV 금지).
5. 재포획 방지: 배출 뒤 `WG_RECAPTURE_LOCK_MSEC`(가정 1500) 동안 같은 공은 당기지도 포획하지도 않는다.
   건곤환문 지속시간 안에서 포획 횟수 제한 없음(결정 D2).
6. 라운드 종료·득점·리셋·매치 리셋·건곤환문 종료 시 대기 중인 배출(1초 타이머)은 취소되고 공은 정상 라운드 리셋
   경로를 따른다(포획 중이던 공이 유령으로 남지 않는다). 허공환영·근두운 봉인 등 기존 스킬 잠금은 영향 없음.
7. 툴팁/설명: `smasher_skill_config` warp_gate KO/EN 설명·motion_hint + `language_settings_data` 6개 언어 + 
   `smasher_skill_orb_tooltip_renderer.CONTROL_ROWS` 에 한 줄 추가("포탈 흡입 · 반대편 상단 배출"). 존댓말, 엠대시 금지.
8. 이펙트(Claude 레인, 절차 드로잉): 포탈 흡입 중 포탈 → 공 방향의 흡인 궤적(흡인진 파티클 팩토리 참고,
   `active_item_magnet_field_particle_payload_factory.gd`), 포획 섬광, 배출 포탈 = 기존 포탈 프리젠테이션 재사용 +
   배출 튐. 선 스트로크 금지, 빛으로. 프리웜·수명 정리(`gameplay_loop_audio_cleanup` 대상 아님) 확인.

## 결정 항목 (사용자 확인 전까지 가정으로 진행, 보고서에 표로 기록)

- D1 배출 방향/공격권: 위 3번 가정(안쪽 아래 대각, 플레이어 공격권). 대안 = 보스 쪽으로 수평 배출.
- D2 포획 횟수 제한 없음 / 대안 = 활성당 2회.
- D3 흡입 반경 220 / 포획 36 / 배출 지연 1.0초 / 재포획 잠금 1.5초.
- D4 포획 시 기력 보상 없음(건곤환문 반사와 동일 취급). 대안 = 반사 획득량과 같게.

## 게이트 (전부 통과 뒤 SHA 보고)

- 새 씰 `tests/smasher_warp_gate_portal_suction_smoke.gd`: 계약 1~6 을 문장 그대로 레그로. 실제 공 경로
  (`Detector`/`Processor`/`FrameMotion`) 와 실제 deps 빌더(effects/player_control) 를 태워서 판정(런타임 직접 호출만으로
  GREEN 만들지 말 것 = 공허 GREEN). 반증 ≥3(보스 타구 판정 제거·타이머 제거·반대편 계산 반전) RED 확인.
- 기존 씰 재실행: `smasher_warp_gate_presentation_smoke`, `warp_gate_afterimage_smoke`, `warp_gate_entry_flash_smoke`,
  `warp_gate_fx_host_lifecycle_smoke`, `warp_gate_hud_anchor_smoke`, `smasher_nimbus_ride_smoke`(NR-09 봉인),
  `smasher_void_phantom_smoke` 는 기준선 RED(본 트리 WIP 상수) 별건.
- `run_warning_scan.ps1 -Paths`, `run_headless_load_check.ps1`, `git diff --check`, CI/pre-push 목록 락스텝(현재 612).
- 실창 Vulkan 캡처 3장(흡입 중 / 포획 / 배출), 760x750 과 1334 와이드, `docs/qa/warp_gate_portal_suction_20260916/`.
- 보고: 계약 행 대조표(1~8 각 행 = 구현 파일:줄 + 씰 레그 이름), 가정 표(D1~D4), 기준선 RED 목록, 커밋 SHA.

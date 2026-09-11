# 지시문 피드백24 배치 E — Claude 절차 FX 3건: 수호의 샘터 FX 좌상단 누출 / 확인 문구 가림 / 승리 시 상대 불씨 → 무혼 수렴 연출 (Claude)

발행: 관제탑 2026-09-11. 원문: `피드백24.hwpx` 12·14·19(연출). 참조 `D:/tmp/fb24_ref/image{10,12}.png`, 색인 `docs/feedback24_review_and_batch_index.md`.
기준 HEAD: 발행 커밋 이후 최신 HEAD(배치 A 착지 후면 그 위). 격리 워크트리 신규 `claude/fb24-e-fx-20260911`.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 **커밋** 후 보고. 완전 체크아웃 + 형제 트리 임포트 캐시 씨딩.
레인: 절차 FX(베이크 조각 + `.gdshader` + `GPUParticles2D` + `Tween`)는 Claude 가 저작·배선·프리웜·수명·게이트까지 끝낸다.
규율: ★[[feedback_godot_vfx_no_cheap_stroke_outlines]](선 금지·빛으로), ★[[feedback_vfx_ornament_density_not_minimal]], GRT-045/046(클립), GRT-062(전투종료 detached FX),
GRT-065(ADD 프리멀티), GRT-066(`draw_primitive`), ★★RefCounted 소유 Node 수명 함정 3종([[project_feedback22_cf_guardian_spring_fx]]).

## E1 — 수호의 샘터 의식 FX 가 화면 좌상단에 따로 보임 (원문 12)

관제탑 확정 현황: 소유자 `scripts/tower_ascent/tower_guardian_spring_ritual_fx_host.gd`(Node2D, CF 착지 `524cfd8c8` 계열) +
`tower_guardian_spring_fx_texture_cache.gd`. 구동 `tower_ascent_flow_renderer.gd:6562-6594 _sync_guardian_spring_ritual_fx`.
후보 원인(전부 실측으로 확정할 것, 하나로 단정 금지):
- (a) `sync_ritual :244-245` — `context.center` 부재/비Vector2 면 `_center = Vector2.ZERO` → 베일/인장/전류 스프라이트·파티클이 (0,0) 에 그려진다
  (GRT-044 계열 폴백 크기/좌표). 어느 호출 경로가 center 없이 sync 하는지, 프레임 로그로 잡아라.
- (b) 재부모 `:6577-6582` 가 `call_deferred("remove_child")`·`call_deferred("add_child")` — 루트에 붙은 채 그려지는 프레임과 두 부모 사이
  프레임. 루트 기준 변환과 캔버스 변환이 다르면(레터박스 오프셋) 그 프레임의 위치가 어긋난다.
- (c) GPUParticles2D `local_coords=false` 전역 좌표 + `position` 갱신 전 `emitting=true`/`restart()` 프레임(`_burst_particles.position = at_position :937`,
  `_converge_particles :865/:901`), 또는 `one_shot` 재시작 시 이전 위치 잔상.
- (d) 셰이더 스프라이트 `Sprite2D.centered`/`offset` 와 `_layout(elapsed)` 순서(`:705-740` `position = Vector2.ZERO` 후 자식 배치).

지시:
1. 원인 확정 후 수리. 공통 처방: sync 첫 프레임에 center 가 유효하기 전엔 `visible=false`; 파티클은 `position` 확정 후에만 `emitting`;
   재부모는 즉시(`remove_child`/`add_child` 를 같은 프레임에, 물리/드로우 콜백 밖) 또는 호스트를 처음부터 캔버스 아래 생성.
2. 씰: 의식 시작 첫 3프레임·페이즈 전환 프레임에서 호스트 자식 전부의 전역 AABB 가 `statue_rect.grow(반경)` 안(좌상단 (0,0) 반경 64px 안에
   그려지는 노드 0). 역방향: center 를 빼고 sync 한 사본에서 RED.
3. Vulkan 실창 캡처: 의식 시작 직후 1장·CONFIRM 1장(좌상단 포함 전체 화면), 좌상단 128×128 확대 1장.

## E2 — "영혼소환술 초식을 배우시겠습니까?" 문구가 FX 에 가림 (원문 14)

관제탑 확정: 문구·예/아니오 는 캔버스 `_draw` 가 그린다(`tower_ascent_flow_renderer.gd:6597-6640 _draw_guardian_spring_confirmation`, 패널 rect
`confirmation_panel_rect`). FX 호스트는 그 캔버스의 **자식 Node2D** 라 부모 `_draw` 위에 그려진다(image10: 전류 띠가 문구를 덮음).
석상·의식 고리도 같은 `_draw` 에 있으므로 호스트를 통째로 뒤로 보내면(`show_behind_parent`) 석상 뒤로 숨는다 — 금지.

지시(둘 중 택1, 관제탑 권고 = 1):
1. **CONFIRM 페이즈 FX 후퇴**: 전류/베일이 `confirmation_panel_rect` 와 겹치는 부분을 셰이더 클립(패널 rect 를 유니폼으로 넘겨 alpha 0)하거나,
   CONFIRM 진입 시 Tween 으로 진폭·반경을 패널 위로 수축(0.25s). 패널 바탕은 현행 채움 유지 + 문구 뒤 먹빛 받침 알파 0.96.
2. 대안: 확인 패널을 별도 상위 CanvasItem(호스트 형제, z 위)로 옮긴다 — 히트/입력은 상태가 소유하므로 그리기만 이동.
씰: CONFIRM 프레임에서 문구 rect 안 FX 기여 픽셀(FX 켠/끈 캡처 차분) 평균 < 0.02, 문구 대비비 ≥ 4.5:1. 역방향: 클립 유니폼 0 사본 RED.
캡처: CONFIRM 2장(FX 켬/끔) + 차분 1장.

## E3 — 전투 클리어: 상대가 소모한 불씨 자리를 강조 → 불꽃이 중앙으로 모여 무혼이 된다 (원문 19 연출)

관제탑 확정 현황:
- 값은 배치 A-A7 이 `amount = boss_max` 로 바꾸고 record 에 `boss_ember_total` 을 싣는다(`tower_ascent_flow_economy_progress.gd:147-198`).
- 옛 "7-3=4" 연출 = `scoreboard_state.gd:173-260 start_victory_margin_transform`(MINUS_REVEAL → SCORE_MIRAGE → DEDUCTION_REVEAL,
  렌더 `scoreboard_overlay_renderer.gd:188-210`)이 `or is_ember_mode()` 로 **불씨 모드에서만 비활성**이다. 호출자
  `battle_scene_match_flow_driver.gd:411-453 _try_start_victory_margin_transform`(finish_callback → 보상 흐름).
- 상단 미니판 불씨 줄: `ember_top_mini_row_renderer.gd`(플레이어 좌·보스 우, 슬롯 = `boss_max`, `lit = boss_current`, 텍스처 `TextureCache.PIECE_FLAME`),
  마지막 소멸 연출 `ember_round_presentation.gd`(`_final_extinguish`, `FINAL_TOTAL_MSEC`, `should_hold_final` 900ms).
- 무혼 표기: 전투 중 좌상단 통화 띠(`stage1_pillar_ui_renderer` 통화 밴드, 무혼 아이콘=불꽃).

지시:
1. 불씨 모드 전용 `start_ember_victory_transform`(scoreboard_state, 같은 수명: `_final_victory_handoff_pending` 소비·finish_callback·스킵 규칙)을
   추가하고 match_flow_driver 가 불씨 모드면 이쪽을 부른다. 총 길이 ≈ 2.4s: (1) 0~0.6s 우측 보스 불씨 **빈 자리** N=boss_max 개를 순서대로
   점등 강조(빈 받침 위에 잔불 글로우가 되살아나듯, 텍스처 `PIECE_FLAME` 재사용 + 베이크 헤일로) (2) 0.6~1.7s 불꽃 N 개가 곡선(베지어, 시드 고정
   RNG 독립)으로 중앙 전광판 패널로 날아와 (3) 1.7~2.4s 한 점에서 합쳐지며 무혼 아이콘+숫자 `+N` 이 떠오르고, 좌상단 통화 띠 무혼 숫자가
   그 순간 갱신(잔액은 이미 결제됨 — 표시 지연만 연출; 스킵 시 즉시 최종).
2. 겹: 불꽃 스프라이트(기존 텍스처) + 꼬리 `GPUParticles2D` 1겹(ADD, 프리멀티 GRT-065) + 수렴 플래시 베이크 조각 1 + 숫자 팝 Tween. 선 긋기 금지.
   플레이필드 클립 호스트(GRT-045) — 미니판은 레터박스 상단 띠라 **화면 공간 호스트**를 쓰되 프레임버퍼 픽셀 변환(GRT-046).
3. 수명: 득점/서브/리셋/취소·씬 종료 시 정리(GRT-062), 프리웜은 전투 부트 사다리에 등록(GRT-042), 드로우 핫패스 할당 0.
4. 씰: 불씨 모드 승리 → transform 활성 → 2.4s 후 finish_callback 1회·N==boss_max 개 스폰·스킵 시 즉시 finish; 비불씨 모드는 기존 경로 불변.
   역방향: `is_ember_mode` 게이트 복귀 사본에서 transform 미시작 RED. 배치 B-B5(보상 화면 미니판 숨김)와 순서 충돌 없음 — 이 연출은 보상
   오버레이 **전** 전광판 위상에서 끝난다.
5. Vulkan 캡처 4장(강조·비행·수렴·숫자 팝) + 캡처 stretch 함정 주의(★[[reference_godot_capture_stretch_scale_vacuous_green]]).

## 공통
표준 게이트(접촉 .gd 경고 스캔 `-Paths`, headless load, `git diff --check`), CI/pre-push 락스텝, `stutter_b_boot_warmup`·프리웜 키 씰 GREEN.
접촉 파일 중 `scoreboard_state.gd`·`battle_scene_match_flow_driver.gd` 는 타 세션 WIP 가능 — 최소 헝크.

## 보고
항목별 원인 확정 근거(E1 은 (a)~(d) 중 무엇이었는지 프레임 로그), diff 요지, 씰 정/역, 캡처 목록(E1 3·E2 3·E3 4), 브랜치 tip SHA.

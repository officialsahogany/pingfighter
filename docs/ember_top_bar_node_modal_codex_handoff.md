# 지시문 배치 6 — 탑 NPC 노드(NODE_MODAL)에서 상단 띠(불씨 판 + 금화·무혼) 상시 표시 (Codex)

발행: 관제탑 2026-09-12. 기준 HEAD `4843f5800` 이후 최신(착지 시 관제탑이 3-way). 격리 워크트리 신규 `codex/ember-top-bar-node-modal-20260912`.
**금지**: 본 트리 편집·통합·푸시. 전투 규칙·판정·노드 보상·경제 로직 무변경. 노드 모달의 제목·버튼·배경 레이아웃 무변경.

## 사용자 요구

모닥불 같은 NPC 노드 화면에서도 상단 띠(불씨 점수판 + 금화·무혼 명판)가 **항상 보여야** 한다.

## 조사 결과 — 게이트만 열면 안 되는 이유 2개

1. **숨김 게이트**: `stage1_top_mini_scoreboard_scene_drawer._should_show_top_mini_scoreboard` 가 `NODE_MODAL` 에서 false.
   같은 함수의 보상 선택(`victory_loot_phase_state.is_reward_pick_active`)·퍽 선택(`runtime_perk_state.is_choice_active`) 숨김은 **유지**한다(fb24-B).
   이 숨김을 단언하는 씰 2개 = `tests/ember_top_mini_row_smoke.gd:327-329`, `tests/scoreboard_top_mini_retained_host_smoke.gd:412-429`
   → "NODE_MODAL 에서 보인다" 로 뒤집고, 로딩 external hide 와의 합성(:426-429)은 그대로 둔다.
2. **내용이 틀려진다**: 전투가 끝나면 `match_score_state.reset()` 이 `_ember_mode=false`, `ember_run_life_state.rules_active=false` 가 된다.
   그 상태로 게이트만 열면 `stakes.ember_mode=false` → c07 띠가 아니라 **옛 7점제 판에 0|0** 이 뜬다. 노드 화면에서 이건 오답이다.
   → 전투 밖 **런 투영(run projection)** 이 필요하다. 플레이어 불씨는 `tower_ascent_run_state.get_ember()/get_ember_max()` 에서 살아 있다
   (모닥불 "불로 정화한다" 가 이 값을 올린다 — 띠가 그 자리에서 갱신되는 게 이 요구의 핵심 가치다).

## Z-order (가정 아님, 캡처로 증명할 것)

NODE_MODAL 화면은 `battle_scene_drawer._draw_tower_ascent_fullscreen_map` → `flow_owner.draw(canvas)` 의 **즉시 드로우**이고,
`_draw_post_playfield_pillar_hud` 보다 **뒤**에 그린다. 미니판 리테인드 호스트는 같은 캔버스의 **자식 Node2D** 라 부모 명령 뒤에 렌더된다
→ 이론상 모달 위에 뜬다. 하지만 CanvasLayer·z_index·형제 순서로 어긋날 수 있으니 **실제 모닥불 화면 캡처로 띠 픽셀이 위에 있음을 증명**한다.
어긋나면 호스트의 `z_index` 로 고친다. 띠를 두 번 그리는 방식은 금지.

## 작업

### W1. 전투 밖 런 투영
- 새 소유 모듈 `scripts/hud/ember_run_hud_projection.gd`(RefCounted, 레지스트리 키 `ember_run_hud_projection`) 또는 `ember_score_display.cached_projection` 의 폴백 분기.
  조건: `tower_ascent_flow_owner.is_active()` 이고 런에 불씨 규칙이 걸려 있음(`TOWER_ASCENT_EMBER_RULES` 플래그·run_state 존재).
  값: `player_current/max` = run_state 라이브, **`boss_current = boss_max = 0`**(오른쪽 줄은 안 그림), `rules_active = true`.
- `ember_run_life_state` 는 배치 1 소유 — **읽기만**, 필드·메서드 추가 금지. `begin_battle/sync/reset` 무변경.
- scene drawer: 전투 투영이 null 이고 런 투영이 있으면 그것을 `ember` 로 쓴다. `stakes.ember_mode = true`(c07 띠 경로).
- 상태 키에 이미 `player_current/max` 가 있어 모닥불 정화로 값이 바뀌면 재발행된다 — **라이브 캡처로 증명**(정화 전/후 2장).

### W2. 보스 창 공백
- 노드 화면에서 오른콝 LED 창은 **숫자 없이 빈 창**. `scoreboard_top_mini_normal_renderer._get_score_layout`/숫자 배치가 "공백" 값(예: -1)을 받으면 글리프를 안 그린다.
  `0` 을 그리지 마라 — "보스 불씨 0 = 보스 사망" 으로 읽힌다. 듀스 렌더러 경로는 ember_mode 에서 안 타지만 -1 이 들어가도 안전하게.
- 오른쪽 불꽃 줄은 `boss_max=0` 이라 자동으로 0 draw. 레일·끝마감은 그대로(띠는 닫힌 모양 유지).

### W3. 금화·무혼
- 명판 표시 창(1080p 이상): 호스트가 이미 명판 안에 그린다 → 그대로.
- 명판 미표시(760x750·충돌): 통화는 `stage1_pillar_hud_scene_drawer._draw_gold_hud` 즉시 드로우 = **모달 아래에 깔려 안 보인다.**
  NODE_MODAL 이면 그 inside 레이아웃을 **호스트가** 그리고(호스트는 스크린 공간이라 어디든 그릴 수 있다), 필러 쪽 즉시 드로우는 억제해 이중 드로우를 막는다.
  상태 키에 금화·무혼 값은 이미 있다(B).

### W4. 제목 겹침 보고
- 모달 제목("모닥불" 등)이 상단 밴드와 겹치는지 1080p·1440p·3440x1440 에서 px 로 측정해 **보고만** 한다. 제목 이동은 범위 밖(관제탑 결정).

### W5. 씰
- 위 2개 씰 뒤집기 + 신규 `ember_top_bar_node_modal_smoke`: NODE_MODAL 에서 호스트 visible, 런 투영 값 = run_state, 보스 창 공백(글리프 0), 오른쪽 줄 draw 0,
  정화로 ember 증가 → 재발행 1, 통화 inside 경로가 호스트에서 1회·필러에서 0회, 보상 선택·퍽 선택은 여전히 숨김, 비탑 캠페인 무변경.
- 역방향: 런 투영을 끄면 옛 판 0|0 이 뜨는 것을 RED 로.
- CI/pre-push 락스텝.

## 게이트

스모크: ember 7종 + `scoreboard_top_mini_retained_host` + `feedback24_b_bugfix` + `feedback24_e_ember_victory` + `ui007_node_modal_unified_button` + 신규.
경고 스캔·헤드리스 로드·`diff --check`.
캡처(1080p·760x750): 모닥불·상점·수련·샘터·행자 노드 5종에 띠 표시, **띠가 모달 위에 있는 픽셀 증명**, 통화 명판/inside 양쪽, 모닥불 정화 전/후.

## 범위 밖

노드 모달 레이아웃·제목 위치, 보상/퍽 선택 화면의 판 표시, 지도 화면, 배치 1 상태 모듈, 새 에셋.

## 보고

변경 파일별 이유, z-order 증명 캡처, 제목 겹침 px 표, 씰 정/역 라인, 브랜치 tip SHA.

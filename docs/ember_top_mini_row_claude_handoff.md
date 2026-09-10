# 지시문 불씨(ember) 상단 미니 스코어보드 좌우 상시 줄 (Claude, 배치 3)

발행: 관제탑 2026-09-11. 선행 배치 = 배치 1 `7241b944a`(판정·차감·회복, Codex) · 배치 2 `23d60619d`(연출 표시, Claude).
이 배치는 배치 2 가 만든 불씨 줄을 **상단 미니 스코어보드 양옆으로 옮겨 상시 표시**한다. 판정·차감·회복은 여전히 배치 1 소유이고
여기서는 `ember_run_life_state` 를 `get()` 으로 읽기만 한다.
기준 HEAD: 발행 커밋의 부모. 격리 워크트리 신규 `claude/ember-top-mini-row-20260911`(형제 트리 임포트 캐시 씨딩, 트리당 Godot 1개).
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 커밋 후 보고. 레인 플래그 있으면 Godot 게이트 대기. 서사·대사 신설 금지.

## 사용자 결정 (2026-09-11, 레퍼런스 그림 기준)

1. **상시**로 둔다. 연출 창에만 뜨는 지금 방식을 폐기한다.
2. 전투 시작 인트로 줄과 라운드 차감 줄은 상단 줄에 **흡수**한다. 같은 정보를 두 자리에 두지 않는다.
3. 자리가 넘치면 **축약**한다.
4. 아이콘 옆 **숫자는 남긴다**.

## 현재 상태 (기준 HEAD)

- 상단 미니판의 두 LED 숫자는 이미 불씨 값이다. `stage1_top_mini_scoreboard_scene_drawer.gd:22-28` 이
  `EmberScoreDisplay.cached_projection` 의 `player_current/boss_current` 를 넘긴다.
- 미니판은 리테인드 자식 호스트에 그린다(`scoreboard_top_mini_retained_host.gd`). 정상 상태는 픽셀 불변이라 재드로를 안 한다.
  상태 키 단일 소스는 `scoreboard_renderer._build_top_mini_state_key`(:117).
- 불씨 줄은 `ember_round_presentation.gd` 가 화면 중앙 높이(`ROW_CENTER_Y_RATIO 0.400`) 좌우 끝(`ROW_MARGIN_X 46`)에
  인트로 1.65초 / 차감 1.2초 동안만 그린다. 창 밖에서는 draw 0.
- 미니판 자체가 `game_offset.y < 20` 이면 조기 반환하고, `NODE_MODAL` 에서는 호스트째 숨는다.

## 표시 계약

1. **자리**. 미니판 `box_rect` 좌우. 플레이어 줄은 board 왼쪽에서 왼쪽으로, 보스 줄은 board 오른쪽에서 오른쪽으로 자란다(지금 `direction` 규칙 유지).
   세로 중심 = `box_rect` 세로 중심. 치수는 `box_rect.size.y` 에서 파생한다(권장 시작값: 피치 = `box_rect.size.y * 0.54`,
   아이콘 높이 = `box_rect.size.y * 0.62`). 리터럴 24/26 을 그대로 쓰지 말 것 — 해상도에 따라 board 만 커지고 줄은 안 커진다.
   좌우 여유는 `(game_size.x - box_width) / 2` 로 약 306 게임단위 * scale 이다. 10칸 * 0.54 * 41 = 221 이라 여백이 남는다.
2. **상시**. 불씨 규칙이 걸린 전투(`rules_active` true, `stakes.ember_mode` true)면 항상 그린다. 규칙이 없으면(7점제·온라인·연습·F5)
   줄을 아예 안 그린다. 미니판이 숨는 경계(`game_offset.y < 20`, `NODE_MODAL`)는 그대로 따른다 — 호스트 안에 그리므로 자동이다.
3. **정지 픽셀이 기본**. 상시 줄은 일렁임 없이 정지 상태로 그린다. `_flicker_frame` 상시 적용 금지.
   일렁임·흔들림·꺼짐·연기·불티는 **연출 창 안에서만** 돈다.
4. **흡수**. 인트로 줄과 차감 줄을 화면 중앙 높이에서 없앤다.
   - 인트로(`battle_started_msec`) = 상단 줄 위 0.15초 스케일 인 + 밝기 펄스로 대체. 별도 줄 신설 금지.
   - 차감(`last_event.kind == "round"`) = 상단 줄의 해당 칸이 흔들리다 꺼진다. 연기·불티·이긴 쪽 밝아짐·숫자 롤다운은 지금 포락 그대로
     상단 자리에서 재생한다.
   - "마지막 불씨!" 배너는 지금 자리·지금 자산 그대로 둔다. 배너 창 동안 상단 줄은 계속 보인다(배너만 그리던 기존 분기는 배너에만 적용).
5. **축약 규칙**(관제탑 확정, 최대치 상한 12 · 보스 최대 7 기준).
   - `maximum <= 10`: 자리 `maximum` 개. 켜짐 `current`, 꺼짐 `maximum - current`.
   - `maximum > 10`: 자리 9개(켜짐 `min(current, 9)`, 나머지 꺼짐) + 축약 칩 1개 = 총 10칸 고정.
     칩 문구 `+N`, `N = maximum - 9`. 칩 색은 `current > 9` 면 켜짐색, 아니면 꺼짐색.
   - 축약 구간에서는 옆 숫자를 `현재/최대` 로 바꾼다. 비축약 구간은 지금처럼 현재값만.
6. **숫자**. 아이콘 줄 바깥쪽 끝에 붙인다(플레이어 줄은 왼쪽 끝, 보스 줄은 오른쪽 끝). LED 와 겹치거나 같은 크기로 경쟁하지 말 것.
   LED = 정확한 현재값, 줄 숫자 = 최대치 맥락. 롤다운은 줄 숫자에서만 돈다.
7. **오독 방지**. 파랑은 좌하단 게이지 오브, 빨강은 우하단 활주방울과 같은 계열이다. 물방울 실루엣으로 읽히면 "대쉬 남은 개수" 로 오독된다.
   심지 + 불꽃 실루엣과 꺼진 자리(회색, 알파 0.34)의 대비로 구분을 벌린다. 캡처 리뷰에서 이 축을 따로 본다.
8. **LOD**. 정적 HUD LOD·고주사 LOD 에서 연기·불티·흔들림 생략, 본체·꺼짐·숫자 유지(UI-004, 지금 `reduced_lod` 규칙 그대로).

## 지시

1. 신설 `scripts/hud/ember_top_mini_row_renderer.gd`. 순수 드로어다(상태 머신 금지). 입력 = `box_rect`, `scale_factor`,
   `game_offset/game_size`, 불씨 페이로드, `quality_scale`, 포락·이벤트. 조각은 `EmberPresentationTextureCache` 를 그대로 재사용한다
   (새 베이크 조각 신설 금지 — 새로 만들면 부트 소유자 2곳 등록이 따라온다, GRT-063).
2. 호출 자리는 `scoreboard_top_mini_renderer.draw` 의 `box_rect` 계산 직후, 정상/듀스 렌더러 **앞**(아래 겹).
   듀스 경로에서도 같이 그린다(불씨 모드에서 듀스 분기는 안 타지만 폴백 경로가 있다).
3. 배선은 **`stakes` 확장**으로 한다. `draw_top_mini` 12번째 인자 신설 금지 — 호스트 `render_to` 의 `_draw_args.size() != 11` 계약과
   리테인드 위임이 같이 깨진다.
   - `stage1_top_mini_scoreboard_scene_drawer._build_stakes` 에 `ember_row` 키 추가:
     `{rules_active, player_current, player_max, boss_current, boss_max, envelope, event, final}`.
     포락·이벤트는 `EmberRoundPresentation` 의 static 상태에서 읽는다(그 파일이 계속 상태 머신 소유자다).
   - `_build_top_mini_state_key` 에 `player_max`·`boss_max`·`rules_active`·축약 여부를 넣는다.
     **키 누락 = 조용한 스테일 픽셀**(GRT-020). 포락은 키에 넣지 말고 아래 animated 플래그로 처리한다.
   - `scoreboard_renderer.draw_top_mini` 의 `animated` 인자를 `sparkle_timer > 0.0 or is_deuce or ember_animating` 으로 확장한다.
4. `ember_round_presentation.gd` 는 상태 머신 + 배너만 남긴다. `_draw_side` 와 중앙 높이 상수(`ROW_CENTER_Y_RATIO`,
   `ROW_MARGIN_X`)를 걷어내고, 포락·이벤트·표시 숫자를 static 질의로 노출한다.
   **이름·인자를 그대로 지켜야 하는 계약**: `is_final_extinguish_active()`(인자 0, 배치 1 이 `has_method` 게이트로 최대 900ms 대기, GRT-048),
   `get_display_counts()`, `get_last_draw_count()`, `clear(now_msec)`(GRT-062 정리 훅), `prewarm_banner_chrome()`.
   수집이 서브 대기 게이트 **앞** 이라는 순서도 그대로다(0 도달은 서브 대기 창에 안 들어간다, GRT-031).
5. **예산 씰 락스텝**(GRT-043). 이 배치는 "연출 창에만 뜨던 프리미엄 절차 드로우" 를 상시로 승격한다 — 그 트랩의 교과서 사례다.
   기존 `ember_round_presentation_smoke` 의 "비활성 draw 0" 단언을 그대로 두면 RED 이고, 그냥 지우면 회귀 감시가 사라진다. 다음으로 개정한다.
   - 정지 상태: 상태 키가 그대로면 `redraw_request_count` 가 **안 는다**(호스트 1회 발행). 이게 새 상한이다.
   - 연출 창: draw <= 30 유지. 축약 구간(최대치 12)에서도 <= 30 인지 별도 단언.
   - 역방향: 상태 키에서 `player_max` 를 빼면 최대치만 바뀐 프레임이 스테일로 남아 RED.
   - 역방향: `animated` 확장을 되돌리면 차감 연출이 한 프레임에 멈춰 RED.
6. 씰 추가·개정: `ember_round_presentation_smoke`(위 5), `ember_top_mini_row_smoke` 신설 — 규칙 없음 → draw 0, 상시 표시 켜짐/꺼짐 칸 수,
   축약 경계(10/11/12), 숫자 표기 전환, `game_offset.y < 20` 조기 반환, `NODE_MODAL` 호스트 숨김, LOD 축소, 게임플레이 RNG 스냅샷 불변.
   CI/pre-push 등재(락스텝 대조).
7. 캡처(Vulkan, 760x750 및 2020x1246): 정지 상태 7/7 대 3, 차감 중간 프레임, 0 도달 정지, 축약 구간(최대치 12), 마지막 불씨 배너 동시 표시,
   좁은 창비에서 위 여백이 얇아진 경우. `content_scale` 축소로 before/after 가 같아지는 공허 GREEN 을 피할 것.

## 범위 밖

판정·차감·회복·상점·카드·보상(배치 1), LED 스코어보드 재디자인, 지도 상단 표시·노드 배지(배치 2 자리 그대로), 정산 요약, 새 효과음, 새 베이크 조각.

## 보고

단계별 draw 수 표, 정지 상태 `redraw_request_count` 영수증, 씰 정/역 라인, 캡처, 브랜치 tip SHA·접촉 경로,
배치 1 훅 계약(`is_final_extinguish_active`) 준수 여부.

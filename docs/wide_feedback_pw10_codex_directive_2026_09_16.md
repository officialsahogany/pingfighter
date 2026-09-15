# PW-10 — 전 층 와이드 실플레이 7차 피드백: 상단 띠·수호령 경계·보스 카드 타격 (Codex 지시문, 2026-09-16)

기준선: 본 트리 `c7f8829f5` 이후 최신 HEAD(PW-9 전 층 착지 완료). 사용자 실플레이 7차(서브 모니터, 16:9 가 아닌 창 ≈1594x996)
피드백 3건을 **배치 3개 병렬**로 처리한다. 배치마다 지정 트리·브랜치를 쓰고 커밋해 SHA 를 보고하라.
**본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 착지는 관제탑.** 스파스/유령 더티 규칙은 PW-9 와 같다
(`read-tree -u`·`checkout`·`sparse-checkout reapply` 금지, ` M godot/assets/**` 커밋 제외).

| 배치 | 내용 | 트리 | 브랜치 |
| --- | --- | --- | --- |
| A | 상단 불씨 HUD 바: 창 상단 밀착·전폭(전 국면)·세로 레터박스 띠 | `C:/codex_gate_trees/mt_d_8b29f013_20260910` | `codex/top-bar-band-pw10-20260916` |
| B | 수호령(링펫 동행) 이동 범위 = 기력구슬/활주구슬 앞 경계 | `C:/codex_gate_trees/m6_highlight_20260911` | `codex/companion-orb-bounds-pw10-20260916` |
| C | 보스 스킬카드 3장째부터 타격 판정 없음(2·5·6·7층 카드 collider) | `C:/codex_gate_trees/frame_cost_p1_20260911` | `codex/boss-card-collider-pw10-20260916` |

---

## A. 상단 불씨 HUD 바 (피드백 1 + 추가 2건)
사용자 원문: "작은 창(서브 모니터)에서 상단 가로형 불씨 HUD 바 윗쪽에 공간이 비어 있음. 노드 경로 선택 공 발사·노드 지도 이동에서도
같음. NPC 대화 장면에서는 바가 위에 붙어 있는 대신 우측 끝까지 연결되지 않음."
- 원인(관제탑 실측): `hud/ember_top_bar_chrome.build_layout` 이 와이드(풀블리드)면 `board.position.y = offset.y`(전장 위 = 세로 레터박스 띠 아래)
  에 두어 창이 16:9 보다 세로로 길면 `game_offset.y`(≈51px) 만큼 검은 띠가 남는다. 비와이드(NODE_MODAL 등 760 국면)는 760 기하로
  좌우 플라크·보드를 두어 와이드 창의 오른쪽이 비는 채로 끝난다.
- 계약: **모든 국면(COMBAT·ROUTE_AIM·MAP_OVERLAY/지도·NODE_MODAL·상점/샘터 등 탑 화면)에서 바의 위쪽 = 창 y 0, 바의 가로 = 창 전폭**.
  기하는 게임플레이 폭이 아니라 창(view) 크기로 만든다(보드는 창 가로 중앙, 좌우 플라크·연장 띠는 창 끝까지). 바 높이는 현행
  `41·view.x/gameplay_width` 규칙을 창 폭 기준으로 통일(760 국면과 와이드 국면 높이 동일).
- 세로 레터박스 띠(창이 16:9 보다 길 때): 상단 띠는 바가 채운다. 바가 띠보다 두꺼우면 전장 위를 그만큼 덮는다(현행 y 0..59 와 같은
  겹침 관계). 하단 띠는 **바닥 미러 연장(시각만, `wide_floor_extension` 세로 판)** 으로 채운다 — 관제탑 가정, 공 벽·플레이어 열은 무변.
- 소비자 동기: 재화 툴팁 히트 사각(`ember_top_bar_currency_tooltip`)·지도/정보 힌트(`ember_top_bar_map_hint`/`info_hint`)·
  스코어보드 mini(`scoreboard_top_mini_renderer`)·`boss_card_top_limit`(카드 트레이 상한 = 바 아래)·보스 상단 회피(y≥49 는 유지)·
  `pandora_casket_chrome_drawer`·NPC 대화 크롬(v2 족자)·PW-2 상단 띠 기하 JSON(`top_bar.regions`).
- 씰: `ember_top_bar_band_smoke`(창 1594x996·1920x1080·2560x1600·760x750 × 국면 4: 바 y 0·바 오른쪽 끝 = view.x·전장 겹침 계약),
  기존 `ember_top_bar_*`·`top_bar_*` 씰 개정, 반증 2(와이드 y=offset.y 복원 → RED, 760 기하 복원 → RED). Vulkan 캡처: 1594x996 전투/
  ROUTE_AIM/지도/NPC 대화 4장 + 1920x1080 전투 1장(무변 확인). 모바일 760x750 무변(픽셀).

## B. 수호령 이동 범위 (피드백 2)
사용자 원문: "수호령이 좌측 기력구슬·우측 활주구슬을 넘어서 이동해 갇힘. 기력구슬 앞까지를 경계로 이동 범위를 제한."
- 소유: `lingpet/lingpet_companion_motion_state.gd` `patrol_min_x/patrol_max_x`(lane `min_x/max_x`, 기본 `COMPANION_PATROL_EDGE_MARGIN`
  ~ `_field_width − margin`), lane 을 만드는 `lingpet_egg_runtime`, 자유 비행 마진(`FREE_FLIGHT_MARGIN_X`)은 비행형 예외 유지 여부 보고.
- 계약(풀블리드만): 지상 동행의 이동/배회/복귀 목표 x 범위 = `[기력구슬 현(플레이어 열 밴드) 오른쪽 끝 + 동행 반폭, 활주구슬 현 왼쪽 끝 − 동행 반폭]`.
  `hud_rope_context` 가 플레이어에게 게시하는 `player_rope_left/right`(패들 가장자리 기준 현)와 같은 원천(`stage1_pillar_ui_layout.get_field_anchors`
  + `hud_rope_bounce_resolver.horizontal_span`)을 쓰고 상수 중복 금지. 이미 경계 밖에 있으면 다음 프레임에 안쪽으로 밀어 넣는다(갇힘 해제).
  클릭 반응·스킬 발사 위치·목표 선택(`_pick_*`, 거리 롤)도 같은 범위로 클램프. 760 은 무변(현행 마진).
- 씰: `lingpet_companion_orb_bounds_smoke`(1334: 배회 1200틱 x 범위 안·경계 밖 시작 → 복귀·목표 클램프, 760 무변, 반증 1: 클램프 제거 → RED).
  Vulkan 캡처 1(동행이 활주구슬 앞에서 멈춘 장면).

## C. 보스 스킬카드 타격 판정 (피드백 3)
사용자 원문: "보스 스킬카드가 2장까지는 정상 타격 판정, 3장부터는 타격 판정이 안 됨"(2층 악어장군 트레이 5칸에서 관측).
- 원인(관제탑 실측, 확정은 배치가): `stage1_pillar_hud_scene_drawer.build_hud_obstacle_cards` 가 1·3·4층만 카드 rect 를 게시하고
  (`stage not in [1, 3, 4] → {}`), `battle_hud_obstacle_context` 도 3·4층만 층별 drawer 를 고른다. 2·5·6·7층은 카드 rect 가 없어
  `battle_hud_obstacle_layout` 이 `anchors.boss_card_rect`(기본 크기 트레이) 로 만든 `boss_tray_cap` 만 남고, 그 기본 트레이가 앞 2칸
  높이만 덮어 3장째부터 공이 지나간다. 캐시 키 `sources` 에도 2·5·6·7층 렌더러가 없어 카드 수가 바뀌어도 장애물 목록이 갱신되지 않을 수 있다.
- 계약: **2·5·6·7층 카드 레일도 1·3·4층과 같은 계약**으로 게시한다 — 표시 rect = 충돌 rect(`build_card_layout`·`hud_obstacle_rects`),
  카드 수 1~5 전부, 트레이 캡은 실제 트레이 크기, 캐시 키에 층별 렌더러/상태 포함(카드 획득·셔플·각성 4장 전환 시 무효화). 페이로드는
  PW-3 계약(플레이어가 친 공만 맞은 카드 쿨 초기화, 보스 공/잠긴 카드 거부, 디바운스 0.5s) 을 층별 쿨다운 owner 에 연결.
  6층 테트리서 4장·7층 아카무 각성 4장·5층 홍련(단홍·묵현은 WIP 레인 착지 후) 포함. 2층 청린귀/지굴왕/아라크네 변형 3종.
- 씰: `boss_card_collider_all_stages_smoke`(층 2·5·6·7 × 변형: 카드 N 장 게시 == 표시 N 장, 3~5장째 rect 에 공을 쏘면 `hud_obstacle`
  `boss_card_i` 이벤트 + 해당 카드 쿨 초기화, 캡이 트레이 전체), 1·3·4층 기존 씰 무변, 반증 1(2층 게시 제거 → RED). Vulkan 캡처 1
  (2층 카드 5장 트레이에 공 히트 펄스).

## 공통 게이트
focused 스모크·반증·`run_headless_load_check.ps1`·`run_warning_scan.ps1 -Paths`·`git diff --check`·CI/pre-push 락스텝
(`verify_focused_smoke_inventory.ps1`)·Vulkan 캡처. 별건 기준선 RED 는 분리 기록. 보고: SHA·씰·반증·캡처·가정·미실행 범위.

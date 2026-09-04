# 지시문 FB2-9 — 층 진입 구역 타이틀("홍진 어귀" 등)이 실플레이에서 안 뜨는 결함 (Codex)

발행: 관제탑 2026-09-05. 사용자 보고: "층을 올라갈 때마다 해당 층의 공간에 진입함을 알리는
메시지가 설계돼 있었는데 실제로 구현이 안 됐다". 격리 워크트리 신규
`codex/fb2-9-floor-entry-title-20260905`. **금지**: 본 트리 편집·통합·푸시. 완전 체크아웃 + 임포트 캐시 씨딩.

## 관제탑 확인 — "미구현"이 아니라 "있는데 안 보임"

- 제목 카탈로그는 12층 전부 있다: `tower_ascent_floor_title_catalog.gd`(1 홍진 어귀 · 2 봉인된 용소 ·
  3 환몽인형각 · 4 소림사 · 5 홍련각 · 6 만상기관 · 7 명부 그늘길 · 8 흑뢰 미궁 · 9 무너진 신전 ·
  10 선계 초문 · 11 사천왕 운교 · 12 천당의 신로).
- 그리기도 있다: `tower_ascent_flow_renderer.gd:2089 _draw_floor_reveal_title`(피드백2 9항, 디아블로식
  구역 타이틀, `N층` 라벨 + 제목, 걷힘 progress 에서 알파 파생 `title_alpha`: 빠른 페이드인·홀드·
  완료 전 페이드아웃). 호출은 `:1773~1783`(구름 레이어 위, 1층은 `run_intro_title_visual`).
- 상태 기계: `tower_ascent_floor_reveal_state.gd` — `begin_if_needed`(상위 층 노드 **선택 시** 대기,
  `flow_map_progress.gd:879`) → `begin_visible_animation`(지도 전환 중 `map_visible` 이 되면,
  `flow_map_overlay_runtime.gd:318`) → 2.0초(`TEMP_MAP_FLOOR_REVEAL_SEC`) → `_complete_pending_floor_reveal`.
- 씰 `tower_map_floor_reveal_cloud_contract_smoke` 는 픽스처로 "선택 → 지도 가시 → 2초 → 완료"를
  통과시킨다. **그런데 실플레이에서는 안 보인다** — 씰이 생산 경로를 관통하지 않는 GRT-053 계열.

## 관제탑이 찾은 취소 지점 (여기서 죽을 가능성)

1. `flow_map_overlay_runtime.gd:311~316`: 대기 중인데 `begin_visible_animation` 전에 전환이 끝나면
   "Defensive only" `cancel()`. 전환 페이드가 `map_visible` 을 한 번도 true 로 만들지 않으면(출발 페이드가
   먼저 검게 덮는 경우) 타이틀 없이 취소된다. `transition_fade_state.gd:100~110` 의 `map_visible=false`
   조건을 실 전환 종류별로 대조하라.
2. `flow_node_progress.gd:369 _open_node_modal()`: 노드 모달이 열리면 무조건 `cancel()`. 선택 직후
   모달(상점·수련장·모닥불·이벤트)이 바로 열리면 리빌은 시작도 못 한다.
3. `flow_ending_progress.gd:359 _complete_map_transition()`: 전환 완료 시 `cancel()`.
4. `flow_state.gd:434 _reset_runtime_state`, `ending_progress.gd:330`(전투 진입/런 종료) 의 `cancel()`.
5. **보스 클리어 → 상층 진입 경로**: `flow_ending_progress.gd:523` 도 `begin_if_needed` 를 부른다. 그런데
   `begin_visible_animation`/`update` 는 `flow_map_overlay_runtime._update_map_transition_with_floor_reveal`
   에서만 돈다. 전투 후 지도 복귀 전환(`transition_fade_state`: battle_fade_out → map_fade_in(`map_visible`
   true) → zoom → travel → arrive_vanish → map_fade_out)을 **어느 코드가 운전하는지** 확인하라. 오버레이
   런타임이 아닌 경로가 운전하면 리빌은 대기만 하다 `_complete_map_transition` 의 `cancel()` 로 죽는다.
   또 `_run_state.reveal_floor` 가 선택보다 먼저 갱신되면 `target_floor <= revealed_floor` 라 대기 자체가 안 걸린다.

**먼저 실플레이로 재현하라.** 1층 보스 클리어 → 2층 노드 선택 → (전투/모달) → 지도 복귀 순서에서
`_floor_reveal_state` 의 pending/visible/elapsed 를 프레임별 로그로 남겨 **어느 호출이 어느 프레임에
죽였는지** 특정한 뒤 고쳐라. 추정으로 고치지 마라.

## 설계 목표 (사용자 의도)

"층을 올라갈 때마다 그 층의 공간에 **진입했음을** 알린다." 즉 새 층의 지도가 **처음 보이는 순간**
(구름 걷힘)에 제목이 떠야 한다. 현행 코드의 의도와 같다. 필요하면 타이밍을 **선택 시점**이 아니라
**새 층 지도가 처음 표시되는 시점**으로 옮겨라(어느 쪽이 실플레이에서 실제로 보이는지 캡처로 판단).
2.0초 홀드, 클릭 스킵과 함께 사라짐, 게임플레이 상태 무관(표시 전용) 은 유지.

## 지시

1. 재현·원인 특정 보고(위 취소 지점 중 무엇인지, 프레임 로그).
2. 수리: 타이틀이 새 층 첫 표시에서 반드시 뜨고, 스킵 외에는 2.0초를 채운다. 모달 즉시 오픈 경로는
   모달 위가 아니라 **모달 전에** 타이틀을 보여 주거나, 모달 닫힘 뒤 지도 복귀 때 보여 준다(설계 판단을
   보고에 적어라).
3. **생산 경로 씰**: 픽스처가 아니라 실제 flow 운전(선택 → 전환 → 노드 → 복귀)을 관통해 타이틀 알파가
   0 을 넘는 프레임이 존재함을 단언. 역방향: `_open_node_modal` 의 cancel 을 되살리면 RED(또는 특정한
   원인 호출을 되돌리면 RED).
4. 7로케일: 제목 12개가 localization 을 타는지 확인(한국어 정본, 엠대시 금지).
5. 게이트 표준 전체 + 실창 캡처 2장(2층 진입 타이틀·상위 층 하나).

## 범위 밖
제목 미술 고도화(먹붓 리빌·발광). 이건 배선이 살아난 뒤 Claude 레인 별도 배치로 한다.

## 보고
원인 프레임 로그, 수정 diff 요지, 씰 라인(정/역), 캡처 2장, 타이밍 설계 판단.

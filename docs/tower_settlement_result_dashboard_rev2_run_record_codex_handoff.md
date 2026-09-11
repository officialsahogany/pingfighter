# 지시문 — 등정 종료 대시보드 rev2: 기록 셀을 "이번 런" 기준으로 + 쓰러뜨린 보스 노드 아이콘 + 호버 툴팁

발행: 2026-09-12 관제탑. 기준선: `53e897f6c` 이후 최신 HEAD. **격리 브랜치에서
작업하고 커밋해 SHA 를 보고한다. 본 트리 편집·통합·푸시 금지. 착지는 관제탑.**
기존 트리 `E:/codex_tmp/tower_settlement_dashboard_v2_20260912` 재사용 가능
(HEAD 로 갱신 후 새 브랜치).

사용자 실플레이 지적(2026-09-12, 3층 패배 화면) 3건. 런 통계·저장 구조는
그대로 두고 **기록 셀의 의미와 표시**만 바꾼다.

## R1. 기록 셀은 이번 런 기준 (사용자 지적 1)

- 현재: 영구 기록 `highest_floor`(7층)를 표시. 사용자 요구: **이번 런에서
  도달한 층**을 표시. 3층에서 패배했으면 `3층`.
- 값 원천: 정산 `_state.floor`(= `begin_run_settlement(floor)` 인자,
  패배 층/클리어 층/진엔딩 12층). 뷰모델 `best_record` 를 `run_record` 로
  재정의: `{"floor": <이번 런 층>, "text": "3층", "defeated": [...], "new_best":
  bool, "all_time_floor": int, "all_time_text": String}`. 기존 `best_record`
  키는 호환을 위해 남기되 렌더러는 더 이상 그리지 않는다.
- 라벨: `이번 등정 기록`(신규 키 `run_record`, 7개 로케일). "최고기록" 문구는
  영구 기록 보조줄에만 남는다.
- 보조줄(작게, MUTED 12px, 값 아래): 이번 층이 영구 최고를 **갱신/동률**이면
  적갈색 배지 `신기록`(키 `new_record`), 아니면 `역대 최고 {floor}층`(키
  `all_time_best_format`, 보스명이 있으면 `역대 최고 7층 ~ 아카무 리고`).
  영구 기록 저장(`record_floor_reached`)은 이미 정산 개방 전에 일어나므로,
  "갱신" 판정은 개방 전 스냅샷과 비교하거나 `floor >= 개방 전 highest_floor`
  로 계산한다(개방 후 스냅샷은 항상 >= 라 판정 불가 — 씰로 반증).
  ★관제탑 판단으로 넣는 보조줄이다. 사용자가 원치 않으면 한 줄 삭제로
  꺼질 수 있게 렌더러에서 한 분기로 격리.

## R2. 쓰러뜨린 보스를 노드 아이콘으로 나열 (사용자 지적 2)

- 원천: flow `_completed_nodes` 중 `resolution_kind == "combat_victory"` 항목의
  `node_id` → `_get_node(node_id)`(map_progress :1080) → `floor` /
  `tower_ascent_boss_registry.resolve_battle_encounter_for_node(node)`
  (`display_name`, `boss_id`) / `resolve_boss_icon_id_for_node(node)` →
  `tower_ascent_map_iconography.BOSS_ICON_PATH_FORMAT`. 4천왕 연전(10~12층)은
  `_gauntlet_state` 시퀀스에서 `encounter_index` 앞의 상대(및 완료 시 전부)를
  같은 형태로 추가. 스크립트 이벤트 전투 승리는 아이콘이 해석될 때만 포함
  (빈 소켓 금지). 우회로 건너뛴 선택 보스는 제외.
- 정산 개방 시 `lost_build["defeated"]` 에 `[{"floor", "boss_id",
  "display_name", "icon_id"}]` 를 층 오름차순으로 저장(문자열/정수만) →
  `PHASE_RUN_SETTLEMENT` 복원에서도 동일 표시. `defeated_names` 대신 층별
  이름은 현재 로케일로 뷰모델 조립 시 재해석(rev1 `_boss_presentation` 재사용).
- 표시: 기록 셀 하단에 아이콘 행. 옥테 소켓 38px, 간격 6px, 한 행 7개,
  최대 2행(14개) 초과분 `+N` 배지. 0개면 행 자체 생략(빈 소켓 금지). 아이콘은
  rev1 부트 프리웜의 `boss:<icon_id>` 텍스처 재사용(추가 로드 0).
- 산수 장식은 아이콘 행과 겹치므로 셀 상단 절반으로 한정하거나 α 0.32 로
  낮춘다. 값 텍스트·보조줄·아이콘 행이 서로 겹치지 않음을 씰로 단언.
- 레이아웃은 기존 `build_layout` 한 곳에서 파생(`run_record_icon_%d`,
  `run_record_badge`, `run_record_sub`). 히트테스트는 같은 rect.

## R3. 노드 아이콘 호버 툴팁 (사용자 지적 3)

- 마우스가 아이콘 rect 위에 있으면 `{floor}층 - {name}` 툴팁(키
  `record_tooltip_format`, 예 `1층 - 달지`, `2층 - 연묘`). 하이픈은 일반
  `-`(엠대시 금지).
- 입력 경로: 기존 `handle_settlement_pointer` 의 `_pointer`(플레이필드 좌표,
  `battle_scene_input_controller` 가 변환해 전달) 재사용. 정산 중 매 프레임
  리드로우가 이미 돌므로 별도 갱신 요청 불필요. 터치는 눌린 동안만.
- 툴팁 표현: 공용 툴팁 드로어가 있으면 재사용(`character_info_overlay_tooltip_presenter.gd`
  등 검토), 없으면 부트에서 구운 한지 판 조각(모서리 페이드, 금선 1px) 위
  먹색 14px 텍스트. 평면 사각 금지(GRT-057/UI-008). 커서 우상단 12px 오프셋,
  패널 밖으로 나가면 반대편으로 뒤집기. 정적 LOD 에서도 표시(텍스트만이라 비용
  없음).
- 호버된 아이콘은 소켓 안쪽 밝기 리프트(α +0.15) 로만 표시(테두리 상자 금지).

## 검증

- `tests/tower_ascent_run_settlement_smoke.gd`: 3층 패배 픽스처 →
  `run_record.floor == 3`, `defeated` 가 1·2층 승리만(우회 보스·미완 노드
  제외), 연전 픽스처(11층 패배 → 10층 상대 포함), 이벤트 전투 아이콘 미해석
  시 제외, 신기록/역대 최고 분기 양쪽, 복원 후 동일.
- `tests/tower_ascent_settlement_renderer_smoke.gd`: 아이콘 rect 셀 내부·비겹침,
  14개 넘침 배지, 호버 시 툴팁 receipt(문구 `1층 - 달지`, rect 가 패널 내부)
  및 비호버 시 없음, 뒤집기 레그, 추가 텍스처 로드 0.
- `tools/tower_ascent_phase_d_visual_qa.gd`: 04(3층 패배, 2보스)·06(진엔딩,
  12개 아이콘)·07(0개)·호버 상태 1장 추가 캡처.
- 표준 게이트 + 7개 로케일 신규 키 4개(`run_record`, `new_record`,
  `all_time_best_format`, `record_tooltip_format`) 완전성.
- 보고: 수정 파일, 캡처 경로, 보조줄 유무 판단 근거, 남은 리스크.

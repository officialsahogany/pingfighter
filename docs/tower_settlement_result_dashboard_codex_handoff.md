# 지시문 — 「등정 종료」 결과 화면을 런 통계 대시보드로 리디자인 (파트 A 런타임 통계 + 파트 B UI)

발행: 2026-09-12 관제탑. 기준선: `8d93c0ea0` 이후 최신 HEAD(브랜치
`fix/plaza-lingpet-egg-full-roster-test`). **격리 브랜치에서 작업하고 커밋해
SHA 를 보고한다. 본 트리 `D:/main/bosspong` 편집·통합·푸시 금지. 착지는
관제탑.** 그림 정본: `D:\tmp\fb25_ref\image_a_current.png`(현재 화면),
`D:\tmp\fb25_ref\image_b_reference.png`(목표 레퍼런스). 파일이 없으면 §7 의
서술 사양이 정본이며, 픽셀 대조 항목만 "레퍼런스 부재" 로 보고한다.

사용자 원문 요구는 §0 요약 그대로이고, 본 문서는 그 요구를 현재 코드
구조에 맞춘 **계약**이다. 사양과 레퍼런스 그림이 어긋나면 본문이 우선한다.

## 0. 요구 요약 (사용자 원문)

- 중앙 「등정 종료」 패널만 바꾼다. 상단 미니 점수판, 좌측 세로 아이콘 HUD,
  좌하 원형 HUD, 우상 보라 오브, 우하 붉은 오브, 배경 월드, 전체 UI 톤은
  건드리지 않는다.
- 단순 텍스트 박스 → 한눈에 보는 결과/통계 대시보드. 한지·양피지 지면,
  금색+적갈색 테두리, 무협 고전 문양. 현대식 카드 UI 느낌 금지. 아이콘 적극
  활용, 숫자는 KPI 처럼 굵고 크게, 제목/카테고리/값 위계 명확.
- 표시 필수: 총 획득 금화 / 총 획득 무혼 / 총 획득 무공(아이콘 나열) /
  공 타격 횟수 / 사용한 아이템(실사용만, 횟수) / 최고기록(N층 ~ 보스명) /
  사용한 초식 횟수(0회 숨김).
- 샘플 숫자 하드코딩 금지. 실제 런타임 통계 연결. 기존 통계는 재사용, 없는
  것만 최소 추가. 새 전역 싱글톤 금지, 기존 run/session 구조에 통합.
- 이번 런 통계 = run scope(새 등정 시작 시 초기화). 최고기록 = 영구 save.
- 확인 버튼 최하단 중앙, 기존 종료 확인 동작 유지. 과하지 않은 등장 연출
  허용(입력을 막거나 데이터 표시를 늦추면 안 됨).
- 하나의 거대한 스크립트에 몰아넣지 말 것. 기존 전투/종료 로직 비파괴.

## 1. 조사 결과 (관제탑 실측, HEAD 기준 라인)

| 관심사 | 소유자 | 근거 |
|---|---|---|
| 등정 종료 모달 상태/뷰모델 | `godot/scripts/tower_ascent/tower_ascent_settlement_state.gd` | `open()` :32, `build_view_model()` :107, `build_lost_build_summary()` :134, `build_persistent_income()` :174 |
| 모달 개방·확인 | `godot/scripts/tower_ascent/tower_ascent_flow_ending_progress.gd` | `resolve_defeat_scoped()` :23 → `begin_run_settlement()` :306(패배 :56, 표준클리어 :511, 진엔딩 :294), `_confirm_run_settlement()` :520 |
| 모달 드로우 | `godot/scripts/tower_ascent/tower_ascent_flow_renderer.gd` | 디스패치 :683, `_draw_run_settlement()` :9006, `_draw_settlement_section()` :9038, 부트 프리웜 스텝 `prewarm_boot_assets_step()` :320(현재 11단계, :360) |
| 확인 입력 | `godot/scripts/tower_ascent/tower_ascent_flow_runtime.gd` :382 (`_is_confirm_event` = Enter/KP_Enter/Space/좌클릭/터치, `tower_ascent_flow_state.gd` :887) |
| 문구 7개 로케일 | `godot/scripts/tower_ascent/tower_ascent_settlement_localization.gd` |
| 런 경제(잔액) | `godot/scripts/tower_ascent/tower_ascent_run_state.gd` — `apply_reward_bundle()` :261 이 **모든** 금화/무혼 획득의 단일 깔때기(직접 호출 `collect_gold/collect_muhon` economy_progress :55/:74, `node_resolution_transaction` :62, `apply_economy_transaction` :302 의 rewards). `export_economy()` :215 / `_import_economy()` :387 |
| 영구 기록 | `godot/scripts/tower_ascent/tower_ascent_record_store.gd` — `user://tower_ascent_records.cfg`, `record_floor_reached()` :104, `_apply_event()` :179, `get_snapshot()` :138. **보스명 필드 없음** |
| 런 스냅샷 | `tower_ascent_flow_snapshot_progress.gd` export :577~ / restore :154~, 코덱 `tower_ascent_run_save_codec.gd` `validate_snapshot()` :155 — `_fields_match(snapshot, SNAPSHOT_TYPES)` 는 **non-exact** 라 추가 최상위 키 허용. 전투 중 체크포인트는 `tower_combat_checkpoint_gate.gd:_capture_live()` :200 에서 `flow.export_snapshot(false)` 를 통째로 싣는다(득점 경계마다) |
| 빌드 상태 | `tower_ascent_flow_state.gd` `_build_state` :197(`mugong` 키는 어디서도 채워지지 않음 → 현재 "무공 N종" 줄이 안 뜨는 이유). 퍽 레벨은 `_capture_runtime_perk_build_state()` economy_progress :1755 → `_build_state["runtime_perk_snapshot"].runtime_skill_levels` |
| 공 타격 | `godot/scripts/ball/ball_intensity.gd` `register_contact(actor, side)` :58 — 플레이어 접촉 전부가 `side == "player"` 로 통과(`register_hit("player")` 래퍼 포함). `reset()` :37 은 라운드마다 호출(`ball_round_effect_cleanup.gd:29`) |
| 아이템 사용 | `godot/scripts/items/active_item_runtime_use_facade.gd` `apply_item_effect()` :81 — 수동 슬롯 사용·스마트폰 자동사용 모두 여기로 수렴(`active_item_runtime.gd:_apply_item_effect` :875). 라운드 종료 투척 복구 `restore_pending_throw_item_on_round_end()` :53 |
| 초식 사용 | `godot/scripts/characters/smasher_skill_state.gd` `trigger_cooldown()` :21 — viper/commando/blacksmith `*_skill_state.gd` 가 전부 이 클래스를 extends. 시전마다 정확히 1회 호출(래퍼 `_trigger_cooldown` 경유). 옵티머스는 skill_state 없음(에너지형) |
| 퍽 아이콘 | `godot/scripts/hud/runtime_perk_icon_renderer.gd` `draw_icon(canvas, skill_id, rect, alpha, active)` :439, `draw_icon_circular` :19, `has_icon` :469 |
| 초식 아이콘 | 전투 텍스처 `smasher/viper/commando_skill_icon_textures[skill_name]`(`battle_scene_state.gd:176`, `battle_resources.gd:_load_skill_icon_map` :1350). blacksmith/optimus 는 키 "" |
| 아이템 아이콘/이름 | `godot/scripts/hud/active_item_hud_visuals.gd` `get_icon_texture(item_data)` :47, `active_item_catalog.gd get_display_name` |
| 보스명 해석 | `tower_ascent_boss_registry.gd` `resolve_battle_encounter_for_node(node)` :306 / `tower_combat_checkpoint.gd resolve_encounter(live)` :62 (이벤트 조우·연전·대역 모두 처리, `display_name`) |
| 전투 모듈 → 타워 접근 관례 | `registry.get_cached_instance("tower_ascent_flow_owner")` 캐시 피크 후 `has_method` 게이트 호출(`runtime_perk_gold_award_flow.gd` :230, `runtime_perk_starpoint_collection_flow.gd` :149). 콜드 인스턴스화 금지(GRT-003/042) |
| Control 기반 타워 모달 선례 | `tower_ascent/tower_combat_save_overlay.gd`(760x750 clip host, z 4096, NanumSquareB, 통합 버튼 드로어) |
| 기존 캡처 도구 | `godot/tools/tower_ascent_phase_d_visual_qa.gd` :109 (03_clear/04_defeat/06_true_ending settlement) |
| 기존 씰 | `tests/tower_ascent_run_settlement_smoke.gd`, `tests/tower_ascent_record_store_smoke.gd`, `tests/tower_ascent_run_end_discard_smoke.gd`(포커스 CI 미등재, 나이틀리) |

## 2. 파트 A — 런 통계 배선 (데이터 계약)

### A1. 획득 총량은 경제 소유자에 둔다

`tower_ascent_run_state.gd`:

- `_gold_gained_total`, `_muhon_gained_total` 추가. `apply_reward_bundle()`
  에서 `applied.gold/muhon` 만큼 누적(잔액과 별개, 소비해도 줄지 않음).
- `export_economy()` 에 `gold_gained_total`, `muhon_gained_total` 키 추가,
  `_import_economy()` 에서 `maxi(0, int(...))` 로 복원(구 스냅샷은 0). 스키마
  버전 상향 불필요(키 추가·기본값). `reset()` 에서 0.
- 게터 `get_gold_gained_total()`, `get_muhon_gained_total()`.

### A2. 이벤트형 통계는 flow 가 소유하는 작은 상태 모듈로

새 파일 `godot/scripts/tower_ascent/tower_ascent_run_stats.gd`(RefCounted,
`tower_ascent_settlement_state.gd` 와 같은 결). 필드:

```
player_ball_hits: int
active_item_uses: Dictionary   # item_id(String) -> count(int)
chosik_uses: Dictionary        # skill_name(String) -> count(int)
```

API: `reset()`, `record_ball_hit()`, `record_item_use(item_id)`,
`refund_item_use(item_id)`(0 미만 금지), `record_chosik_use(skill_name)`,
`export_state()`, `restore_state(value) -> bool`(타입 검증·정수 클램프),
`build_summary()`(정렬된 배열 형태, §3 참조).

flow 통합(`tower_ascent_flow_state.gd` 에 `_run_stats` 인스턴스):

- `_reset_runtime_state()` 에서 `_run_stats.reset()` (`_build_state` 리셋과
  같은 자리). 새 런 시작 = 0 을 씰로 단언(두 번째 런 픽스처).
- `export_snapshot()` 에 `"run_stats": _run_stats.export_state()`,
  `restore_snapshot()` 에서 `restore_state(snapshot.get("run_stats", {}))`.
  코덱 `SNAPSHOT_TYPES` 는 손대지 않는다(non-exact). `_safe_value` 예산
  내(문자열 키 수십 개 수준).
- 전투 중 체크포인트: `_capture_live()` 가 flow 스냅샷을 싣으므로 마지막
  득점 경계까지의 통계가 자동 보존된다. 그 이후 타격분 유실은 허용, 보고에
  명시.

### A3. 생산자 훅 (핫패스 규율)

flow owner(`tower_ascent_flow_owner.gd` 계열 어느 층이든 `collect_gold` 와
같은 층)에 공개 메서드 3개: `record_player_ball_hit()`,
`record_active_item_use(item_id: String)`, `record_chosik_use(skill_name:
String)`. 공통 규칙: `not _run_state.has_started()` 면 no-op 반환(비타워
전투·광장 리그에서 조용히 무시), 값은 즉시 갱신하되 **자동저장 요청은
하지 않는다**(체크포인트가 득점 경계에서 실어 간다).

| 생산자 | 훅 위치 | 규칙 |
|---|---|---|
| 공 타격 | `ball_intensity.register_contact()` `side == "player"` 분기 | 핫패스에서 registry 조회 금지. 리스너 `Callable` 을 `ball_intensity.set_player_contact_listener(cb)` 로 두고 타워 flow 가 전투 준비 경계(엠버 `begin_battle` 을 부르는 자리, economy_progress :43)에서 바인딩한다. `reset()` 이 리스너를 지우지 않게. 비타워면 바인딩 자체를 안 한다 |
| 아이템 사용 | `active_item_runtime_use_facade.apply_item_effect()` 성공 반환 직후 | `_get_item_identity(item_data)` 로 id. 접근은 기존 관례(`get_cached_instance("tower_ascent_flow_owner")` + `has_method`). 라운드 종료 투척 복구(`restore_pending_throw_item_on_round_end`)로 슬롯에 되돌아간 사용은 `refund_item_use` 로 감산 — 복구 경로가 실제로 "사용 취소" 인지 코드로 확인하고 결론을 보고. 판도라(dimension_gate) 분기도 성공 시 계수 |
| 초식 사용 | `smasher_skill_state.trigger_cooldown()` | 베이스 클래스 한 곳. 리스너 `Callable`(`set_use_listener`) 을 전투 준비 경계에서 현재 캐릭터의 skill_state 에 바인딩. `refund_skill_cooldown`(viper :35) 이 "시전 취소" 인지 확인 후 감산 여부 결정·보고. `apply_save_snapshot` 복원은 계수하지 않음 |

38개 `trigger_cooldown` 호출 사이트(관제탑 집계)를 훑어 "시전 1회 = 호출
1회" 가 깨지는 스킬이 있으면 목록으로 보고(계수 이중화 금지).

### A4. 무공 획득 목록

이벤트 추적 대신 **정산 시점의 보유 퍽**으로 확정한다(퍽 레벨 변이 사이트가
6곳 이상이라 이벤트 추적은 누락 위험):

- `begin_run_settlement()` 에서 `_capture_runtime_perk_build_state()` 를
  먼저 호출해 최신 `runtime_skill_levels` 를 확보한다(레지스트리 없는
  호출자는 기존 `_build_state["runtime_perk_snapshot"]` 로 폴백).
- 무공 분류는 `tower_ascent_perk_candidate_policy.gd` 에 **정적 분류
  헬퍼 `is_mugong_kind(data) -> bool`** 를 추가해 쓴다(기존
  `is_mugong_candidate()` :31 은 해금·만렙 포화·슬롯 예산까지 보는 "후보"
  술어라 보유 무공 판정에 그대로 쓰면 만렙 무공이 빠진다). 분류 규칙:
  `rarity != mythic`, `unlocks_skill == ""`(초식 제외),
  `EXCLUDED_MUGONG_FLAGS` :16 6종 제외, `RETIRED_FLAG_ON_MUGONG_IDS` ·
  `RuntimePerkCatalog.TRAINING_MIGRATED_PERK_IDS`(수련 이관) 제외.
  레벨 > 0 만. 기존 `is_mugong_candidate()` 도 이 헬퍼를 호출하도록
  리팩토링해 분류 정본을 하나로 둔다(동작 불변 씰). 정렬:
  `_reward_pick_history`·시작 카드에서 첫 획득 순서를 복원할 수 있으면 그
  순서, 아니면 카탈로그 순.
- 슬롯 한계로 **교체되어 사라진 무공은 포함되지 않는다**(문서화된 한계,
  보고에 명시). 새 런 시작 시 `runtime_skill_levels` 가 시작 카드 1장
  외에 비어 있음을 씰로 확인(비어 있지 않으면 런 시작 기준선 스냅샷과의
  차집합으로 바꾸고 보고).

### A5. 최고기록 보스명 (영구)

`tower_ascent_record_store.gd`:

- `record_floor_reached(floor, event_id, boss_id := "", boss_display_name
  := "")` 로 확장. payload 에 `boss_id`, `boss_display_name` 추가.
- 영구 필드 `_highest_floor_boss_id`, `_highest_floor_boss_name` 추가.
  `_apply_event()` 에서 `floor > _highest_floor` 일 때만 갱신(같은 층은
  기존 이름 유지, 비어 있으면 채움). `save()/load()` RECORD_SECTION 키
  `highest_floor_boss_id`, `highest_floor_boss_name`(구 파일은 "" 로 로드,
  `SAVE_SCHEMA_VERSION` 유지). `get_snapshot()` 에 두 키 노출.
- `_commit_event` 충돌 검사: 같은 event_id 의 **구 payload(보스 키 없음)**
  가 저장돼 있을 수 있다. 비교를 `kind`+`floor`(+`ending_kind`/`undefeated`)
  의 의미 비교로 바꾸거나 신규 키를 무시하고 `already_committed` 로 처리.
  씰 필수.
- 호출자 `begin_run_settlement()`: 현재 노드 조우를
  `resolve_battle_encounter_for_node(_get_node(_current_node_id))`(map_progress :1080) 또는
  체크포인트의 `resolve_encounter` 와 **같은 해석기**로 풀어 `boss_id`,
  `display_name` 을 넘긴다(이벤트 조우·4천왕 연전·대역 포함). 진엔딩(12층)
  은 연전 마지막 상대.
- 표시 시점에는 저장된 `display_name` 을 쓰되 `boss_id` 로 레지스트리
  재해석이 되면 현재 로케일 이름을 우선한다(`LanguageSettings.translate_text`
  경유). 이름이 비면 "N층" 만 표시.

### A6. 뷰모델 확장

`tower_ascent_settlement_state.gd`:

- `build_lost_build_summary(run_economy, build_state, guardian_state,
  run_stats_summary := {})` 로 확장. 반환에 `gold_gained`, `muhon_gained`,
  `mugong`(id 배열), `ball_hits`, `item_uses`, `chosik_uses` 를 추가하고
  기존 `rows`/카운트 키는 유지(구 소비자·씰 비파괴).
- `build_persistent_income()` 반환에 `highest_floor_boss_id/name` 추가.
- `build_view_model()` 반환에 아래 키 추가(기존 키 전부 유지):

```
"summary_title": String            # "이번 등정 결과"
"gold_gained": int
"muhon_gained": int
"mugong": [ {"id": String, "name": String} ]            # 획득 순
"ball_hits": int
"item_uses": [ {"id": String, "name": String, "count": int, "item_data": Dictionary} ]  # count desc, 동률은 이름순
"chosik_uses": [ {"id": String, "name": String, "count": int} ]                        # count>0, count desc
"best_record": {"floor": int, "boss_name": String, "boss_id": String, "text": String}   # text = "7층 ~ 아카무 리고" / 이름 없으면 "7층" / 0층이면 빈 문자열
"codex_discovery_line": String     # 신규 도감 등록이 있을 때만 비어 있지 않음
"undefeated_medal": bool
"closing_line": String             # "수많은 걸음이, 더 높은 경지로 이어지기를."
"confirm_label": String            # "확인"
"empty_items_text" / "empty_chosik_text" / "empty_mugong_text" / "empty_record_text": String
```

- 아이템 이름은 `ActiveItemCatalog.get_display_name`, 초식 이름은 현재
  캐릭터 `*_skill_config.get_skill_data(name).korean`(로케일은 기존
  `LanguageSettings.translate_text` 관례), 무공 이름은 `runtime_perk_catalog`
  `get_perk_data(id).name`. 뷰모델은 문자열만 들고 렌더러는 그리기만 한다.
- 정산 상태 `_state.lost_build/persistent_income` 에 위 원천 데이터가 담기므로
  `PHASE_RUN_SETTLEMENT` 에서 재개해도 동일하게 복원된다(씰).

### A7. 문구 (7개 로케일 동기화, 한국어 정본)

`tower_ascent_settlement_localization.gd` 신규 키(키 이름은 관례
`tower_ascent.settlement.*`):

| 키 | 한국어 |
|---|---|
| summary_title | 이번 등정 결과 |
| gold_gained | 총 획득 금화 |
| muhon_gained | 총 획득 무혼 |
| mugong_gained | 총 획득 무공 |
| ball_hits | 공 타격 횟수 |
| count_times | {count}회 |
| items_used | 사용한 아이템 |
| items_used_empty | 사용한 아이템 없음 |
| mugong_empty | 획득한 무공 없음 |
| best_record | 최고기록 |
| best_record_format | {floor}층 ~ {boss} |
| best_record_empty | 기록 없음 |
| chosik_uses | 사용한 초식 횟수 |
| chosik_uses_empty | 사용한 초식 없음 |
| overflow_more | +{count} |
| closing_line | 수많은 걸음이, 더 높은 경지로 이어지기를. |
| confirm | 확인 |

한국어 카피 규칙: 엠대시 금지, 말줄임은 `..`. 기존 KEY_* 는 삭제하지
않는다(구 행 소비자·씰 유지). `get_missing_translation_locales()` 가 빈
배열이어야 한다.

## 3. 파트 B — 렌더링 (새 모듈, 절차 레이아웃)

### B1. 구현 수단 결정

- 타워 모달 전 계열이 플레이필드 캔버스(760x750) 위 즉시 드로우다. 이 화면도
  **절차 드로우로 구현**하되, 새 파일
  `godot/scripts/tower_ascent/tower_ascent_settlement_renderer.gd`(RefCounted)
  에 두고 `flow_renderer._draw_run_settlement()` 는 위임만 한다(9,000줄
  렌더러에 추가 금지). Control 컨테이너 재구성은 요구하지 않는다: 사양(정보
  위계·셀 구조·비움 규칙·넘침 규칙)이 계약이지 구현 수단이 아니다
  (`docs/feedback15_ascension_result_redesign_codex_handoff.md` 와 동일
  계약). Control 로 가려면 `tower_combat_save_overlay.gd` 선례(clip host,
  z, 입력 라우팅, 모달 라이프사이클)를 따르고 사유를 보고.
- 좌표 리터럴 남발 금지: 패널 rect 하나에서 **레이아웃 함수 하나**가 모든
  셀/헤더/버튼 rect 를 파생한다(`build_layout(panel_rect, model) ->
  Dictionary`). 그리기와 히트테스트(확인 버튼 hover/press)가 같은 rect 를
  먹는다(GRT-022). 아이콘 개수·문자열 길이가 바뀌어도 셀 밖으로 나가지
  않게 wrap/fit/overflow 배지를 레이아웃 단계에서 결정한다.

### B2. 패널 지오메트리 (플레이필드 좌표)

- 패널 `Rect2(12, 22, 736, 706)`. 좌우 필러 HUD 는 플레이필드 밖(레터박스)
  이므로 침범 없음. 배경 딤 `Color(0.018, 0.012, 0.01, 0.9)` 유지.
- 헤더 밴드(y 22~168): 제목 `등정 종료` 중앙(폰트 34~36, INK), 우측 `4층`
  (CINNABAR_DARK, 헤더 우측 안쪽 여백 30px), 부제 1줄(16px, INK_SOFT),
  아래 얇은 금선(GOLD α0.7, 좌우 40px 여백, 중앙 회문 장식은 기존 절차
  드로우 재사용 가능).
- 섹션 헤더(y 180~206): 좌측 정렬 `이번 등정 결과`(20px, PAPER 글자)
  뒤에 붓자국형 적갈색 띠(CINNABAR 계열, 폭 ~230px, 좌측 시작, 우측 끝
  페이드). 평면 사각 금지 → 3~4겹 알파 사다리꼴/붓결 폴리곤 프리웜 조각
  (GRT-066: 조각을 부트에서 구워 blit).
- 셀 격자(패널 내부 좌우 여백 26px, 셀 간격 12px):
  - 1행(y 214~306, 높이 92): `총 획득 금화` 196 / `총 획득 무혼` 196 / `총
    획득 무공` 나머지(~272).
  - 2행(y 318~416, 높이 98): `공 타격 횟수` 232 / `사용한 아이템` 나머지.
  - 3행(y 428~586, 높이 158): `최고기록` 336 / `사용한 초식 횟수` 나머지.
  - 셀 크롬: 얇은 이중선(바깥 GOLD 1.5px, 안쪽 CINNABAR_DARK α0.35 1px,
    간격 3px)과 모서리 회문 4점. 채움은 `PAPER_DEEP` α0.18 정도로 지면과
    살짝만 구분(과도한 박스 남발 금지).
  - KPI 셀 내부: 좌측 아이콘 52px, 우측 위 라벨(14px INK_SOFT), 아래
    값(34~38px 굵게 INK, 천 단위 구분은 기존 `format_gold_amount` 재사용
    → `1,957`). 화폐 아이콘은 상단 바와 같은 정체성을 위해 **기존 절차
    드로어 재사용**: 금화 = `stage1_pillar_ui_renderer.gd`
    `_draw_gold_coin_icon()` :541 을 공개 진입점으로 노출(복제 금지; 이 파일은
    본 트리에 무관 WIP 가 있으니 HEAD 기준),
    무혼 = `scripts/effects/common_starpoint_visual_host.gd`
    `draw_muhon_fallback()` :395(상단 바 `_draw_muhon_hud` :497 와 같은 인자
    관례). 타격 셀은 교차 무기 아이콘
    (기존 리소스 검색 → 없으면 절차 X 마크를 부트에서 조각으로 구움) +
    `128회`.
- 무공 셀: 아이콘 슬롯 4개(56px, `d2_socket_imagegen_c01.png` 옥테 링 안에
  `runtime_perk_icon_renderer.draw_icon_circular`), 5개 이상이면 4번째
  슬롯 자리에 `+N` 배지(폰트 18, CINNABAR_DARK). 0개면 셀 중앙에
  `획득한 무공 없음`(INK_SOFT 15px).
- 아이템 셀: 항목 최대 4개 가로(아이콘 44px + 아래 이름 12px + `N회`
  13px 굵게), 초과분 `+N`. 0개면 `사용한 아이템 없음`.
- 최고기록 셀: 라벨 + `7층 ~ 아카무 리고`(24px 굵게 INK). 배경 장식은
  `d2_panel_imagegen_c01.png` 좌측 산·정자 영역을 셀 크기로 크롭해
  α0.22~0.28 로 깔고 우측으로 페이드(무인 실루엣 신규 원화 금지). 도감 신규
  등록 줄과 무패 훈장은 있을 때만 셀 하단 12px 줄.
- 초식 셀: 2열 격자(아이콘 30px + 이름 14px + 우측 정렬 `N회` 14px 굵게),
  행 높이 30, 최대 4행(8종) 뒤 `+N`. 0개면 `사용한 초식 없음`.
- 푸터(y 596~728): 닫는 문구 중앙(15px CINNABAR_DARK, 좌우 짧은 금선),
  `확인` 버튼 176x50 중앙(y 664~714). 버튼은 UI-007 통합 버튼 드로어
  (`hwangyeok_unified_button_drawer.gd`) 재사용, hover/press 상태 필수
  (UI-001), 상태 표시는 실루엣 내부(UI-008).

### B3. 지면·크롬 아트 (신규 원화 없음, 재사용만)

- 한지 지면: `assets/ui/runtime_perk/runtime_perk_hanji_card_surface_imagegen_v2.png`
  (1024x1536) 중앙 크롭을 패널 비율로 그린다.
- 헤더 산수 장식: `assets/ui/feedback23_d/d2_panel_imagegen_c01.png` 의
  상단 밴드(1920x~480 크롭 → 736x~180)를 헤더에 깔고 하단으로 알파
  페이드. 그림틀 자체(테두리)는 쓰지 말고 지면 위 장식으로만.
- 패널 외곽: `assets/ui/tower_training_screen/c01/tower_training_stats_panel_imagegen_c01.png`
  의 금테를 9-patch 로 쓰거나 절차 금선(GOLD 3px + 안쪽 1.5px, 모서리
  회문). 화면에 가장 자연스러운 쪽을 캡처로 고르고 보고. 페인티드 크롬
  뒤에 평면 헤일로 rect 금지(GRT-057). 측정한 내부 콘텐츠 rect 를 상수로
  기록(UI-009).
- 아이콘 소켓: `assets/ui/feedback23_d/d2_socket_imagegen_c01.png`.
- 모든 텍스처는 **부트 프리웜 스텝**(`prewarm_boot_assets_step` 11단계 → 12)
  에서 로드. 정산 개방 프레임·`_draw` 에서 로드/크롭/이미지 스캔 금지
  (GRT-003/042). 크롭은 `AtlasTexture` 또는 `draw_texture_rect_region`
  으로(이미지 복사 금지).
- 폰트: 기존 타워 모달과 동일(`ThemeDB.fallback_font`). 굵기는 크기 대비로
  표현하거나 `tower_combat_save_overlay.gd` 의 NanumSquareB 로딩 관례를
  따라도 된다(비한국어 로케일은 fallback, CJK 드롭 함정).

### B4. 등장 연출 (표현 전용)

- 렌더러 내부 표현 시계(`update(delta)`; `update_selective` 에서 델타
  공급, 게임플레이 RNG·스냅샷 시계 사용 금지, `msec` 를 상태에 넣지 않음).
- 0.00~0.25s 패널 페이드인 → 제목 0.15s 지연 → KPI 3개 count-up 0.6s
  (ease-out, 정수 반올림, 마지막 프레임은 정확한 값) → 무공 아이콘
  80ms 간격 순차 리빌. 총 1.2s 이내.
- **입력은 첫 프레임부터 유효**(기존 `_is_confirm_event` 경로 불변). 확인이
  들어오면 연출을 건너뛰고 즉시 종료. 정적 HUD LOD / 고주사율 LOD
  (`BattleRenderQuality`)에서는 count-up·리빌 없이 최종값 즉시 표시(UI-004).
- 재개(`PHASE_RUN_SETTLEMENT` 복원) 시 연출은 다시 재생해도 되지만 데이터는
  첫 프레임에 완전히 준비돼 있어야 한다.

### B5. 확인 동작

- 기존 `_confirm_run_settlement()` 경로(Enter/Space/좌클릭/터치 = 확인,
  저장 폐기 대기 중 `prompt_key` 문구 전환) 그대로. 버튼은 가시적 affordance
  이며 클릭 좌표가 버튼 밖이어도 기존과 같이 확인으로 처리한다(동작 비변경).
  `discard_pending/discard_failed` 문구는 푸터 닫는 문구 자리에 대체 표시.

## 4. 함정·규율 체크리스트

- GRT-003/042: 핫패스·정산 개방 프레임에서 모듈 콜드 생성·텍스처 로드 금지.
- GRT-022: 레이아웃 정본 한 곳, 그리기=히트테스트.
- GRT-057/UI-008/UI-009: 페인티드 크롬 뒤 평면 rect 금지, hover 는 실루엣
  내부, 실측 내부 rect 상수.
- GRT-066: 반복 절차 조각(붓띠, 회문, X 마크)은 부트에서 굽고 blit.
- GRT-040/035: 씰은 `_failed` 게이트·종단선 `All Godot smoke tests passed.`
  확인, 형제 씰 절대 인덱스 깨지 않기.
- 스냅샷: 코덱 `SNAPSHOT_TYPES` 불변, `_safe_value` 예산 내, 체크포인트
  `base_sha256` 은 durable base 기준이라 run_stats 변화로 깨지지 않음을
  씰로 확인(득점 경계 캡처 → 복원 왕복).
- 비타워 전투(광장 리그·캠페인)에서 훅이 no-op 이고 flow owner 를 콜드
  생성하지 않음(부정 레그).
- 한국어 카피 엠대시 금지, 7개 로케일 동기화.

## 5. 씰 (신규·확장)

1. `tests/tower_ascent_run_stats_smoke.gd`(신규): 생산자 3종 → flow
   `record_*` → `export/restore` 왕복 → 새 런 리셋 → 비타워 no-op → 환불
   감산(구현했다면) → 부정 레그(리스너 미바인딩 시 0).
2. `tests/tower_ascent_run_settlement_smoke.gd` 확장: 픽스처 통계로 뷰모델
   전 키 단언, 빈 상태 4종, 넘침(무공 7·아이템 6·초식 9), 최고기록 문자열
   3형(보스명 有/無/0층), `PHASE_RUN_SETTLEMENT` 스냅샷 복원 후 동일 뷰모델,
   확인 입력 경로 불변.
3. `tests/tower_ascent_record_store_smoke.gd` 확장: 보스명 저장/로드, 구
   포맷 파일 로드(보스 키 없음), 낮은 층은 이름 유지, 같은 event_id 구
   payload 재커밋 `already_committed`, 런 종료 후 보존.
4. `tests/tower_ascent_settlement_renderer_smoke.gd`(신규): 생산 경로
   `flow_renderer.draw()` 관통(트리 부착 CanvasItem, GRT-051), 정적 LOD
   레그, 레이아웃 셀 rect 가 패널 내부·비겹침, 텍스트 wrap 캐시로 누출 0,
   버튼 receipt rect = 히트테스트 rect, 프리웜 후 draw 무할당(텍스처 로드
   호출 0).
5. 캡처: `tools/tower_ascent_phase_d_visual_qa.gd` 확장으로 04_defeat 를
   (a) 풍부 픽스처(무공 5·아이템 4·초식 6) (b) 전부 0 (c) 정적 LOD (d)
   클리어/진엔딩 변형 4장 이상 실창 Vulkan 캡처. 레퍼런스 B 와 간격·정렬·
   잘림 대조 후 1회 polish.
6. CI 락스텝: `.github/workflows/godot-ci.yml` 과
   `godot/tools/run_pre_push_checks.ps1` 에 신규 씰 등재(현 481 → 483, 두
   목록 `comm` 대조로 락스텝 확인).

## 6. 게이트

포커스 씰 + `run_smoke_tests.ps1` 종단선, `run_headless_load_check.ps1`,
`run_warning_scan.ps1 -Paths <touched>`, `git diff --check`, 실창 캡처.
플레이 중이어도 표준 래퍼는 `-AllowDuringPlay` 로 진행한다.

## 7. 레퍼런스 B 서술 사양 (그림 파일 부재 시 정본)

세로로 헤더(제목 `등정 종료` 크게 중앙, 우측 `4층`, 부제 1줄, 금선) →
붓띠 섹션 헤더 `이번 등정 결과` → 3행 격자. 1행: [금화 아이콘 | 총 획득
금화 | 1,957] [무혼 불꽃 아이콘 | 총 획득 무혼 | 8] [총 획득 무공 | 정사각
금테 아이콘 4개]. 2행: [교차 무기 | 공 타격 횟수 | 128회] [주머니 아이콘 |
사용한 아이템 | 아이콘 4개, 각 아래 이름+횟수]. 3행: [산 아이콘 | 최고기록 |
7층 ~ 흑월검객 | 우측에 먹 무인 실루엣 장식(본 사양은 산수 크롭으로 대체)]
[교차 무기 | 사용한 초식 횟수 | 2열: 무영발 6회 · 낙화장 4회 / 선풍각 12회 ·
비연참 9회]. 푸터: 짧은 금선 사이 `수많은 걸음이, 더 높은 경지로
이어지기를.` → `확인` 통합 버튼. 지면은 옅은 한지, 헤더 좌상단 산·정자,
우상단 달·구름, 패널 외곽 금테+적갈 이중선.

## 8. 보고 형식

1. 수정한 파일(경로별 한 줄 역할) 2. 새로 추가한 데이터/통계와 소유자
3. UI 구조 변경점(레이아웃 함수·셀 규칙·넘침 규칙) 4. 저장 데이터 변경
여부(런 스냅샷 키, 기록 파일 키, 구 파일 호환) 5. 테스트한 시나리오(씰
목록·종단선·게이트 출력 경로) 6. 남은 리스크(득점 경계 이후 타격 유실,
교체 무공 미포함, 환불 정책 결론, 옵티머스/대장장이 초식 아이콘 폴백)
7. 캡처 4장 경로와 레퍼런스 대조 소견. 격리 브랜치명과 커밋 SHA.

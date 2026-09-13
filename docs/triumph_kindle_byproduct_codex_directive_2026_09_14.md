# TK-1 — 신규 상승무공 「개선점화」(`triumph_kindle`): 전투 승리 시 50% 확률로 불씨 1 회복 (Codex 지시문, 2026-09-14)

기준선: 본 트리 `04a4b60cc` 이후 최신 HEAD. **격리 워크트리·격리 브랜치에서 작업하고 커밋해
SHA 를 보고하라. 본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 착지는 관제탑.**

## 사용자 결정 (2026-09-14)

- 이름 **개선점화**(凱旋點火). 효과 문구: **"전투에서 승리 시 50% 확률로 불씨 1을 회복합니다."**
- 상승무공(합일 발현 부산물) 1개 추가. id 는 `triumph_kindle`.
- 등급은 지정되지 않았다 → **일반(general) 풀**로 넣는다(관제탑 가정. 효과 크기가 절처봉생·정전기장급).
  사용자가 희귀로 바꾸면 `RARE_IDS` 이동 + 8프레임 시트만 추가 작업.

## ★현행 구조 (관제탑 실측 — 재조사 금지)

### 상승무공 등록 표면 (허실쌍투 `4840a494c` 착지 footprint 참고)

| 파일 | 할 일 |
| --- | --- |
| `godot/scripts/characters/perk_fusion_byproduct_catalog.gd:3-11 GENERAL_IDS`, `DATA` | id 추가. `{"name": "개선점화", "detail": "전투에서 승리 시 50% 확률로 불씨 1을 회복합니다.", "rarity": "general", "runtime_enabled": true}` |
| `perk_fusion_localization.gd:167-178 BYPRODUCT_KO/EN`, `:183- DETAIL_KO/EN` | KO 이름·EN 이름 `Triumphant Kindling`, 짧은 설명 KO `전투 승리 시 50% 확률로 불씨 +1` / EN `50% chance to restore 1 Ember on a battle win` |
| `perk_fusion_localization_data.gd:408-425(이름)·:433-507(짧은 설명)` ZH/JA/ES/PT/RU | 불씨 번역어는 `ember_localization.gd` COPY 의 0번 항목을 그대로: 余烬 / 燠火 / Brasa / Brasa / Огонёк. 이름 예: 凯旋点火 / 凱旋点火 / Ignición Triunfal / Ignição Triunfal / Триумфальная искра |
| `perk_fusion_result_builder.gd:8-18 RARE_BYPRODUCT_IDS` | 일반이므로 **추가하지 않는다** |
| `runtime_perk_icon_renderer.gd:150-166` 정적 오브 맵 | `"triumph_kindle": "res://assets/sprites/perks/fusion_byproducts/triumph_kindle_orb.png"` (일반은 시트 없음) |
| `character_info_overlay_tooltip_presenter.gd` | 허실쌍투 착지 때 손댄 곳을 확인해 새 id 가 툴팁 경로를 타는지 확인(대개 카탈로그 경유라 무변) |
| `tests/perk_fusion_byproduct_catalog_smoke.gd:12,33,38` | 풀 개수 15/12/14 → 16/13/15 |

### 불씨 회복 표면

- 권위: `tower_ascent_run_state.gd:468 apply_ember_delta(delta, reason)` — `ember_max` 로 clamp, `ember_last_event`·`ember_history` 에 `{side, from, to, delta, reason, kind, msec}` 기록. `kind == reason`(round_lost 만 "round").
- 기존 회복 reason: `floor`(층 전환 +2), `heal`(모닥불), `card`(승자의 여유), `shop`, `pickup`(경로 픽업). 픽업 경로 `tower_ascent_flow_map_progress.gd:838-842` 는 delta 뒤 `ember_run_life_state` 프로젝션에 `sync()` 를 호출한다 — **같은 순서를 따른다.**
- 전투 내 점등 연출: `hud/ember_round_presentation.gd:343-360` 이 `kind in ["pickup", "floor", "card"]` 이고 `to > from` 인 이벤트만 relight 로 재생한다. 새 kind 를 재생하려면 이 목록에 넣어야 한다.
- 플래그: `EmberFlags.is_ember_rules_enabled()` 가 false 인 모드(온라인·연습·F5 직접 진입 7점제)에서는 불씨가 없다 → 효과는 조용히 no-op(롤도 하지 않는다).

### 전투 승리 판정 지점

- `tower_ascent_flow_economy_progress.gd:208-260 apply_victory_margin_reward(player_score, boss_score)` 가 탑 전투 승리를 한 곳에서 판정한다(불씨 모드면 `boss_current == 0`, 아니면 점수 비교). 호출자는 `core/battle_scene_match_flow_driver.gd:445` 와 `core/victory_loot_phase_state.gd:260`(둘 다 `has_method` 가드). 멱등성은 `_node_action_transaction.apply_once(resolution_id, ...)` + `_resolution_ids` 로 보장되고, resolution id 는 `"%s:victory_margin_muhon" % _prepared_resolution_id`.
- **여기가 훅 지점이다.** 승리로 확정된 직후(위 함수의 `not_player_victory` 분기 뒤), 무혼 거래와 별도의 resolution id `"%s:triumph_kindle" % _prepared_resolution_id` 로 1회만 굴린다.

### 확률 롤 규칙 (연출 난수 ≠ 권위 난수)

- 선례 `characters/runtime_perk_muhon_waiver_policy.gd`(삼재개문 40%): `map_seed` + 기회 id 를 해시해 `ROLL_BUCKET_COUNT` 버킷으로 결정, 기회당 1회, 영수증에 `roll_bucket` 기록. **같은 형태로** `characters/perk_fusion_triumph_kindle_policy.gd` 를 만든다: `BYPRODUCT_ID := "triumph_kindle"`, `CHANCE_PERCENT := 50.0`, `resolve(owned, map_seed, opportunity_id) -> {rolled, succeeded, roll_bucket, ...}`.
- 게임플레이 RNG(`RandomNumberGenerator` 공용 인스턴스)를 전진시키지 않는다. 씰에서 같은 seed·같은 resolution id → 같은 결과, 다른 resolution id 에서 성공/실패가 둘 다 나오는 것을 보인다.

## 구현 계약

### A. 런타임

1. `runtime_perk_state.has_perk_fusion_byproduct("triumph_kindle")` 이 true 이고 불씨 규칙이 활성이며 승리 확정일 때, `apply_victory_margin_reward` 안에서 정책을 1회 굴린다.
2. 성공이면 `_run_state.apply_ember_delta(1, "triumph_kindle")` → `ember_run_life_state.sync()`. 불씨가 이미 최대치면 delta 는 clamp 되어 0 이지만 **롤은 소비된 것으로 기록**한다(`ember_full = true`).
3. 결과 dict 에 `"triumph_kindle": {rolled, succeeded, ember_full, from, to, roll_bucket, resolution_id}` 를 넣고, `_victory_margin_reward_history` 와 별도 `_triumph_kindle_history` 에 기록. 두 번째 호출(재진입·재개)에서는 `_resolution_ids` 로 막혀 다시 굴리지 않는다.
4. 승리 판정이 `not_player_victory` 이거나 `feature_disabled`/`combat_unprepared` 이면 롤 없음.
5. 자동저장/체크포인트: `_resolution_ids` 와 이력이 기존 체크포인트 경로로 보존되는지 확인하고, 새 필드가 owner 에 생기면 `tower_combat_owner_checkpoint.gd` 매니페스트에 등재(락스텝 씰).

### B. 표현

- `ember_round_presentation.gd:344` relight 목록에 `"triumph_kindle"` 추가. 승리 시퀀스는 보스 불씨 0 → `should_hold_final` 홀드 → 승리 정산으로 가므로, relight 가 홀드와 겹쳐 안 보이면 **정산 진입 직후**(승리 무혼 영수증과 같은 타이밍) 로 재생 시점을 정하고 근거 캡처를 남긴다. 최소 요구: (a) 전투 오버레이 또는 지도 상단 불씨 HUD 중 한 곳에서 +1 점등이 보이고, (b) 지도 복귀 시 불씨 배지가 +1 된 값을 보여준다.
- 승리 정산 화면에 받은 보상이 줄로 나온다면 "개선점화: 불씨 +1" 한 줄(불씨 최대치면 "개선점화: 불씨 최대치" 는 **표시하지 않는다** — 조용히 무시).
- 7개 언어 문구는 `ember_localization.gd` 의 불씨 단어를 재사용한다. 한국어 엠대시 금지, 존댓말.

### C. 아이콘 (비트맵 = Codex 레인, 아트 디렉션은 아래)

- `assets/sprites/perks/fusion_byproducts/triumph_kindle_orb.png` **64×64 RGBA**, 기존 일반 오브 계열(황금 궤적·절처봉생·정전기장·잔향)과 같은 규격: 은색 픽셀 베젤 원, 안쪽은 어두운 유리, 단일 색조 발광 글리프.
- 글리프: 어두운 적갈색 유리 위에 **작은 불씨 하나가 막 되살아나는 순간** — 주황~금색 코어, 위로 짧은 불꽃 혀 1~2개, 아래에 승리를 뜻하는 얇은 월계 호(弧) 또는 상승 스파크 3점. 32px 로 줄여도 "불꽃"이 읽혀야 한다. 다른 오브와 색이 겹치지 않게(황금 궤적=금색 선, 정전기장=청색) **주황-적색** 계열로.
- 픽셀 아트 톤 유지(안티앨리어싱 과다 금지), 배경 완전 투명, 베젤 바깥 여백 0. 후보 2~3장 → 접촉 시트로 보고서에 첨부, 관제탑 승인 후 배선. 임포트는 기존 `.import` 를 복제(VRAM 압축 여부 동일).
- 아이콘이 승인되기 전에는 코드 배선을 먼저 착지하지 말고 같은 커밋에 넣는다(허실쌍투 선례).

### D. 씰 (CI `.github/workflows/godot-ci.yml` · `godot/tools/run_pre_push_checks.ps1` 락스텝, 카탈로그 씰 다음 자리)

신설 `godot/tests/perk_fusion_triumph_kindle_smoke.gd` — 실제 소유자 경로(`tower_ascent_flow_state` 픽스처, `dual_catalyst_muhon_cost_fixture.gd` 를 참고)로:

1. 정책 결정성: 같은 seed·id 반복 = 같은 결과; id 1000개 중 성공 비율 45~55%; 게임플레이 RNG 상태 불변.
2. 보유 + 불씨 모드 + 승리 → 성공 id 에서 `ember +1`·history reason `triumph_kindle`·프로젝션 `player_current` 갱신; 실패 id 에서 불변. 같은 resolution 재호출 → 롤 재발 없음(`_resolution_ids`).
3. 불씨 최대치에서 성공 → 값 불변, `ember_full = true`, 롤 소비.
4. 역방향: 미보유 → 롤 없음; 불씨 규칙 OFF(7점제) → 롤 없음; `not_player_victory` → 롤 없음.
5. relight: `ember_round_presentation` 에 kind `triumph_kindle` 이벤트를 주입하면 `_pickup_to` 가 갱신된다(기존 pickup 씰 형태).
6. 카탈로그: 풀 16, 일반 풀에 포함, 7개 언어 이름·짧은 설명 비어 있지 않고 KO 짧은 설명에 "50%"·"불씨".
7. 공허 GREEN 반증: `CHANCE_PERCENT` 를 임시 0/100 으로 토글해 2·4 가 RED 인 출력 첨부(옵트인 환경변수 씰 금지, 상수 토글 후 원복).

기존 갱신: `perk_fusion_byproduct_catalog_smoke.gd`(개수), `feedback19_cd2_rare_ascension_icon_wiring_smoke.gd` 류 아이콘 배선 씰이 정적 오브 맵을 전수 대조하면 새 id 반영.

### E. 게이트

- 씰 전부 래퍼 종료줄과 함께 PASS, 반증 RED 출력 첨부.
- `godot/` 에서 `./tools/run_headless_load_check.ps1`, 접촉 `.gd` `./tools/run_warning_scan.ps1 -Paths ...` 경고 0, `git diff --check`.
- 실창 2020x1246 Vulkan, `content_scale` DISABLED: (a) 합일 결과 카드/툴팁에 개선점화 오브+문구, (b) 승리 직후 불씨 +1 점등(또는 정산 영수증), (c) 지도 상단 불씨 HUD +1. `docs/qa_evidence/triumph_kindle_20260914/`.
- 보고서 `docs/triumph_kindle_byproduct_codex_report_2026_09_14.md`: 격리 브랜치 SHA, 훅 위치·relight 타이밍 결정 근거, 아이콘 후보 접촉 시트, 씰 표, 락스텝 diff.

## 금지

- 본 트리 편집·통합·푸시. 격리 브랜치 커밋 후 SHA 보고.
- 게임플레이 RNG 로 확률을 굴리기(GRT-011·차등 시드 규칙). per-frame 롤.
- 승리 판정을 점수 비교로 다시 짜기(GRT-054: `apply_victory_margin_reward` 의 판정을 소비).
- `apply_ember_delta` 를 우회해 `ember_current` 직접 대입. 프로젝션 `sync()` 누락.
- 아이콘을 절차 도형·플레이스홀더로 대체(비트맵 승인 후 배선).
- 헤드리스 `--import` (에디터 열려 있음). 라이브 로그 재사용.

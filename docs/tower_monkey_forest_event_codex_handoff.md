# 지시문 MF — ??? 노드 「원숭의 숲」 이벤트 + 원숭이 전투 + 빠나몽 게스트 동행 (Codex)

발행: 관제탑 2026-09-12. 사용자 기획(2026-09-12)과 결정 A~F 를 그대로 전사한다.
기준선: **`f60aaa11d` 이후 최신 HEAD**. 배치마다 격리 워크트리 신규(`codex/tower-monkey-forest-<배치>-20260912`).
**금지**: 본 트리 편집·통합·푸시·헤드리스 import. 자기 브랜치에 커밋 후 SHA 보고. 착지는 관제탑.
**서사 금지**: 이 문서에 없는 대사·지문·이름을 만들지 않는다. `[사용자 대사 대기]` 슬롯은 관제탑이 채운 뒤에만 착수한다.
한국어 대사에 엠대시(—)를 쓰지 않는다. 원문의 `..`, `!!!!`, `??` 는 그대로 둔다.

## 0. 사용자 결정 (2026-09-12, 확정)

| 항목 | 결정 |
|---|---|
| A 출현 조건 | **수호령이 없을 때만** ??? 노드에서 원숭이 노드가 나온다. 게스트는 단일 동료 슬롯을 그대로 쓴다(공존 런타임 없음). |
| B 동행 범위 | 승리 후 **다음 전투 1회**. 일반·보스·격노·이벤트 전투 구분 없음. 그 전투에서 패배 후 생명의 보석(`chance_gems`)으로 재도전하면 **유지**. |
| C 스테이지 베이스 | 스테이지2 물리 위에 **옛 정글 배경 세트 복원**(`155fbefa8` 의 `stage2_pillar_assets.gd` 4경로). 자산은 HEAD 에 전부 존재. |
| D 적 원숭이 강도 | 파초미끄럼·산왕호령 **Lv.1 수치** 고정(바나나 1개, 포효 최약). 보스 불씨 **3~4 개**(런 시드 롤). |
| E 저장 | 게스트 대기/활성 상태를 런 저장 스키마에 추가 **승인**. |
| F 바나나 | `fill_empty_slots_with_item("banana")` 그대로. 슬롯이 가득이면 받지 못한다(밀어내기 없음). |

관제탑 가정(사용자 이의 없으면 확정):
- C 의 정글 세트는 **원숭이 인카운터 전용 테마**로 먼저 붙인다. 일반 스테이지2 를 정글로 되돌리는 것은 악어장군 배경 복원 결정(별건)과 함께 처리.
- 원숭이 전투 중 스테이지2 나무 원숭이 바나나 이벤트(`stage2_monkey_banana_event`)는 **억제**한다(바나나 출처가 둘이면 읽기가 갈린다).
- "수호령이 없다" = 컬렉션에 수호령 0마리 **그리고** 동료 런타임 `STATE_NONE`. 영혼소환술 보유 여부는 보지 않는다.

## 배치 구성

| 배치 | 내용 | 착수 | 착지 순서 |
|---|---|---|---|
| MF-A | ??? 노드 등록·대사 스크립트·초상 종류 일반화·바나나 지급 효과 | 대사 3줄 수령 후 | 1 |
| MF-B | 원숭이 이벤트 전투: 인카운터·정글 테마·스킨·적 스킬 2종·불씨 롤 | 지금, 병렬 | 2 |
| MF-C | 빠나몽 게스트 동행: 대기 플래그·다음 전투 자동 소환·생명력 면제·복원·저장 | 지금, 병렬 | 3 |
| MF-ART | 배경 1·초상 5·보스 시트 (imagegen 레인, 별도 아트 지시) | 지금, 병렬 | 후보 커밋만 |

병렬 규칙(2026-09-12 사용자 지시): 세 배치 모두 **현재 HEAD 기준 각자 격리 브랜치**. 서로의 산출물을 가정하지 않는다.
- MF-B 는 노드 서술자(`monkey_forest` descriptor) 없이 짓는다. 노드→전투 연결 씰은 `TowerScriptedEventCatalog.new(descriptor_override)` 스텁 서술자로 돌린다.
- MF-C 는 `complete_combat_victory` 훅을 인카운터 id 문자열 `"monkey_forest"` 기준으로 걸고, 씰은 같은 스텁 서술자 + 스텁 인카운터로 돌린다. 게스트 런타임(C-2/C-3)은 탑 노드와 무관하게 단독 검증.
- 파일 겹침은 A(`tower_scripted_event_catalog`·`question_node_pool`·초상·렌더러·노드 모달 로컬라이제이션) / B(인카운터 카탈로그·스테이지2 필러 자산·monkey 전투 3파일·`stage2_monkey_banana_event`) / C(`run_state`·저장 코덱·스냅샷·`lingpet_egg_runtime`) 로 갈라져 있다. 이 밖의 파일을 건드리면 보고에 적는다.
- 착지는 관제탑이 A→B→C 순서로 3-way. 후속 배치가 선행 배치의 스텁을 실물로 바꾸는 것은 착지 후 관제탑 후속 지시.

---

## MF-A — 노드·대사·초상 일반화·바나나 (커밋 3개)

### A-1. ??? 노드 등록 + 출현 조건 (커밋 1)

- `scripts/tower_ascent/tower_ascent_question_node_pool.gd` `EVENT_REGISTRY` 에 `"monkey_forest"` 추가: `modal_kind: "scripted_event"`, `repeat_when_exhausted: false`.
- 등록부에 조건 훅 1개 신설: `"availability": "no_guardian"`. 풀 선택기가 후보를 뽑을 때 `no_guardian` 조건은
  `LingpetCollectionState.get_collected_pet_ids_from_owner(owner).is_empty()` 이고 `lingpet_egg_runtime` 이 없거나 `STATE_NONE` 일 때만 참.
  조건 거짓이면 그 노드는 나머지 풀에서 뽑는다(`sanjeok`/`rest`/`taiji_elder` 동작 불변).
- 조건 평가는 노드 해석 시점 1회(`resolve_node`)이고 결과는 기존 `_resolved_by_node_id` 에 고정된다(저장 후 재개해도 같은 노드).
- 씰: `tower_event_encounter_catalog_smoke` 형제로 `tower_monkey_forest_event_smoke.gd` 신설. 수호령 0/동료 NONE 이면 후보에 포함, 컬렉션 1마리면 제외(부정 레그).

### A-2. 초상 종류 일반화 (커밋 2)

- `tower_scripted_event_catalog.gd`: `PORTRAIT_KINDS` 에 `"monkey"`, `PORTRAIT_POSES` 에 `"angry"`, `"laughing"`, `"absent"`, `"bananas"` 추가.
  `absent` 는 **초상을 그리지 않는다**(배경만). 포즈 검증은 종류별 허용 목록으로 바꾼다:
  `sanjeok: [neutral, closed_sleeve, sleeve_raised, shadow]`, `monkey: [shadow, neutral, angry, laughing, absent, bananas]`.
- `tower_sanjeok_portrait_art.gd` 의 `POSE_PATHS`/`get_cached_texture(kind, pose)` 를 종류별 카탈로그로 확장(`tower_scripted_portrait_art_catalog.gd` 신설 권장,
  산적 경로는 그대로 옮긴다). 원숭이 경로(MF-ART 산출물, 768×960 RGBA):
  `res://assets/sprites/tower/noncombat/monkey_npc/monkey_portrait_{shadow|neutral|angry|laughing|bananas}_55head_upperbody_imagegen_v1.png`.
  아트 미착지 상태에서는 `ResourceLoader.exists` 거짓 → 텍스처 없음 → 초상 생략(크래시·경고 0).
- `tower_ascent_flow_renderer.gd` 의 `"sanjeok"` 하드코딩 4곳(`:5531`, `:5576-5577`, `:5670`, `:5712`) 을 `portrait_kind in PORTRAIT_KINDS` 판정과
  포즈 기반 분기로 바꾼다. `sleeve_raised` 전용 연출은 산적 종류일 때만 유지. 산적 화면 픽셀은 **바뀌지 않아야 한다**(캡처 before/after 동일).
- 프리웜: 배경 종류 `monkey_forest` 프리웜 경로에 초상 5장을 산적과 같은 단계(`prewarm_step`)로 얹는다. 첫 노드 진입 프레임 I/O 0.

### A-3. 서술자 전사 + 바나나 지급 효과 (커밋 3)

등록: `tower_scripted_event_catalog.gd` `DESCRIPTORS["monkey_forest"]`, `background_kind: "monkey_forest"`,
`tower_noncombat_node_background_catalog.gd` 에 `monkey_forest` 항목(경로 `res://assets/sprites/tower/noncombat/monkey_forest_background_imagegen_v1.png`, 폴백 `procedural://tower/noncombat/monkey_forest`).

로컬라이제이션 키 접두 `tower_ascent.node_modal.monkey_forest.*` (`tower_ascent_node_modal_localization.gd`, KO 정본 + EN/ZH/JA/ES/PT_BR/RU 는 산적과 같은 커버리지).

| 키 | KO 정본 (원문 그대로) | 화자 | 스타일 | 초상 |
|---|---|---|---|---|
| `title` | 원숭이 | | | |
| `unknown` | ??? | | | |
| `player` | 나 | | | |
| `description` | 숲 어딘가에서 짐승 울음이 들립니다. | | | |
| `intro_1` | 우끼 우끼끼 | unknown | normal | shadow |
| `intro_2` | 어디선가 짐승의 울음소리가 들린다 | | monologue | shadow |
| `intro_3` | 문득 겁이났지만 주저할 수가 없었다 | | monologue | shadow |
| `intro_4` | 끼익 끼이이 | title | normal | neutral |
| `intro_5` | 왠 원숭이 한마리가 나타났다 .. | | monologue | neutral |
| `pet` (선택지) | 머리를 쓰다듬는다 | | | |
| `pet_reply_1` | 우끼끼 끼익 !!!! | title | normal | angry |
| `pet_reply_2` | 괜히 화만 더 돟군거같다.. | | monologue | angry |
| `pet_reply_3` | 원숭이가 온몸에 털을 곤두세우고 갑자기 달려온다 | | monologue | angry |
| `victory_1` | 우끼끽 끽 끼긱 끼기긱 | title | normal | neutral |
| `victory_2` | 어어 .. 뭐야? 왜 따라와? | player | normal | neutral |
| `victory_3` | [ 빠나몽이 동행하였습니다. 그다음 전투 1회에 한하여 빠나몽이 함께 싸웁니다 ] | | monologue | neutral |
| `defeat_1` | 크아아아아아아!!!!!!!!!!!!!!!!! | title | normal | angry |
| `defeat_2` | 의식이 희미해져간다 | | monologue | angry |

- `victory_reply_key` / `defeat_reply_key` 는 산적처럼 배열(다중 줄)로 등록한다. `victory_3` 은 시스템 안내 문구라 대괄호까지 원문 그대로 둔다.
| `dance` (선택지) | 춤을 춘다 | | | |
| `dance_reply_1` | 끼익 끼익히익 | title | normal | laughing |
| `dance_reply_2` | ... 이런거 좋아하는구나 ?? | player | normal | laughing |
| `dance_reply_3` | 원숭이가 갑자기 어디론가 사라졌다 | | monologue | absent |
| `dance_reply_4` | 잠시 후.. | | monologue | absent |
| `dance_reply_5` | 끼익 끼끼익 ! | title | normal | bananas |
| `dance_reply_6` | 이걸 다 나 준다고..??? | | monologue | bananas |

- `pet_reply_2` 의 "돟군" 은 원문 표기다. 관제탑이 사용자 확인 전까지 그대로 둔다(수정 지시가 오면 문구만 교체).
- `final_question_key` 는 산적과 같이 `tower_ascent.node_modal.status.ready` 재사용. `phases: []`.
- 최종 선택지 `pet`: `cost {}`, `conditions {}`, `effect.combat = {encounter_id: "monkey_forest", victory_reply_key, defeat_reply_key}`.
  **기준선 갱신(2026-09-13)**: MF-B(670d2a64a)·MF-C(57ad36b9f)가 먼저 착지했다. 인카운터 `monkey_forest` 는 실물이 있으므로 `pet` 은 실제 전투로 들어가야 하고,
  B/C 가 테스트 override 로 꽂아 둔 스텁 서술자(`tower_monkey_combat_smoke`·`tower_monkey_combat_pipeline_smoke`·`tower_monkey_guest_*_smoke`·`lingpet_guest_companion_smoke`)는
  이 배치에서 **실물 서술자 참조로 교체**한다(스텁 사전 삭제, 씰은 `TowerScriptedEventCatalog.new()` 기본 등록부 사용). 승리 후 `monkeyring/pending` 영수증은 C 의 훅이 이미 처리한다.
  A-2 초상 일반화는 산적 레인 착지(63845dfd3, 초상 v3·씬 초상 배치·`SANJEOK_SCENE_PORTRAIT_RECT`)를 기준으로 종류별 카탈로그로 확장한다. 산적 씬 초상 픽셀 불변 증빙은 유지.
- 최종 선택지 `dance`: `effect.items = {"fill_active_slots": "banana"}` **신설**.
  - `tower_scripted_event_catalog.gd` `EFFECT_KEYS` 에 `"items"` 추가, 검증은 `fill_active_slots` 단일 키·문자열·`ActiveItemCatalog` 에 존재하는 이름만 허용.
  - 적용 위치: `tower_ascent_scripted_event_node.gd` 의 커밋 경로에서 경제 트랜잭션 **성공 뒤** `active_item_runtime.fill_empty_slots_with_item(name, owner, registry)` 호출.
    반환 0(슬롯 가득)이어도 선택은 커밋되고 노드는 완료된다(결정 F). 채운 개수는 `record.items_granted` 에 남긴다.
  - 게스트/전투와 무관하게 상점 지급 경로(`_grant_shop_active_item`)와 같은 런타임 인스턴스를 쓴다. 신규 인스턴스 생성 금지.
- 씰(`tower_monkey_forest_event_smoke.gd` 확장): 인트로 5줄 순서·화자·포즈, `dance` 커밋 시 빈 슬롯 3 → 바나나 3, 슬롯 가득 → 0개·완료 참, `pet` 은 인카운터 미등록 시 disabled,
  `absent` 포즈에서 렌더러가 초상 텍스처를 요청하지 않음(호출 계수), 산적 서술자 검증 결과 불변.

### A 게이트

`tower_monkey_forest_event_smoke`, `tower_sanjeok_event_smoke`, `tower_event_encounter_catalog_smoke`, `tower_event_encounter_display_name_smoke` 포커스 GREEN,
`run_warning_scan.ps1 -Paths` 터치 파일 전부, `run_headless_load_check.ps1`, `git diff --check`.
역방향 RED 2건: `items` 키에 카탈로그에 없는 이름을 넣은 사본에서 검증 RED, 컬렉션 1마리 사본에서 출현 조건 RED.
캡처(Vulkan 2020×1246): 산적 노드 인트로 1장(before/after 픽셀 동일 증빙), 원숭이 노드 인트로(초상 없을 때 폴백) 1장, `dance` 완료 후 슬롯 3칸 바나나 1장.

---

## MF-B — 원숭이 이벤트 전투 (커밋 3개)

### B-1. 인카운터 + 정글 테마 (커밋 1)

- `tower_event_encounter_catalog.gd` `ENCOUNTERS["monkey_forest"]`: `stage: 2`, `variant: "cheongringwi"`(호환 식별자, 게임플레이 물리 베이스), `boss_ember: 3`,
  신규 키 `boss_ember_max: 4`(선택 키, 검증에 추가). 롤은 `TowerAscentTuning.ember_for_node` 와 같은 런 시드 RNG 로 노드 도착 시 1회. 표시명 키 `tower_event_encounter_localization` 에 `KEY_ENCOUNTER_MONKEY_FOREST` = "원숭이".
- 정글 테마: `stage2_pillar_assets.gd` 에 테마 사전 `THEMES = {"cheongringwi": 현재 4경로, "jungle_legacy": 155fbefa8 의 4경로}` 를 두고, 현재 상수 이름은 기본 테마 별칭으로 유지(기존 독자 무변경).
  `tower_monkey_combat_identity.gd`(산적 `tower_sanjeok_combat_identity.gd` 틀) 가 인카운터 `monkey_forest` 일 때 테마 `jungle_legacy` 를 선택. 게임프레임 구멍 rect 등 측정값도 테마별로 붙인다.
  프리웜은 스테이지 진입 프리웜 단계에서 테마 4장을 먼저 올린다. 원숭이 전투 첫 프레임 I/O 0.
- 스테이지2 나무 원숭이 이벤트 억제: `stage2_monkey_banana_event.update` 진입 게이트에 `context.event_combat_encounter_id == "monkey_forest"` 면 `reset` 후 반환.

### B-2. 스킨 + 스킬 라우팅 (커밋 2)

- `tower_monkey_combat_art.gd`(산적 `tower_sanjeok_combat_art.gd` 틀): 스테이지2 보스 렌더러 격자 계약(`battle_boss_sprite_paths.gd` STAGE2 역할, `_draw_grid_frame`) 기준으로
  걷기·대기·공격(바나나 투척)·캐스트(포효)·승리·패배 시트를 별칭으로 덮는다. `boss_sprite_identity = "monkey"`. 아트 미착지면 덮지 않고 베이스 시트 그대로(경고 0).
- 스킬 라우팅: `tower_monkey_combat_identity.route_legacy_deps` 가 인카운터 `monkey_forest` 일 때 스테이지2 보스 스킬 상태(`stage2_boss_skill_state`, `stage2_boss_variant_skill_state`, 격노·지진·물대포 코디네이터 deps) 를 걷어내고
  `tower_monkey_combat_state` 하나만 꽂는다. 산적이 포도대장 스킬 3종을 걷어내는 것과 같은 방식.
- 보스 스킬 HUD: `tower_sanjeok_skill_hud_renderer.gd` 와 같은 틀로 카드 2장(파초미끄럼·산왕호령). 카드 아트는 빠나몽 수호령 카드 경로 재사용
  (`monkeyring_banana_slice_skillcard_imagegen_v1.png`, `monkeyring_wild_roar_skillcard_imagegen_v1.png`).

### B-3. 적 스킬 2종 (커밋 3) — `tower_monkey_combat_state.gd`

수치는 `lingpet_catalog.gd:1041-1062` 의 **Lv.1 값 고정**(결정 D). 스킬 id `monkey_banana_slice`, `monkey_wild_roar`. 파링 게이트(`BossSkillParryGate`)·차단 조건(`_blocked`)은 산적과 동일.

- 파초미끄럼(적): 쿨 18s, 윈드업 0.45s 후 바나나 **1개**를 플레이어 진영 바닥에 투척. 낙하·착지·밟힘·미끄럼은 `stage2_monkey_banana_event` 의 플레이어 표적 분기 로직을 호출(복제 금지, 함수 추출).
  미끄럼 0.45s / 속도 15.0. 착지 후 5s 소멸. 라운드 종료·스코어·리셋 시 잔여 바나나 제거(`ball_round_actor_cleanup` 경로).
- 산왕호령(적): 쿨 27s, 윈드업 0. 공이 보스 쪽으로 접근해 반경 **180** 안에 들어오면 발동, 공을 플레이어 쪽으로 되돌리며 속도 ×**2.6**(캡은 `get_ball_speed_cap`, 산적 방망이강타와 같은 복원 계약:
  플레이어가 받아치면 원속도 복원, 방어형 반환 아이템도 복원). 포효 링 VFX 는 `lingpet_wild_roar_renderer` 를 보스 좌표로 재사용.
- HUD 컨텍스트 키는 `monkey_boss_skill_hud_*` 로 산적 키와 분리.
- 씰 `tower_monkey_combat_smoke.gd`: 인카운터 해석·불씨 3~4 롤(시드 고정 2종), 테마 4경로 선택, 스테이지2 스킬 deps 제거·나무 원숭이 억제, 바나나 1개 투척→플레이어 미끄럼 0.45s, 포효 반경 밖 무발동/안 발동 ×2.6, 승리 후 `complete_combat_victory` 도달, 패배 후 `retry_ready`.

### B 게이트

위 씰 + `tower_sanjeok_event_smoke` + `stage2_router_smoke` + `stage2_monkey_banana_event` 관련 기존 씰 GREEN(일반 스테이지2 무변경 증빙), `run_warning_scan.ps1 -Paths`, `run_headless_load_check.ps1`, `git diff --check`.
역방향 RED: 테마 사전에서 `jungle_legacy` 를 뺀 사본에서 씰 RED, 억제 게이트를 지운 사본에서 나무 원숭이 발동 RED.
캡처(Vulkan 2020×1246): 정글 테마 전투 진입 1장, 바나나 착지 1장, 포효 발동 1장, 스킬카드 2장 트레이 1장, 일반 스테이지2(청린귀 자리) 진입 1장(불변 증빙).

---

## MF-C — 빠나몽 게스트 동행 (커밋 3개)

### C-1. 대기 플래그 + 저장 (커밋 1)

- `tower_ascent_run_state.gd` 에 `guest_guardian = {"pet_id": "", "status": ""}` 추가. 상태: `""` / `"pending"` / `"active"`.
- `monkey_forest` 전투 승리 커밋(`complete_combat_victory`) 에서 `pending`+`monkeyring` 기록. 서술자 `effect.record` 가 아니라 인카운터 결과 처리 경로에서 쓴다(승리 1회만, 재도전 승리 포함).
- 런 저장 코덱(`tower_ascent_run_save_codec.gd`)·스냅샷(`tower_ascent_flow_snapshot_progress.gd`)·설계 rev2 `d149ec8f5` 스키마에 필드 추가. 구버전 저장은 빈 값으로 읽는다.
- 씰: 저장→복원 라운드트립에서 `pending` 유지, 구버전 페이로드 로드 시 빈 값.

### C-2. 다음 전투 자동 소환 (커밋 2)

- 전투 진입 공통 지점(`_finish_vertical_slice` 이후 배틀 부트, 전투 종류 무관: combat/boss/enraged/이벤트 전투)에서 `pending` 이면 `active` 로 바꾸고 게스트를 세운다.
- 게스트 세우기 = `lingpet_egg_runtime` 신규 API `begin_guest_companion(owner, registry, spec)`:
  - `spec = {pet_id: "monkeyring", active: {monkeyring_banana_slice: 3, monkeyring_wild_roar: 3}, passive: {lingpet_tailwind_steps: 3, lingpet_starlight_tracking: 3}, stat_scale: {...}}`.
  - 알·부화·컷인 없이 즉시 `STATE_COMPANION`, 소환 게이트 우회(`bypass_soul_summon_gate` 와 같은 축), 생명력 소모 면제 래치(`latch_drain_exempt` 와 같은 축에 `guest` 사유 추가), 재소환 잠금 없음.
  - **컬렉션·세이브·수호령 도감·강화 스택에 쓰지 않는다.** 현재 프로필은 게스트 프로필로 덮되 원래 프로필 스냅샷을 보관.
  - 능력치 배율(관제탑 초안, 사용자 조정 가능): 순찰속도 ×1.15, 방어율 0.16→0.24, 피격 기력 +40 유지. 상수 1곳에 모아 둔다.
  - 액티브 슬롯 2·패시브 슬롯 2 로 고정(`active_slot_count`/`passive_slot_count` = 2). HUD 레일 카드 4장 노출(GRT-024 두 번째 액티브 슬롯 패리티 확인).
- 사용자 입력(Ctrl/R3 소환·수납 토글)은 게스트 동안 **수납 불가**(토글 무시, 안내 문구 없음).
- 결정 A 에 따라 게스트 시작 시점에 본인 수호령은 원래 없어야 정상이지만, 승리~다음 전투 사이에 샘터 등으로 수호령을 얻은 경우엔 그 전투 동안 본인 수호령을 수납 상태로 두고 게스트가 자리를 쓴다. 전투 끝에 복원.

### C-3. 종료·복원 (커밋 3)

- 게스트 해제 지점: 그 전투 노드가 **해결**될 때(승리 정산 진입, 또는 생명의 보석 없이 패배해 런 종료). 패배 후 생명의 보석 재도전은 `active` 유지(결정 B).
- 해제 = `end_guest_companion`: 프로필·상태·래치를 스냅샷으로 복원, 게스트 스킬 필드 잔여물(바나나·포효 링·잔광 등) 제거, 루프 오디오 정지 등록(`gameplay_loop_audio_cleanup`).
- 정보창(캐릭터 정보 패널)에는 게스트 동안 빠나몽이 보이고, 해제 후 원래대로. 도감 발견 기록 금지(`guardian_codex_discovery_recorder` 우회).
- 씰 `lingpet_guest_companion_smoke.gd`: 진입 시 `pending→active`·즉시 COMPANION·슬롯 2/2·성급 3 ×4·생명력 0 강제수납 없음(120s 진행), 토글 무시, 해제 후 상태 NONE·컬렉션 비어 있음·도감 무기록, 패배→재도전 시 유지, 승리 정산 뒤 `""`.
  부정 레그: `pending` 없이 전투 진입 시 게스트 없음, 게스트 중 알 아이템 사용 거부.

### C 게이트

위 씰 + `lingpet_egg_*`/`lingpet_companion_*` 기존 스모크 전수 GREEN(단일 동료 계약 불변), `gameplay_loop_audio_cleanup` 등록 씰, `run_warning_scan.ps1 -Paths`, `run_headless_load_check.ps1`, `git diff --check`, ObjectDB 누수 게이트(비결정적이라 3회).
캡처(Vulkan 2020×1246): 다음 전투 첫 프레임 빠나몽+레일 카드 4장 1장, 120초 뒤 생명력 게이지 불변 1장, 전투 종료 후 정보창 원복 1장.

---

## MF-ART — 비트맵 (imagegen 레인, 정체성 = 빠나몽 컨셉아트 `monkeyring_cutin_art.png` 락)

- 노드 배경 1장: 원숭의 숲. 산적 `sanjeok_forest_night_background_imagegen_v1.png` 와 같은 규격·톤 축(숲, 낮 또는 해질녘은 사용자 결정).
- 초상 5장(768×960, 5.5등신 상반신, 산적 규격): `shadow`(수풀 속 실루엣), `neutral`, `angry`(캬악, 털 곤두섬), `laughing`(누워서 배 잡고 웃음), `bananas`(양손 바나나 가득).
- 보스 시트: 스테이지2 보스 격자 계약 역할별(걷기·대기·공격=바나나 투척·캐스트=포효·승리·패배). 셀 여백·배율은 GRT-059 확인.
- 누끼·알파·팔레트 검수는 관제탑. 후보는 `docs/art_candidates/tower_monkey_forest/` 에 커밋(승격 전 런타임 경로 복사 금지).

## 범위 밖 (관제탑 보류)

- 일반 스테이지2 배경을 정글로 되돌리는 결정(악어장군 배경 복원과 한 묶음).
- 게스트 공존 런타임(A2). 게스트 2회 이상 동행. 원숭이 노드 반복 출현.
- "돟군" 표기 확인(사용자 미회신 시 원문 유지). 대사 3줄은 2026-09-13 수령 완료.
- MF-ART 런타임 승격(후보 c0c801e37 → `godot/assets/sprites/tower/noncombat/monkey_forest_background_imagegen_v1.png`·`monkey_npc/`·스테이지2 보스 시트 경로 + `.import`): MF-A 착지 뒤 관제탑 후속.

## 보고 형식

브랜치·커밋 SHA(배치별), 씰 출력(터미널 종료줄 포함), 역방향 RED 출력, 캡처 경로, 이 문서와 다르게 한 것·못 한 것 목록. 격리 브랜치에 커밋해 SHA 보고·본 트리 편집 금지·착지는 관제탑.

# 지시문 FB2-9 rev1 — 승리보상 화면 M 지도 미리보기(EF-2)가 층 진입 리빌 대기에 막히는 회귀 (Codex)

발행: 관제탑 2026-09-05. 사용자 보고: "승리보상화면에서 M키 누르면 지도 보던 기능이 또 안 된다".
기준 HEAD: 발행 커밋의 부모. 격리 워크트리 신규 `codex/fb2-9-rev1-reward-map-preview-20260905`.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 **커밋** 후 보고. 완전 체크아웃 + 형제 트리 임포트 캐시 씨딩.

## 관제탑 확정 원인 (회귀 = FB2-9 착지 `3dd433a1a` 의 부작용)

- EF-2(9/4 `8c47a4eee`): 승리보상(퍽 선택) 중 M → `battle_scene_input_controller._handle_runtime_perk_choice_input`
  → `battle_tower_map_overlay_input_router.handle_runtime_perk_choice_preview_shortcut` →
  `flow_owner.open_runtime_perk_choice_map_preview` → `_open_map_overlay(owner, registry, context, read_only=true)`.
- `tower_ascent_flow_map_overlay_runtime.gd:_open_map_overlay` 첫 게이트가 `_floor_reveal_state.is_pending()` 이면
  **미리보기도 거부**한다(8/23 지도 개편 S4 부터 있던 게이트, 인터랙티브 지도가 리빌 전에 열리는 것을 막는 용도).
- FB2-9 이전에는 상위 층 노드 선택 시 걸린 리빌 대기가 **검은 전환막 아래에서 2초를 다 써 버려**(그게 FB2-9 가 고친
  결함) 전투 시작 전에 pending 이 풀렸다 → 승리보상 화면에서 `is_pending()==false` → 미리보기 열림.
- FB2-9 는 리빌을 "새 층 지도가 실제로 보일 때(blackout 0)"까지 대기시키고 전투·모달 복귀 뒤에도 살아 있게 했다
  (생산 씰 "floor N must appear once, including combat and modal returns"). 그래서 상위 층 관문 전투 → 승리보상 화면
  시점에 `is_pending()==true` 가 정상이 됐고, 그 상태에서 M 은 같은 게이트에 막힌다.
- EF-2 씰 `tower_ascent_map_overlay_input_smoke` 프리뷰 레그는 리빌 대기 픽스처가 없어 GREEN 유지(GRT-053 계열).

## 설계 목표
1. 승리보상(퍽 선택) 중 M 미리보기는 리빌 대기 여부와 무관하게 **항상** 열린다(read_only). 보이는 지도는 현재 그래프
   (아직 걷히지 않은 층은 구름/미공개 상태 그대로 — 리빌을 앞당겨 소모하지 않는다).
2. 미리보기를 열고 닫아도 리빌 대기·타이머·"정확히 1회 표시" 계약은 그대로다. 즉 미리보기는 `_floor_reveal_state` 를
   읽지도 바꾸지도 않는다(begin_visible_animation/update/cancel 호출 0).
3. 인터랙티브 지도(read_only=false)의 리빌 대기 거부는 유지한다.

## 지시
1. `_open_map_overlay` 의 `is_pending()` 거부를 `read_only` 분기에서 면제(또는 프리뷰 전용 진입점에서 게이트 순서 조정).
   `_route_arrival_flash_state.is_active()` 거부는 read_only 에도 유지할지 실측 후 판단해 보고.
2. 미리보기 렌더 경로에서 `_draw_floor_reveal_title`/구름 걷힘이 pending 리빌을 시작·전진시키지 않는지 확인. 리빌은
   지도 복귀 전환에서만 시작.
3. 씰: `tower_ascent_map_overlay_input_smoke` 에 **생산 경로 레그** 추가 — 상위 층 노드 선택(`begin_if_needed` 로 pending)
   → 전투 → 승리 → 퍽 선택 활성 상태에서 `BattleSceneInputController.handle_unhandled_input(M)` → 미리보기 open 단언,
   닫은 뒤 `is_pending()` 여전히 true, 이후 지도 복귀 전환에서 `tower_floor_entry_title_production_smoke` 가 기대하는
   "정확히 1회 표시" 유지(그 씰 재실행 GREEN). 역방향: 면제 제거 시 RED.
4. 실창 캡처 2장(Vulkan): 관문 전투 승리 → 보상 화면에서 M 미리보기 열린 프레임, 이어지는 지도 복귀에서 층 타이틀 표시.
5. 표준 게이트 전체, CI/pre-push 변경 시 락스텝.

## B. 캐릭터 정보창 수호령 탭 — 수납 중 제목에 별점 누락 (같은 배치, 별건 결함)

사용자 보고(9/5, 캡처): 교체 UI·수호의 샘터엔 별이 보이는데 TAB 캐릭터 정보창 제목은 "세라비" 뿐. 관제탑 확정:
- 정상 경로 제목은 `character_info_overlay_lingpet_snapshot_builder.gd:195` 가 `LingpetGuardianStarPresentation.format_name
  (display_name, owner.lingpet_guardian_star_rating)` 로 조립(STAR_MIN=1 이라 별 ≥1 보장).
- 그런데 수호령이 **수납 중(guardian_stowed)** 이면 `character_info_overlay_lingpet_vitality_projection.gd:49`
  `_resolve_stowed_title(panel_snapshot, pet_id)` 가 슬롯 탭 `name`(표시 이름만, :56~68)으로 제목을 **덮어써** 별이 사라진다.
  이 경로는 7/28 수납 패널 복구 때 생겼고, 9/3 별점 착지 2건(`69f79dfd6`·`3f3663dba`)은 일반 제목·교체 UI·샘터만 고쳤다.
- 글꼴은 원인이 아님(관제탑 실창 프로브: 기본 글꼴·NanumSquareB·궁서 모두 ★ 렌더). 캡처의 툴팁 문구("깨워 함께 싸우게
  합니다")가 수납 상태를 가리킨다.
- 수납 중엔 공개 소유자 키가 억제되고(`set_owner_pair_gated`), TAB 전용 `character_info_display_snapshot`
  (`lingpet_runtime_snapshot_builder.gd:199 build_character_info_display_snapshot`)에는 `guardian_star_rating` 이 없다.

### 지시
1. `build_character_info_display_snapshot` 페이로드에 `guardian_star_rating`(`_current_profile.get_guardian_star_rating()`)
   을 추가(수납 중에도 실림 — HUD 전용 채널이라 게임플레이 소비자에겐 영향 0 인지 확인).
2. `_resolve_stowed_title` 이 `LingpetGuardianStarPresentation.format_name(tab_name, rating)` 을 돌려주게 한다. rating 은
   위 표시 스냅샷 값 → 없으면 `panel_snapshot.guardian_star_rating` → 없으면 1.
3. 씰: TAB 수호령 탭 **수납 상태** 스냅샷의 `title` == `format_name(이름, N)` 를 N≥3 픽스처로 단언(N=1 은 공허 통과).
   역방향: `_resolve_stowed_title` 에서 format_name 제거 시 RED. 기존 `character_info_guardian_egg_sync_render_smoke`·
   `lingpet_one_guardian_roster_smoke` GREEN 유지. CI/pre-push 등재(락스텝).
4. 실창 캡처 1장: 수납 중 TAB 수호령 탭 제목에 별점 표시.
5. 착지 주의: 두 파일 모두 본 트리에 타 세션 WIP(vitality_projection +14 −1 9/2, egg_runtime/snapshot_builder 계열 9/5)가
   있다. 변경은 최소 헝크로 유지하고 무관 리팩터 금지(관제탑 3-way 착지 대비).

## 범위 밖
리빌 타이밍 설계 변경(FB2-9 결정 유지), 지도 미술, 별점 산식·수납 UI 미술.

## 보고
A: 원인 재현(pending 상태에서 프리뷰 거부 로그), diff 요지, 씰 정/역 라인, 캡처 2장. B: diff 요지, 씰 정/역 라인, 캡처 1장.
브랜치 tip SHA·접촉 경로.

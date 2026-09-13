# 지시문 피드백25 배치 B — 층 전환 불씨: 이전 층 전투 수 기반 수량(2.1) + 다음 층 명패 예고 배지 + 도착 시 충전 세그먼트·시각 모델 (Codex)

발행: 관제탑 2026-09-13. 원문: `피드백25.hwpx` 2·2.1. 참조 `D:/tmp/fb25_ref/image3.png`(사용자 목업: 2F 명패 우측 위 불씨 + 3).
색인 `docs/feedback25_review_and_batch_index.md`. 기획서 `docs/ember_run_life_design.md` §3 층 전환·§5 회복.
기준 HEAD: **F2(`docs/top_bar_noncombat_surfaces_directive_2026_09_13.md`, 6319e5893 발행) 착지 이후 최신 HEAD**. F2 가 아직이면 F2 후보 tip 위에 브랜치를 따고
보고에 그 SHA 를 적어라(관제탑이 리베이스). 격리 워크트리 신규 `codex/fb25-b-floor-ember-20260913`.
**금지**: 본 트리 편집·통합·푸시·헤드리스 import. 자기 브랜치에 **커밋** 후 SHA 보고. 완전 체크아웃 + 형제 트리 임포트 캐시 씨딩.
★★색인의 "본 트리 분할 WIP 경고": `tower_ascent_flow_renderer.gd` 에는 위임 헝크 ≤ 10줄만, 배지 드로어는 신규 파일.
레인 분담: 이 배치는 규칙·저장·명패 배지·세그먼트·타이밍·오디오·시각 모델·씰(런타임 스파인). 불꽃 비행·점등 FX 는 Claude E1 이 §B3 계약을 소비한다.
E1 이 없어도 이 배치만으로 기능이 완결돼야 한다(세그먼트 끝에 HUD 줄이 점등).

## 관제탑 확정 현황 (재조사 금지, 줄번호는 57f45e2a1)

- 층 전환 회복: `tower_ascent_run_state.gd:475-483 try_grant_floor_transition_ember(gameplay_floor)` — `ember_gameplay_floor` 보다 크고 이력에 없을 때
  `apply_ember_delta(2, "floor")` **고정 +2**, 이력 `ember_floor_grant_history`. 호출 1곳 `tower_ascent_flow_ending_progress.gd:595 _complete_map_transition_scoped`
  (`_transition_fade_state.update_map_transition` 이 true 를 돌려준 프레임 = map_fade_out 끝, 노드 진입 직전). 저장 복원 `restore_ember_state :511-522`.
- 이전 층 전투 수: 정산 원장 술어 `tower_ascent_flow_ending_progress.gd:412-445 _build_settlement_defeated` = `_completed_nodes` 의 `resolution_kind=="combat_victory"`
  (node_id 중복 제거) + 이벤트 전투 방문(`_scripted_event_node.export_state().visits[].combat.status=="resolved" && result=="victory"`). 층은
  `TowerAscentTuning.ember_floor(node)`(`segment_floor` 우선, `tower_ascent_tuning.gd:6-7`). 노드 조회 `_get_node` 실패 시 `_get_node_in_all_phases`.
- 명패: 풀스크린 지도 `tower_ascent_flow_renderer.gd:2158-2200 _draw_fullscreen_floor_guides` 가 `floor_bands[]` 마다 `build_floor_plaque_target_rect(월드 중심, map_scale)` →
  `_camera_world_rect_to_screen` → `:3616-3640 _draw_floor_plaque(canvas, texture, plaque_rect, content_rect, floor)`(3-slice + "NF" 숫자). 밴드 `y` = 그 층
  **대표 보스(gatekeeper) 행**의 y(`:1444-1492`), 즉 명패 = 층 대표 보스 노드 자리 = 그 노드 도착이 `segment_floor` 상승 = 지급 시점(사용자의 "그 위치에
  닿았을 때" 와 일치). 레거시 지도 `_draw_floor_bands :3580-3613` 도 같은 `_draw_floor_plaque` 를 쓴다(폴백 경로, 배지는 풀스크린만).
- 층 소개 연출: 목표 선택 시 `flow_map_progress.gd:965 _floor_reveal_state.begin_if_needed(target segment_floor, revealed_floor)` → 이동 중 홀드 →
  `flow_map_overlay_runtime.gd:340-370` 완료 시 `_run_state.reveal_floor`. 이 배치는 손대지 않는다.
- 이동 세그먼트 `tower_ascent_transition_fade_state.gd:7-13, 36-63, 78-87, 89-`: battle_fade_out 0.25 → map_fade_in 0.25 → camera_zoom_in 1.0 → travel 1.6 →
  arrive_vanish 0.35 → map_fade_out 0.28 (`tower_ascent_tuning.gd:153-160`). 완료 = 총합 도달.
- 상단 띠 불씨 줄: `ember_top_bar_chrome.gd:23 build_layout`(`board_rect·groove_center_y·flame_inset…`) + `ember_top_mini_row_renderer.gd:58-97 build_side_layout`
  (`anchor·direction·pitch·height·socket_center_y`; 슬롯 i 중심 x = `anchor.x + direction*(i+0.5)*pitch`). 런 투영 `ember_run_hud_projection.gd`(F2 가
  MAP_TRANSITION 에 `player_current/max` 를 싣는다). 최종 승리 호스트 `ember_victory_fx_host.gd:165-227` 가 같은 식으로 줄 좌표를 계산한 선례.
- 재점등 연출: 피드백24 B1 이 `ember_round_presentation._ingest_round` 에 `kind=="pickup"` 재점등 포락을 넣었다(`c9b64379f`). `kind=="floor"` 도 같은 포락을 탄다.

## B1 — 수량 규칙 (원문 2.1)

1. `try_grant_floor_transition_ember(gameplay_floor, amount)` 로 서명을 넓힌다(기본 2 유지 = 호환). 호출자는 `amount = floor_ember_amount(previous_fights)` 를 넘긴다:
   `floor_ember_amount(f) = clampi(1 + f, 2, 4)` — 1전투 2, 2전투 3, 3전투 이상 4, 0전투(이론상) 2. 상수는 `tower_ascent_tuning.gd` 에
   `EMBER_FLOOR_GRANT_BASE 1 / MIN 2 / MAX 4`. 최대치 클램프는 기존 `apply_ember_delta` 그대로(실지급량은 `to-from`).
2. `previous_fights = count_floor_combat_victories(floor)`: 정산 원장 술어를 **함수로 추출해 공유**(`_build_settlement_defeated` 와 같은 소스 하나 — combat_victory +
   이벤트 전투 승리, node_id 중복 제거, `ember_floor(node)==floor`). 새 헬퍼는 신규 파일 `tower_ascent_floor_combat_ledger.gd`(static, 입력 = completed_nodes·
   scripted visits·node 조회 콜러블). 게임플레이 층 = `run_state.ember_gameplay_floor`(지급 전 값).
3. 예고 투영 `get_pending_floor_ember_preview() -> Dictionary {floor, amount, fights}`: 다음 층 = `ember_gameplay_floor + 1`, amount = 현재까지의 이번 층 전투 수로
   계산한 값(전투를 더 이기면 오른다). 이미 지급된 층·불씨 룰 비활성·런 미시작이면 빈 딕셔너리. 프레임당 재계산 금지 — `_completed_nodes` 변경(`_commit_node_resolution`)·
   이벤트 전투 해소·복원 시점에만 갱신해 캐시(GRT-032).
4. 저장: 지급 이력에 수량을 함께 남긴다(`ember_history` 이벤트 `reason="floor"` 에 `delta` 가 이미 있음 — 스냅샷 스키마 변경 없이 되면 그대로, 필요하면 12→13 은
   금지·필드 추가만). 복원 뒤 예고 투영이 같은 값인지 왕복 씰.
5. 기획서 `docs/ember_run_life_design.md` §3 "층 전환" 행과 §5 표 "층 전환 +2" 를 "이전 층 전투 수 기반 2~4(피드백25-2.1)" 로 갱신, 생존 추정표는 손대지 말고
   "재산정 필요" 한 줄.

## B2 — 다음 층 명패 우측 예고 배지 (원문 2 전반)

1. 신규 `scripts/tower_ascent/tower_floor_plaque_ember_badge_drawer.gd`(static): 입력 = plaque_rect(스크린)·amount·scale·시간 → 명패 **우측 끝 안쪽**에
   푸른 불씨(플레이어 불꽃 `EmberPresentationTextureCache.PIECE_HUD_FLAME_BLUE`, 폴백 `PIECE_FLAME`) 1개 + 먹 숫자 `"+N"`(명패 "NF" 와 같은 폰트/크기 0.9).
   배지 높이 = 명패 높이 × 0.78, 불꽃은 명패 상단선 위로 살짝(사용자 목업처럼 명패 우측 위) 나와도 됨. 은은한 호흡(알파 0.85~1.0, 2.4s 주기, 표시 RNG 없음).
   ★색은 푸른색(기획서 §2: 플레이어 = 푸른 도깨비불). 사용자가 붉은색을 택하면 텍스처 키만 바꾼다.
2. `_draw_floor_plaque` 끝에 위임 3줄: `floor == preview.floor` 인 명패에만 그린다(현재 층 명패·아래층 명패엔 없음). 예고 딕셔너리는 렌더 모델 빌드에서 1회 읽어
   `model["floor_ember_preview"]` 로 싣는다(드로우에서 flow 호출 금지). 레거시 지도 경로엔 배지 없음.
3. 명패가 화면 밖(`projected_y` 컬)이면 배지도 없음. 배지 rect 는 `content_rect` 클립 안.
4. **스크린 앵커 영수증**: 마지막 드로우의 배지 중심(스크린)·명패 rect 를 `last_floor_ember_badge_anchor -> Dictionary {floor, center, plaque_rect}` 로 렌더러에 남긴다
   (매 프레임 덮어쓰기, 할당 0). E1·B3 가 이 앵커를 읽는다.

## B3 — 도착 충전 세그먼트 + 시각 모델 (원문 2 후반)

1. **세그먼트 삽입**: `tower_ascent_transition_fade_state` 에 `SEGMENT_EMBER_CHARGE` 를 **arrive_vanish 와 map_fade_out 사이**에 둔다. 길이는
   `begin_map_transition(charge_count)` 로 받은 count 에서 파생: `EMBER_CHARGE_LEAD 0.30 + EMBER_CHARGE_FLIGHT 0.42 + (count-1)*EMBER_CHARGE_STAGGER 0.16 +
   EMBER_CHARGE_HOLD 0.40`(count 2 → 1.28s, 4 → 1.60s). count 0(지급 없음)이면 길이 0 = 현행과 동일 타임라인(픽셀·시간 불변 씰).
   `get_map_transition_visual_model()` 에 `segment=="ember_charge"`·`charge_progress`·`map_visible=true`·`marker_scale=0`(걷는 이 사라진 뒤) 를 싣는다.
2. **지급 시점**: 세그먼트 **시작** 프레임에 `try_grant_floor_transition_ember(floor, amount)` 를 호출(경제 즉시). 도착 완료 `_complete_map_transition_scoped:595` 의
   기존 호출은 "이미 지급됨" 으로 no-op 이어야 한다(이력 검사로 자연히 no-op — 씰로 확인). 세그먼트 count 는 `_resolve_route_target` 시점이 아니라 **arrive_vanish
   진입 프레임**에 `get_pending_floor_ember_preview()` 로 확정한다(그 사이 값이 변할 일은 없지만 정본 1곳).
3. **표시 잔액 마스킹**: 경제는 즉시 +N 이지만 HUD 줄은 불꽃이 도착할 때마다 하나씩 켜져야 한다. `ember_run_hud_projection`(F2) 에
   `display_hold {player_current_override, until_msec}` 같은 **표시 전용 오버라이드**를 두고, 세그먼트가 `arrival_times[i]` 에 맞춰 override 를 +1 씩 올린다.
   스킵/세그먼트 종료/저장 복원/페이즈 이탈에서 override 해제(GRT-062 계열 정리 — 지도 전환 경계에서 반드시 내린다).
   재점등 포락: 각 도착에 `ember_round_presentation` 재점등(B1 의 pickup 포락, `kind="floor"`)을 그 슬롯에 1회.
4. **입력 스킵**: 세그먼트 중 확인 입력(클릭/Enter/Space/게임패드 확인)은 남은 도착을 즉시 확정(override 해제, 포락은 마지막 것만)하고 map_fade_out 으로 점프.
   0.25s 이전 입력은 무시(오입력).
5. **오디오**: 도착마다 기존 큐 재사용 — 후보 `play_starpoint_collect`(픽업과 동일 계열) 또는 사운드작업 등록 큐 중 점등 성격 1개. 새 합성 금지. 전용 충전 SFX 는
   사용자 제공 대기(보고에 "임시 큐 = X" 명시). 루프 아님.
6. **§B3 시각 모델 계약(E1 소비)** — flow(또는 fade state)가 `get_floor_ember_charge_visual_model() -> Dictionary` 를 매 프레임 같은 딕셔너리로 돌려준다(할당 0):
   ```
   active: bool                     # 세그먼트 진행 중
   count: int                       # 지급 수량(클램프 전 요청량이 아니라 실지급량 to-from)
   elapsed_sec: float               # 세그먼트 진입 후 경과
   origin: Vector2                  # 배지 중심(스크린, B2 영수증) — 없으면 명패 rect 우측 중심
   targets: PackedVector2Array      # HUD 줄에서 새로 켜질 슬롯 i 의 불꽃 중심(스크린) count 개, 기존 점등 옆(가까운 슬롯)부터 바깥쪽으로 (rev1 정정: "왼쪽부터" 아님)
   arrival_times: PackedFloat32Array# i 번째 도착 시각 = LEAD + FLIGHT + i*STAGGER
   arrived: PackedByteArray         # 도착 처리됨 플래그(표시 잔액 override 와 동기)
   skipped: bool
   hud_available: bool              # F2 띠가 실제로 그려진 프레임인지(아니면 targets 는 화면 상단 중앙 폴백)
   ```
   E1 이 없을 때의 기본 표현(이 배치 소유): 각 도착 프레임에 HUD 슬롯 점등(override +1 + 재점등 포락). 배지 불꽃은 세그먼트 시작에 사라진다(비행은 E1).
7. **저장/복원 경계**: 세그먼트 중 자동저장 금지(기존 `_request_run_autosave` 는 도착 완료 뒤 — 순서 유지). 세그먼트 도중 복원 스냅샷이 없음을 씰.

## 씰

`tests/fb25_b_floor_ember_charge_smoke.gd`(+ 기존 `ember_run_life_rules_smoke` 확장):
- (a) 수량: 이전 층 전투 0/1/2/3/5 → 2/2/3/4/4; 이벤트 전투 승리 1 + 일반 1 → 3; 같은 node_id 중복 해소 2건 → 1로 계수; 최대치 클램프(7/7 에서 +3 → 실지급 0, count 0 → 세그먼트 길이 0).
- (b) 예고: 전투 승리 커밋 직후 `get_pending_floor_ember_preview().amount` 상승, 지급 뒤 빈 딕셔너리, 복원 왕복 동일.
- (c) 세그먼트: count 2/4 에서 `get_map_transition_duration_sec()` 증가량 = 위 식; count 0 = 불변; arrive_vanish 끝 프레임에 지급 1회·이력 1건, 완료 프레임 재호출 no-op.
- (d) 표시 마스킹: 세그먼트 중간 프레임에 `ember_run_hud_projection` 의 `player_current` 표시값 = from + 도착 수, 종료 후 = to; 스킵 프레임에 즉시 to; 페이즈 이탈 시 override 해제.
- (e) 배지: 렌더 모델에 `floor_ember_preview` 실림, `_draw_fullscreen_floor_guides` 뒤 영수증 `last_floor_ember_badge_anchor.floor == preview.floor`, 현재 층 명패엔 없음.
- 역방향: 수량 식을 상수 2 로 되돌린 사본 (a) RED; override 해제를 뺀 사본 (d) 페이즈 이탈 레그 RED.
- 픽셀(Vulkan 실창 2020×1246·3840×2160): 1F 에서 2F 명패 배지(+2 → 전투 1 더 이긴 뒤 +3) 2장, 세그먼트 중간 1장(HUD 줄 부분 점등), 종료 1장.

## 공통
표준 게이트(접촉 .gd 경고 `-Paths`, headless load, `git diff --check`), CI/pre-push 락스텝. 접촉: run_state·tuning·ending_progress·map_progress·transition_fade_state·
map_overlay_runtime·flow_renderer(위임 ≤10줄)·신규 2파일·hud_projection(F2 산출)·ember_round_presentation. 프레임당 할당 0.

## 보고
항목별 diff 요지, 씰 정/역 라인, 캡처 4장, 세그먼트 길이 표, 임시 오디오 큐 이름, §B3 모델의 실제 키/타입(E1 이 그대로 읽는다), 브랜치 tip SHA·기준 SHA(F2 tip 포함).

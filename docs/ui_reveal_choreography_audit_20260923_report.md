# 화면·패널 전환 연출 조사 보고서 (2026-09-23)

사용자 요청: "연출이 아직 부족하거나 보완해야 할 게 있나". 뒤이은 정정: 여기서 말하는
연출은 **전투 중 TAB 을 누르면 캐릭터 정보창이 즉시 뜨지 않고 구름 연출과 함께 펼쳐지는
것** 같은 화면·패널 개폐 안무다. "게임이 꽉 찬 느낌이 든다."

먼저 쓴 `vfx_presentation_audit_20260923_report.md` 는 전투 이펙트 축(셰이더·파티클·타격감)
이었고 이 요청의 축이 아니었다. 이 문서가 요청에 대한 답이다.

## §0 방법

- 5구역(전투 오버레이 / 탑 진행 / 광장·건물 / 메뉴·부트 / 결과·종료)을 병렬로 훑어
  "사용자 동작 → 화면이 뜬다" 진입점을 전수 열거했다.
- 구역마다 **반증 담당**을 따로 붙여 "연출 없음" 판정을 실제 생산 경로로 다시 읽게 했다.
  공용 페이드·모달 게이트·오버레이 프레임 컨트롤러가 대신 연출해 주는 경우를 걸러내기
  위해서다. 반증에서 판정 30건이 뒤집혔고 **확정 갭은 68건**이다.
- 가장 강한 주장 4건(워프 기둥 사장·설정 페이지 공허 모션·정산판 승패 동일·엔딩 선택
  즉시 확정)은 Claude 가 직접 소스를 읽어 재확인했다.
- 전부 코드 경로 판정이다. 실창 픽셀 캡처는 하지 않았다.

## §1 품질 바: TAB 원장

`scripts/hud/character_info_overlay_opening_fx_presenter.gd` +
`scripts/hud/character_info_overlay_lifecycle.gd` (열림 1.50s / 닫힘 0.90s,
`character_info_overlay_state.gd:121-122`).

| 요소 | 원장의 구현 |
|---|---|
| ① 열림 동작 | 가로 언퍼를(0.03~0.58) 먼저, 세로(0.12~0.76) 나중, 각각 back-out, 0.78 부터 정착 |
| ② 배경 연출 겹 | 승인 구름 PNG 가 실루엣, 결정적 기하가 헤일로 + 모트 18 (뒤 구름 8 · 앞 구름 6) |
| ③ 별도 닫힘 곡선 | 역재생이 아니라 남은 구간을 제곱해 중간점에 접힘이 드러남. 열다 만 상태도 연속 |
| ④ 시계 소유자 | lifecycle 이 animation_time · _closing · 닫힘 시작 시점 · 데드라인을 소유 |

등급: **NONE**(즉시 팝) / **FADE**(알파·색만) / **MOTION**(스케일·슬라이드) / **FULL**(바 수준).

## §2 무엇이 비어 있는가: 패턴 4개

**1. 닫힘이 거의 전부 없다.** 바의 네 요소 중 ③이 가장 드물다. 일시정지·무공 선택·
정산 두루마리·무혼 정산처럼 열림이 좋은 화면조차 확정 프레임에 `active=false` 또는
`animation_time=0.0` 을 함께 써서 칼로 자르듯 사라진다. 열림과 닫힘의 비대칭이 크게 읽힌다.

**2. 시계 소유자가 없다.** 수호령 넘침 선택·통화 툴팁은 파일 전체에 progress/elapsed/delta 가
0건, 초식 툴팁 렌더러(1400줄+)와 초식 교체 크롬은 진행도 인자가 함수 서명에 아예 없다.
애니메이션을 걸 자리부터 없다.

**3. 이미 만들어 놓고 안 쓴다.**
- 광장 워프 기둥 FX 357줄(빔 2겹 셰이더·지면 링·코어 글로우·GPUParticles 2종·펄스 Tween·
  prewarm·teardown)이 완성 상태인데 `plaza_scene.gd:190` `if not _r3_production:` 안에서만
  생성되고 프로덕션은 항상 r3 다. 전투 프리웜 테스트는 이걸 "퇴역"으로 못 박아 두었다.
- 건물 입장·복귀 1.0초 곡선(`plaza_transition_state.gd`)의 유일한 소비자가 r3 에서 호출되지
  않는다. 그 1.0초 동안 간판 글로우 깜빡임까지 멈춘다.
- 설정 페이지 0.18초 grow·슬라이드가 전투 경로에서 죽어 있다. `open_options_page()` 가
  `animation_time` 을 되감지 않아 첫 프레임에 이미 ratio 1.0 이다(`pause_menu_session_state.gd:36-39`).
- 먹 리빌 2.20초 + 제목 셰이더 리빌 1.25초 자산이 전투→메뉴, 전투→캐릭터 선택, 로비→메뉴
  나가기 경로에서 100% 버려진다. 핸드오프 발행자가 부트→메뉴·메뉴→선택 두 곳뿐이다.
- 광장 로딩 커버는 `configure` 가 호출되지 않아 스테인드글라스 원화와 reveal 셰이더가 통째로 죽어 있다.

**4. 같은 계열 안에서 품질이 갈린다.** 수호령 획득 컷인은 FULL 인데 수호령 넘침 선택은
NONE. 신비의 주사위 모달은 윳 낙하 + 부적 먹 겹의 MOTION 인데 형제 융합 모달은 NONE.
무공 강화 "결과"는 2.0초 3비트로 화려한데 강화 "창이 뜨는 순간"은 NONE. 어휘는 이미 있고
적용만 빠졌다는 증거다.

## §3 연출 문제를 넘는 결함 2건

- **엔딩 선택: 오클릭 한 번에 엔딩 루트가 확정된다.** `tower_ascent_flow_ending_progress.gd:796-830`
  은 마우스 모션을 처리하지 않아 호버 피드백이 0이고, 첫 좌클릭이 `choose_ending_route()` 를
  바로 부른다. 확인 단계도 없다. 런의 최대 분기점이다.
- **등정 종료 정산판: 클리어와 패배가 픽셀상 같다.** `tower_ascent_settlement_renderer.gd` 에
  `result_kind` 참조가 0건이다(상태 쪽은 13건). 진엔딩까지 올라간 런과 불씨 전멸이 제목·본문
  문구만 다르다. 게다가 출하 기본 렌더 캡 72 가 `_reduced()` 를 켜서 알파 램프와 숫자
  카운트업도 라이브에서 항상 죽는다.

## §4 가장 값싼 지렛대

원장 presenter 는 전량 static·무할당이고 외부 의존이 이미 승인된 구름 텍스처 하나뿐이다
(`res://assets/sprites/skills/smasher_wheel_vfx/pungun_cloud_puff.png`). 이 파일과 lifecycle 의
열림/닫힘 분리 시계를 **공용 모달 리빌 계약**으로 승격하면, NONE 인 창 대부분이
`panel_scale()` · `presentation_progress()` · 구름/헤일로/모트 겹을 그대로 빌려 쓸 수 있다.
새 셰이더가 없으니 PSO 프리웜 단계도 늘지 않는다.

새 비트맵이 필요한 항목은 따로 있다(Codex 레인, ui-hud-generation):
엔딩 선택·4천왕 연전·가짜 끝 세 판의 한지 크롬과 낙관(현재 평면 사각 + 폴백 폰트),
그립 선택 카드, 광장 6개 건물 실내 방(현재 사이버펑크 네온 절차 방 = 아트 방향 위반),
광장 로딩 커버 원화.

## §5 우선순위 제안

| 순 | 묶음 | 왜 | 비용 |
|---|---|---|---|
| 1 | **공용 리빌 계약 + 매일 보는 4창**: 초식 툴팁 · 일시정지 닫힘 · 무공 선택 닫힘 · 노드 모달 도착 | 빈도 최상위. 초식 툴팁은 가장 자주 여는 창이고 호버가 실제로 쿨타임을 멈추는 모달급인데 연출 0, 색도 남색 박스(어휘 밖). 노드 모달은 매 노드 ~0.53초 검정 후 팝 | 절차, 새 아트 0 |
| 2 | **이미 만든 것 살리기**: 워프 기둥 부활 · 설정 페이지 앵커 · 건물 전환 1.0초 소비자 · 나가기 먹 리빌 핸드오프 | 자산이 이미 있다. 워프 기둥은 퇴역 봉인 테스트 2건 락스텝 갱신 + 수묵 리틴트 필요 | 절차, 새 아트 0 |
| 3 | **무거운 결정 화면**: 초식 교체 5택 · 수호령 넘침 · 무공 강화/교체 모달 · 융합 모달 | 런에서 가장 무거운 선택이 팝한다. 아트 어휘는 이미 맞다 | 절차 |
| 4 | **엔딩·정산 결함**: 엔딩 선택 호버 + 확인 단계 · 정산판 승패 분기 겹 | §3 결함. 오클릭 확정은 연출보다 급하다 | 절차 (크롬은 5 로) |
| 5 | **런 정점 화면 크롬**: 엔딩 선택 · 4천왕 연전 · 가짜 끝 한지 판 | 한 런에 한 번이지만 무게가 최대 | Codex 비트맵 + 절차 리빌 |
| 6 | **광장 결과 연출**: 가챠·강화 결과 | 기대감이 가장 큰 행동인데 6개 시설 결과가 화면 변화 0 + 소리 0 | 절차 |

## §6 확정 갭 전체 (68건)

심각도는 "얼마나 자주 보는가 × 지금이 얼마나 허전한가". 소유자 열은 개폐를 시작하는
첫 파일만 적었다(길면 잘랐다). 우선순위 상위 항목의 근거는 §2·§3 에 파일:줄로 적었다.

### 전투 중 오버레이 (16건)

| 심각도 | 화면 | 등급(열림/닫힘) | 소유자 |
|---|---|---|---|
| 높음 | 초식 툴팁 패널 (스킬 설명 + 이펙트 미리보기) | 열림 NONE / 닫힘 NONE | `scripts/hud/skill_orb_tooltip_overlay_host.gd:8-15 (visible=true)` |
| 높음 | 수호령 넘침 선택 (교체 / 흡수) | 열림 NONE / 닫힘 NONE | `scripts/hud/lingpet_overflow_choice_overlay_host.gd:207-256 (draw), :226 (_draw_hwangyeok_backdrop 상수 0.84), :` |
| 높음 | 초식 교체 대화 (5택) / 수호령 샘터 교체 모달 | 열림 NONE / 닫힘 NONE | `scripts/hud/runtime_perk_unlock_presentation_renderer.gd:216-232 (draw_standalone_unlock_swap_dialog` |
| 높음 | 설정(옵션) 페이지 — 전투 내 경로 | 열림 NONE / 닫힘 NONE (코드상 MOTION 이지만 실경로에서 공허) | `scripts/hud/pause_menu_overlay.gd:607` |
| 높음 | 일시정지 메뉴 메인 — 닫힘 및 판 rect | 열림 MOTION(내용물만) / 닫힘 NONE | `scripts/core/battle_pause_menu_input_router.gd:45-60 (ESC` |
| 높음 | 무공(퍽) 선택 — 닫힘 | 닫힘 NONE | `scripts/characters/runtime_perk_choice_completion.gd:50-61 (build_success_state_update: choice_active=false + ` |
| 중간 | 융합 모달 | 열림 NONE / 닫힘 NONE | `scripts/hud/runtime_perk_overlay_renderer.gd:946 (평면 dim 0.68)` |
| 중간 | 전체화면 탑 지도 오버레이 (M 키) | 열림 FADE / 닫힘 FADE (검은 rect 한 장) | `scripts/core/battle_tower_map_overlay_input_router.gd:16-23, :43-58` |
| 중간 | 머리 위 부채꼴 조준 게이지 + 마우스 추종 화살표 | 열림 NONE / 닫힘 NONE | `scripts/core/battle_active_item_throw_aim_input_router.gd:18-40` |
| 중간 | 서브 대기 라벨 + 강조선 | 열림 NONE / 닫힘 NONE | `scripts/hud/serve_wait_indicator_renderer.gd:37-66 (draw), :162-185 (_draw_player_serve), :187-206 (_draw_boss` |
| 중간 | 그립 스타일 선택 오버레이 — 닫힘 | 열림 FADE / 닫힘 NONE | `scripts/hud/grip_style_selection_overlay.gd:11 (FADE_SECONDS 0.18), :73-88 (update: alpha 누적만), :198-209 (_ope` |
| 중간 | 초식 해금 쇼케이스 판 | 열림 FADE / 닫힘 NONE | `scripts/hud/runtime_perk_overlay_renderer.gd:973 (램프 없는 평면 dim 0.68)` |
| 중간 | 아이템 툴팁 (이름·조작·상태·설명) | 열림 NONE / 닫힘 NONE | `scripts/hud/active_item_hud_interaction_controller.gd:90-96 (_set_hovered_slot)` |
| 낮음 | 통화 툴팁 (황동 테두리 판) | 열림 NONE / 닫힘 NONE | `scripts/hud/ember_top_bar_currency_tooltip.gd:97-103 (resolve_hovered_kind), :137-180 (build_panel_layout), :1` |
| 낮음 | 저장 실패 모달 (재시도 / 돌아가기) | 열림 NONE / 닫힘 NONE | `scripts/core/battle_scene_entry_transition.gd (show_save_failure 경계에서 노드 생성)` |
| 낮음 | 초식 툴팁 튜토리얼 힌트 — 대사 넘김 이음새 | 열림 FADE / 닫힘 FADE (넘김 순간만 컷) | `scripts/hud/skill_orb_tooltip_tutorial_hint.gd:14 (FADE_SECONDS 0.55), :41-52 (update), :92-101 (get_alpha), :` |

<details><summary>반증에서 뒤집힌 판정 6건</summary>

- **설정(옵션) 페이지** — 주장: 열림 MOTION — OPEN_OPTIONS_SECONDS 0.18 ease_out_cubic 으로 판이 grow(-8)→0 확장 + y +14px→0 슬라이드. '작지만 진짜 동작이다' → 실제: 전투 중 실제 경로에서는 그 동작이 한 번도 재생되지 않는다(공허 MOTION). 전투 내 진입은 ESC → 일시정지 본판 → MENU_OPTIONS → _open_options() 뿐이고, 이 경로가 부르는 open_options_page() 는 animation_time 을 건드리지 않는다. _get_options_open_ratio() = ease_out_cubic(clamp(animation_time/0.18)) 인데 본판이 이미 그려진 뒤(최소 11프레
- **신비의 주사위 모달** — 주장: 융합 모달과 함께 '열림 NONE / 닫힘 NONE'. 전체화면 dim 을 상수 alpha 로 한 프레임에 깔고 판을 최종 rect 에 즉시 그린다 → 실제: 주사위 모달의 열림은 MOTION 이고 별도 배경 겹까지 있다(융합 모달과 등급이 갈린다). begin() 이 reset() 으로 _phase_elapsed=0 을 만든 뒤 진입 phase 를 PHASE_ROLLING 으로 두므로, 첫 프레임부터 윳 묶음이 화면 위 -view_size.y*0.24 에서 ease_out_cubic 으로 낙하하고(ROLL_DURATION 2.0s) 3비트 바운스 + 텀블 회전 + 면 순환이 돈다. 배경도 평면이 아니라 phase_e
- **무공(퍽) 선택 카드 3장** — 주장: 열림은 세 개의 alpha 램프뿐이다 … 배경 자체는 한지+수묵을 alpha 로 올려 주므로 어휘는 맞지만 '움직이는 겹'은 없다 → 실제: '움직이는 겹'이 있다. 선택창은 열릴 때마다 20개 부유 티끌 겹을 새로 만들고(build_particles) 활성 틱마다 위로 올려 그린다(update_particles) — 즉 배경에 상시 움직이는 별도 겹이 존재한다. 추가로 절세무공(mythic) 후보가 섞인 판에서는 승인 원화 lightburst + 흐르는 연기(drift) 리빌 겹이 animation_time 에 맞춰 0.20s 로 들어오고 꺼진다. 카드/제목이 alpha 램프뿐이라는 점과 닫힘 NO
- **일시정지 메뉴 메인 (수묵 편집판)** — 주장: 별도 배경 겹(구름·먹·빛)은 없다 → 실제: 별도 배경 겹 스택이 실제로 있다: 승인 한지/지도 비트맵 바탕(pause_system_hwangyeokjeon_map_bg_v1.png) + 먹 워시 헤더 + 상시 회전하는 윤도 다이얼 + 매듭 표식 2개 + 한지 섬유선. 다이얼은 session_state 가 매 프레임 돌리는 main_dial_time 으로 계속 돈다. 다만 이 겹들은 0.20s chrome_alpha 램프만 타고 자체 열림 동작은 없으므로 총 등급 MOTION/NONE 은 유지된다 — 바의
- **트레이 슬롯 채움 피드백** — 주장: pickup_pop_pulse 에 따라 슬롯 rect 가 부풀고 금색 채움이 식으며 사라진다 … 별도 배경 겹은 없지만 이 정도 크기의 피드백엔 과하다 → 실제: 과소 서술이다. 채움 이전에 획득 비행 겹이 따로 있다: 아이콘이 경로를 따라 날아와 슬롯에 착지하고, 착지 전까지 목적지 슬롯은 일부러 '빈 칸'으로 그려져 비행 아이콘이 빈 칸을 채우는 것으로 읽힌다. 실제 시퀀스는 비행 → 착지 → pickup pop 이라 단순 펄스보다 등급이 높다(갭이 아니라 다른 창들이 참고할 사례다).
- **초식 해금 쇼케이스 / 초식 교체 대화 (불확실 — 갭으로 확정하지 않음)** — 주장: (원 판정에 없는 항목) → 실제: 불확실. 두 분기 모두 _draw_particles(canvas, snapshot) 를 부르는데 티끌의 age/position 전진은 choice_active 가 참인 활성 틱에서만 일어난다(update_particles). 선택 확정 후 쇼케이스/교체 구간에서 choice_active 가 내려가면 티끌이 공중에 얼어붙은 점으로 남을 가능성이 있다. is_choice_active() = choice_active OR has_pending_unlock_swap 이

</details>


### 탑 진행 화면 (16건)

| 심각도 | 화면 | 등급(열림/닫힘) | 소유자 |
|---|---|---|---|
| 높음 | 노드 모달 (전체화면 비전투 패널) | 열림 FADE / 닫힘 NONE | `scripts/tower_ascent/tower_ascent_flow_ending_progress.gd:700-704 (_phase=PHASE_NODE_MODAL` |
| 높음 | 무공 강화 인라인 모달 / 무공 교체 모달 | 열림 NONE / 닫힘 NONE | `scripts/tower_ascent/tower_reward_pick_state.gd:560-575 _open_upgrade_modal` |
| 높음 | 엔딩 선택 패널 | 열림 NONE / 닫힘 NONE | `scripts/tower_ascent/tower_ascent_flow_ending_progress.gd:200-218 (target_phase=PHASE_ENDING_CHOICE` |
| 높음 | 4천왕 연전 전환 예고 | 열림 NONE / 닫힘 NONE | `scripts/tower_ascent/tower_ascent_flow_ending_progress.gd:337-353` |
| 중간 | 경로 조준 ROUTE_AIM 플레이필드 (열림만) | 열림 NONE (닫힘은 정정됨: MOTION) | `scripts/tower_ascent/tower_ascent_flow_map_progress.gd:694-751 _enter_route_aim` |
| 중간 | 전체화면 지도 오버레이 (M 토글) | 열림 FADE / 닫힘 FADE(검정 종단 + 하드컷) | `scripts/tower_ascent/tower_ascent_flow_map_overlay_runtime.gd:101-118 begin/close` |
| 중간 | 탑 보상 카드 선택 보드 | 열림 MOTION(stagger 없음) / 닫힘 NONE | `열기=scripts/tower_ascent/tower_reward_pick_state.gd:116-176 start(:160 animation_time=0)` |
| 중간 | 정산 대시보드 (닫힘) | 닫힘 NONE | `scripts/tower_ascent/tower_ascent_flow_ending_progress.gd:746-766 _confirm_run_settlement` |
| 중간 | 샘터 행동 메뉴 / 캡슐 선택 | 열림 NONE / 닫힘 NONE | `scripts/tower_ascent/tower_guardian_spring_presentation_state.gd:323-330 reveal_menu()` |
| 중간 | NPC 대화창 (태극노인 / 각본 이벤트 / 모닥불) | 열림 NONE / 닫힘 NONE | `scripts/tower_ascent/tower_taiji_elder_presentation_state.gd:85` |
| 중간 | 수련 타이밍 게이지 | 열림 NONE / 닫힘 NONE | `scripts/tower_ascent/tower_ascent_node_modal_state.gd:831-847 begin_training_timing` |
| 중간 | 가짜 끝 예고 패널 | 열림 NONE / 닫힘 NONE | `scripts/tower_ascent/tower_ascent_flow_ending_progress.gd:200-218 (PHASE_FAKE_ENDING_TEASER)` |
| 중간 | 첫 지도 오버레이 + 1층 명판 | 열림 FADE / 닫힘 FADE (명패만 FULL) | `scripts/tower_ascent/tower_ascent_flow_runtime.gd:131-150 begin_new_run_map (open_map_overlay + _floor_reveal_` |
| 낮음 | 상점 카드 페이지 전환 | 열림 NONE / 닫힘 NONE | `scripts/tower_ascent/tower_ascent_node_modal_state.gd:1531-1543 change_visible_page` |
| 낮음 | 샘터 기도 결과 (닫힘) | 열림 MOTION / 닫힘 NONE | `scripts/tower_ascent/tower_guardian_spring_presentation_state.gd:108-121 begin_prayer_result` |
| 낮음 | 저장 실패 모달 | 열림 NONE / 닫힘 NONE | `scripts/tower_ascent/tower_combat_save_overlay.gd:117-139 _sync (visible = gate.wait_state in [..])` |

<details><summary>반증에서 뒤집힌 판정 7건</summary>

- **지도 전환 (6비트 타임라인)** — 주장: 실제 픽셀은 draw_circle 두 개(진사색 12px + 금색 테 18px)와 ThemeDB.fallback_font '이동 중' 문자열뿐 — tower_transition_presentation_renderer.gd:37-52 전체가 6줄이다. → 실제: 그 6줄은 MAP_TRANSITION 생산 경로에서 절대 실행되지 않는다. TowerAscentScreenSpaceSurfacePolicy 가 MAP_TRANSITION 7개 세그먼트 전부를 스크린-스페이스로 분류하므로 playfield 패스의 flow_owner.draw() 가 조기 반환하고, _draw_map_transition() 은 도달 불가다. 실제 픽셀은 draw_fullscreen_map → _draw_fullscreen_transition_mark
- **경로 조준 ROUTE_AIM (닫힘)** — 주장: 닫힘 NONE → 실제: 닫힘은 MOTION(사실상 FULL)이다. 표적 접촉 시 1.0초 도착 섬광이 열리고 그 사이 국면이 끝나지 않는다: attack = TRANS_BACK/EASE_OUT 0.16s, release = TRANS_CUBIC/EASE_IN 0.28s~1.0s, radius_scale = TRANS_EXPO, pulse = sin², 16개 입자(초당 잔존 0.24 감속 + 회전 + TRANS_QUAD 크기 붕괴). 섬광이 advance() 로 완주한 뒤에만 _res
- **경로 조준 ROUTE_AIM (열림)** — 주장: tower_ascent_route_serve_runtime.gd 에도 진입 연출 시계가 없다(begin() :71 은 바로 조준 발진). → 실제: begin() 은 진입 시계를 하나 연다: _serve_arm_remaining = TEMP_ROUTE_AIM_ENTRY_ARM_SECONDS(0.35초)로 0.35초간 발사 입력을 무장 해제한다. 다만 이 시계는 어떤 픽셀도 그리지 않으므로 열림 등급 NONE 자체는 유지된다 — 새 리빌을 걸 수 있는 소유자 있는 0.35초 창이 이미 존재한다는 점이 정정 대상이다.
- **정산 대시보드 (등정 종료, 열림)** — 주장: 열림 FADE — 알파 램프 0.25s + 제목 0.15s 늦은 2단 stagger + 숫자 카운트업 0.6s → 실제: 출하 기본 설정에서는 열림이 NONE 이다. _reduced() 가 켜지면 alpha=1.0, title_alpha=alpha, 숫자 t=1.0 으로 리빌 전체가 건너뛰어진다. _reduced() 는 is_fps_cap_lod_active() 를 포함하고 그 임계는 FPS_CAP_LOD_MAX_FPS=72 이며, 기본 render_fps_cap 은 STABLE_MONITOR 로 144→72 / 120→60 / 60→60 을 돌려주므로 전부 72 이하 = LOD
- **전체화면 지도 오버레이 (닫힘)** — 주장: 닫힘은 같은 선형 곡선의 정확한 역재생(별도 곡선 아님). → 실제: 역재생보다 나쁘다. get_fullscreen_fade_alpha() 가 _map_overlay_closing 을 제일 먼저 보고 1.0-progress 를 돌려주는데 progress 는 1.0→0.0 으로 내려가므로 덮개 알파가 0→약 0.94 까지 올라가 화면이 거의 완전 검정이 되고, 같은 update 에서 finished 가 되면 _finish_map_overlay_close() 가 플래그를 지워 다음 알파 읽기가 0.0 으로 툭 떨어진다. 즉 닫힘은 '
- **엔딩 선택 패널** — 주장: 이 국면은 draw_fullscreen_fade 대상도 아니다(battle_scene_drawer.gd:39-45 가 playfield-only 로 분류) / 그리기도 draw_rect 4 개 + fallback_font 문자열 4 개 → 실제: 기전(mechanism) 두 곳이 틀렸다. (1) _draw_tower_ascent_fullscreen_fade 는 활성 탑 흐름의 모든 국면에서 무조건 호출된다(battle_scene_drawer.gd:172); TOWER_PLAYFIELD_ONLY_NONCOMBAT_PHASES(:39-45)는 :1180 의 보스 HUD 억제에만 쓰인다. 결론(알파 0.0)은 get_fullscreen_fade_alpha 의 최종 fall-through 때문에 그대로 유지된다
- **노드 모달 (닫힘) / 경로 조준 (열림)** — 주장: 불투명 노드 모달 화면이 한 프레임에 사라지고 조준 플레이필드가 그 자리에 박힌다. → 실제: 부분 오류. 회화 노드 배경은 설계상 컷을 건너 유지된다: 도착 시 _retain_noncombat_node_background 로 보관된 배경이 ROUTE_AIM 프레임에서 draw_retained_noncombat_node_background 로 계속 그려지고, 전투 표적을 확정할 때만 지워진다. 따라서 화면 전체 하드컷이 아니라 '연속된 회화 배경 위에서 UI 계층만 사라지는 컷' 이다. 열림 등급 NONE 자체는 유지된다.

</details>


### 광장과 건물 (9건)

| 심각도 | 화면 | 등급(열림/닫힘) | 소유자 |
|---|---|---|---|
| 높음 | 황역 광장 외부 전경 (환계도 R3 외부 런타임) | 열림 NONE / 닫힘 NONE | `scripts/plaza/plaza_r3_production_entry_host.gd:139 finish_atomic_reveal` |
| 높음 | 건물 입장 / 복귀 1.0초 정지 화면 | 열림 NONE / 닫힘 NONE (구조상 1.0초 전환은 있으나 소비자가 없음) | `scripts/plaza/plaza_scene.gd:767-771 (_draw 의 r3 조기 return)` |
| 높음 | 오브젝트 확인 패널 (제목 + 설명 + AP + 메시지 + 확인/취소) | 열림 NONE(패널 본체) / 닫힘 NONE — 클릭한 오브젝트 쪽만 0.42초 FADE | `scripts/plaza/plaza_interior_view.gd:531 _open_object_panel (_flare_timer = FLARE_DURATION 0.42, :29)` |
| 높음 | 결과 표시 (NPC 말풍선 메시지 / 거래 금액 플로터) | 거래: 열림 MOTION / 닫힘 FADE — 나머지 6개 시설: 열림 NONE / 닫힘 NONE | `scripts/plaza/plaza_scene.gd:1744 _apply_facility_transaction_outcome (_menu_session.set_message)` |
| 높음 | 워프 기둥 FX (빛 기둥 2겹 + 지면 링 + 코어 글로우 + GPU 파티클 2종 + 펄스 트윈) | 열림 NONE / 닫힘 NONE (완성품이 프로덕션에서 생성조차 되지 않음) | `scripts/plaza/plaza_warp_pillar_fx_host.gd (357줄, 완성품)` |
| 중간 | 거래 UI (플레이어 인벤토리 + 상점 패널 + 툴팁 + 드래그 고스트) | 열림 MOTION(클릭한 오브젝트에만) / 닫힘 NONE | `scripts/plaza/plaza_interior_view.gd:576 _start_shop_click_animation, :592 _finish_shop_click_animation (_trad` |
| 중간 | 판매 확인 모달 ('장착 중인 아이템입니다' + 판매/취소) | 열림 NONE / 닫힘 NONE | `scripts/plaza/plaza_trade_sell_confirm_state.gd:11 open` |
| 중간 | 초식 선택 진입 시 실내 -> 외부 -> 오버레이 한 프레임 교체 | 핸드오프 NONE (오버레이 자체는 corrections 참조: 열림 MOTION) | `scripts/plaza/plaza_scene.gd:1899-1905 (choice_opened -> _close_building_menu(false) + _update_runtime_perk_ov` |
| 중간 | 상호작용 프롬프트 패널 ('건물명  Space') | 열림 NONE / 닫힘 NONE (프로덕션에서 아예 그려지지 않음) | `scripts/plaza/plaza_scene.gd:1323 _draw_overlay_ui (:1334-1340 이 프롬프트 패널)` |

<details><summary>반증에서 뒤집힌 판정 7건</summary>

- **초식(런타임 퍽) 선택 오버레이** — 주장: 열림 NONE / 닫힘 NONE. '오버레이가 통째로 뜬다', presentation clock 은 벽시계 샘플러일 뿐 진입 progress 가 아니다 → 실제: 열림 MOTION, 닫힘도 별도 곡선 있음. 시계 소유자는 runtime_perk_presentation_clock.gd 가 아니라 runtime_perk_state.animation_time 이다. 광장 아카데미 경로가 실제로 그 시계를 0 으로 리셋한다: plaza_academy_transactions.gd:42 open_academy_choice -> runtime_perk_state.gd:1197 -> runtime_perk_choice_open_flow
- **거래 UI (인벤토리 + 상점 패널)** — 주장: 두 인벤토리 패널이 100% 불투명으로 동시에 나타난다 (배경 처리 언급 없음) → 실제: 모달 스크림은 존재한다. build_root_snapshot 이 backdrop_rect = Rect2(ZERO, GAME_SIZE*scale), backdrop_color = Color(0,0,0,0.70) 을 발행하고 draw_root 가 그린다. 즉 거래 창은 화면 전체를 70% 로 눌러 모달로는 읽힌다. 결함은 '눌리지 않는다'가 아니라 '그 스크림조차 progress 없이 한 프레임에 0 -> 0.70 으로 켜진다'는 것이다.
- **거래 UI 열림 클릭 FX (동전 더미)** — 주장: plaza_shop_click_fx_renderer.gd:26-37 = 시트 애니 프레임 + 확장 원 + 역회전 아크 2겹 + 6개 스파클, DEFAULT_DURATION 0.62 → 실제: 그 4겹 중 3겹은 프로덕션에서 한 번도 그려지지 않는다. draw() 는 :23-24 에서 kind == 'coin_pile' 이면 _draw_animation_frame 만 호출하고 즉시 return 한다. 확장 원(:26)·역회전 아크 2겹(:27-28)·6개 스파클(:32-35)은 coin_pile 이 아닌 kind 전용 분기다. 그런데 SHOP_STREWN_SPECS 는 kind 'coin_pile' 단 하나뿐이다(plaza_interior_view.g
- **건물 실내 화면 (PlazaInteriorView)** — 주장: 방 배경 비트맵으로 화면 전체를 불투명하게 덮는다 (6개 건물 공통) → 실제: 상점 단 하나만 비트맵이다. INTERIOR_ROOM_TEXTURE_PATHS 에 키가 'shop' 하나뿐이어서 은행·대장간·가챠·술집·아카데미·수호령상점은 room_backdrop_texture 가 null 이고, _draw_backdrop_texture 가 false 를 돌려주면서 _draw_procedural_background 로 빠진다. 그 절차 배경은 마젠타/시안 네온 간판('BANK','FORGE','GACHA','PUB','SKILL','SPIRI
- **황역 광장 진입 로딩 커버 (스테인드글라스 호스트)** — 주장: 로딩 화면 자체는 진행률 셰이더로 잘 살아 있다 → 실제: 스테인드글라스 원화와 그 reveal 셰이더는 광장 경로에서 아예 렌더되지 않는다. plaza_r3_production_entry_host.gd:244 가 BattleLoadingStainedGlassHost.new() 를 만들지만 그 호스트의 configure(full_texture, mask_texture, font) 를 부르는 코드가 저장소에 없다(전 트리에서 그 스크립트를 참조하는 곳은 이 :7 preload 와 :244 생성뿐). art_rect.tex
- **워프 기둥 FX / 출구 어포던스 + 상호작용 프롬프트** — 주장: 출구존은 Rect2 하나이고 미니맵 점 하나만 찍힌다 / R3 외부 런타임에 포털 하이라이트가 없다 → 실제: '없다'의 범위를 좁혀야 한다. 미니맵은 건물마다 4px 마커를, 출구에 5px 마커를 따로 찍는다(plaza_r3_minimap_canvas.gd:117-122). 월드 쪽도 건물마다 SignEmissive + WindowGlowMask ADD 스프라이트가 있고 건물별 discrete_flicker 로 밝기가 흔들린다(plaza_r3_exterior_retained_host.gd:553-566). 따라서 '건물이 어디냐'는 읽힌다. 실제로 없는 것은 '지금 여
- **초식 오버레이 비행 착지 지점 (불확실 — 갭으로 확정하지 않음)** — 주장: (다른 조사원 미언급) → 실제: runtime_perk_active_unlock_flight.resolve_target 이 BattleViewLayout / Stage1PillarUILayout / SmasherSkillOrbLayout 으로 착지 좌표를 만든다(파일 :7-20). 광장에는 그 전투 HUD 기둥과 스킬 오브가 존재하지 않으므로, 광장 아카데미에서 초식을 확정했을 때 1.86초 비행이 실제로 어디에 착지하는지는 코드 독해만으로 단정할 수 없다. 실창 캡처 없이 갭으로 확정하지 않

</details>


### 메뉴와 부트 (15건)

| 심각도 | 화면 | 등급(열림/닫힘) | 소유자 |
|---|---|---|---|
| 높음 | 메인 메뉴 (제목 화면) 재진입 — 전투 일시정지 '나가기' 경로 | NONE / NONE | `scripts/core/battle_pause_menu_input_router.gd:85-93` |
| 높음 | 설정 오버레이 닫힘 (전투 일시정지 / 메인 메뉴 공통) | NONE | `scripts/hud/pause_menu_overlay.gd:243-247 (close), :628-635 (_close_options_page)` |
| 높음 | 설정 오버레이 열림 — 전투 일시정지 본판 → 설정 페이지 (조사원이 놓친 경로) | NONE / NONE | `scripts/hud/pause_menu_overlay.gd:606-607 (MENU_OPTIONS` |
| 높음 | 캐릭터 선택 화면 재진입 (전투 → 캐릭터 선택) | NONE / NONE | `scripts/core/battle_scene_match_flow_driver.gd:864-866` |
| 높음 | 먹 커버 아래 전투 씬 준비 대기 (이어하기 경로) | MOTION → 정지 / NONE | `scripts/ui/main_menu_scene.gd:386-389, :882-896 (_change_to_saved_run)` |
| 중간 | 설정 오버레이 내용 영역 탭 전환 (소리 ↔ 화면 ↔ 조작 ↔ 언어 ↔ 게임) | NONE / NONE | `scripts/hud/pause_menu_overlay.gd:638-639, :642-655 (_select_options_tab)` |
| 중간 | 메인 메뉴 (제목 화면) 재진입 — 캐릭터 선택 '뒤로' | NONE / NONE | `scripts/ui/character_select_screen.gd:1091-1096 (_go_back)` |
| 중간 | 온라인 로비 진입 (메인 메뉴 → 로비) | NONE / NONE | `scripts/ui/main_menu_scene.gd:371-382 (_on_online_pressed = change_scene_to_file 직행), 단축키 :273-287` |
| 중간 | 메인 메뉴 (제목 화면) 재진입 — 온라인 로비 '뒤로' / ESC | NONE / NONE | `scripts/ui/online_lobby_scene.gd:71-77 (_on_back_pressed = change_scene_to_file 직행), ESC 경로 :32-37` |
| 중간 | 전투 씬 진입 (온라인 매치) + 접속 대기 표현 | NONE / NONE | `scripts/ui/online_lobby_scene.gd:80-104 (:98 change_scene_to_file 직행), 상태 표시 :110-124` |
| 중간 | 종료 확인 대화상자 ('나가시겠습니까?') | NONE / NONE | `scripts/ui/main_menu_scene.gd:464-472 (_open_quit_confirmation = visible=true), 취소 :455-461, 확인 :436-452` |
| 중간 | 세이브 삭제 확인 대화상자 + 삭제 대기 구간 | NONE / NONE | `scripts/ui/main_menu_run_controls.gd:79-82 (open_confirmation = dialog.visible=true), :85-89` |
| 중간 | 잠금 안내 (카드 위 라벨) — 눌렀는데 반응이 없다 | NONE (조사원 주장 FADE 는 오분류) | `scripts/ui/character_select_screen.gd:1086-1088 (_show_locked_character_feedback), :46, :319-320, 표시 :1895-189` |
| 낮음 | 메인 메뉴 (제목 화면) — 부스 리셋 F10 | NONE / NONE | `scripts/core/exhibition_reset_handler.gd:41-56 (request_reset = change_scene_to_file 직행)` |
| 낮음 | 주인공 미리보기 — 교체에서 '나가는 쪽' 스프라이트 | FULL 에 근접, (3) 별도 닫힘 곡선만 결손 | `scripts/ui/character_select_screen.gd:971-984 (preview.modulate = Color(1,1,1,reveal)), :913-925 (_select_inde` |

<details><summary>반증에서 뒤집힌 판정 4건</summary>

- **주인공 미리보기 + 등급 명판 + 이름표 (캐릭터 선택 로스터 교체)** — 주장: 열림 MOTION / 닫힘 NONE — 0.55초 14px 떠오름 + 알파만 있고, 배경 연출 겹은 없으며 나가는 주인공은 그 프레임에 사라진다 → 실제: 바의 4요소 중 3개가 이미 있다. (1) 동작: SWITCH_REVEAL 0.55s rise 14px + smoothstep 알파. (2) 배경 연출 겹: 교체 순간 배경판(backplate)과 만다라가 BACKDROP_CROSSFADE_SECONDS 1.1초 동안 '누적 가중치' 교차 페이드로 갈리고(smoothstep, 완료 프레임 알파 정확히 0), 매화 꽃잎 파티클이 restart 되고, 레일 아트카드는 별도 0.45초 envelope 로 주변 기운(a
- **설정(옵션) 오버레이 — 열림 등급의 경로 의존성** — 주장: 열림 MOTION — 배경 0.15s ease_out_cubic + 패널 0.18s grow(-8px)/slide 14px 가 들어온다 → 실제: 그 MOTION 은 메인 메뉴에서 여는 경로 하나에만 해당한다. animation_time 을 0 으로 되돌리는 함수는 open_main() 과 begin_options() 둘뿐이고(session_state:11-19, :31-34), 전투 일시정지 본판에서 '설정' 을 고르는 경로는 _open_options() → open_options_page() 만 부르는데 이 함수는 animation_time 을 건드리지 않는다(session_state:36-39). 플
- **잠금 안내 (카드 위 라벨)** — 주장: 열림 FADE / 닫힘 NONE — 알파·색만 변한다 → 실제: FADE 도 아니다. 1.4초 타이머가 하는 일은 확인 버튼의 문자열을 '해금 필요' ↔ '아직 해금되지 않음' 으로 고르는 삼항 하나뿐이고, 색·알파·위치·크기 인자는 두 분기가 완전히 동일하다(같은 Color(0.62,0.66,0.74,0.82) / Color(0.055,0.060,0.072,0.94)). 알파 변화가 0 이므로 등급은 NONE 이며, 조사원 본문의 '사실상 NONE 에 가깝다' 가 맞고 등급표가 틀렸다. 갭은 완화가 아니라 한 단계 악화
- **메인 메뉴 (제목 화면) 재진입 — 출발 쪽 '세 번의 하드컷' 일반화** — 주장: 전투에서 메인 메뉴로 갈 때 세 번의 하드컷이 연달아 일어난다 → 실제: 도착 쪽 판정(핸드오프 없음 → main_menu_reveal_effect._ready 가 handoff.is_empty() 에서 즉시 _finish_reveal, 먹 2.20초 + 제목 1.25초 통째 생략)은 모든 경로에서 정확하다. 다만 출발 쪽은 경로마다 다르다: _exit_to_main_menu 는 일시정지 '나가기' 외에도 정산 화면의 run_finish_callback / exit_callback 으로 쓰이므로(match_flow_driver:342

</details>


### 결과와 종료 (12건)

| 심각도 | 화면 | 등급(열림/닫힘) | 소유자 |
|---|---|---|---|
| 높음 | 등정 종료 정산판 (RUN_SETTLEMENT: 패배·RESULT_STANDARD_CLEAR·RESULT_TRUE_ENDING 공용) | 열림 NONE(기본 LOD) / 닫힘 NONE | `scripts/tower_ascent/tower_ascent_settlement_state.gd:36-67(시계 없음), :76-77(confirm)` |
| 높음 | 등정 종료 정산판 승패 동일 렌더 (축하 겹 0) | 차별 연출 NONE | `scripts/tower_ascent/tower_ascent_settlement_state.gd:112-143(build_view_model), :272-288(_settlement_title_ke` |
| 높음 | 가짜 끝 안내판 (FAKE_ENDING_TEASER) | 열림 NONE / 닫힘 NONE | `scripts/tower_ascent/tower_ascent_flow_renderer.gd:2584-2599` |
| 높음 | 엔딩 선택판 (ENDING_CHOICE) | 열림 NONE / 닫힘 NONE (+ 호버 0, 좌클릭 1회 즉시 분기 확정) | `scripts/tower_ascent/tower_transition_presentation_renderer.gd:55-81` |
| 중간 | 연전 전환판 (GAUNTLET_TRANSITION) | 열림 NONE / 닫힘 NONE | `scripts/tower_ascent/tower_transition_presentation_renderer.gd:84-113` |
| 중간 | 라운드 전광판 두루마리 + 승자 스포트라이트 딤 (닫힘) | 열림 MOTION / 닫힘 NONE (구조적으로 fade-out 불가) | `scripts/hud/scoreboard_state.gd:510-511(get_overlay_alpha), :249-287(시계)` |
| 중간 | 무혼 정산 전광판 (victory margin / 불씨 승리 오브) 닫힘 | 열림 FULL / 닫힘 FADE(꽃잎만) | `scripts/hud/scoreboard_state.gd:358-398(petal exit 시계), :629-645(_finish_victory_margin_transform_once)` |
| 중간 | 승리 하이라이트 리플레이 (victory highlight playback) | 열림 FADE(내용만) / 닫힘 NONE | `scripts/core/victory_highlight_renderer.gd:40-43(draw_background), :65-88` |
| 중간 | 보상 카드 선택판 (tower reward pick) | 열림 FADE(층 2개, 카드별 스태거 0) / 닫힘 NONE | `scripts/tower_ascent/tower_reward_pick_state.gd:268(시계 소유), :355-377(draw)` |
| 중간 | 필수 저장 재시도 모달 (required save failure) | 열림 NONE / 닫힘 NONE | `scripts/tower_ascent/tower_combat_save_overlay.gd:150-183(show_required_save_failure/_sync_required_save_failu` |
| 낮음 | 정산 두루마리 결과화면 (stage_clear_result) 전면 딤 + 닫힘 | 열림 MOTION(양호) / 닫힘 NONE | `scripts/ui/stage_clear_result_draw_scene_handler.gd:26` |
| 낮음 | 도전 종료 정산 패널 (defeat_settlement_screen, 레거시/디버그 노출) | 열림 NONE / 닫힘 NONE | `scripts/core/defeat_settlement_screen.gd:31-38(show), :55-58(update), :70-121(draw), :382-387(_dismiss)` |

<details><summary>반증에서 뒤집힌 판정 6건</summary>

- **등정 종료 정산판 (RUN_SETTLEMENT, 패배/클리어 공용)** — 주장: 열림 FADE (0.25s 알파 램프). _reduced() 인 경우에만 연출이 0 = NONE 으로 떨어지는 조건부 결함 → 실제: 조건부가 아니라 출하 기본값이 이미 NONE 이다. _reduced() = _static_hud_lod or is_fps_cap_lod_active() or is_high_refresh_lod_active() 이고, is_fps_cap_lod_active() 는 max_fps > 0 and max_fps <= FPS_CAP_LOD_MAX_FPS(=72) 에서 참이다. 출하 기본 렌더 캡이 72(안정 모니터), 60Hz/60fps 환경도 72 이하이므로 라이브 정
- **엔딩 선택판 (ENDING_CHOICE)** — 주장: 선택지 버튼만은 공용 _draw_node_modal_unified_button 을 타므로 호버/선택 표현은 살아 있다 ('버튼은 규격, 판은 플레이스홀더') → 실제: 호버 표현이 없다. 생산 입력 경로 _handle_ending_choice_input 은 InputEventKey / InputEventMouseButton / InputEventScreenTouch 만 처리하고 InputEventMouseMotion 을 아예 받지 않는다. 드로우는 hover_blend 를 selected_index 로만 만든다(1.0 if selected else 0.0). 따라서 마우스를 올려도 픽셀 변화가 0 이고, 좌클릭 첫 입력이 se
- **보상 카드 선택판 (tower reward pick)** — 주장: runtime_perk_reward_screen_renderer.gd:119-120 의 alpha = animation_time / 0.18 하나가 RuntimePerkTraditionalChrome 배경과 카드 전체를 동시에 켠다 (스태거 0) → 실제: 카드는 그 알파를 쓰지 않는다. _draw_card 가 내부에서 clamp(animation_time / 0.24) * lerpf(0.89,1.0,selection_blend) 를 따로 만든다. 즉 배경 0.18s / 카드 0.24s 두 층으로 60ms 차이가 있다(완전 동시 아님). 다만 카드별 스태거와 진입 스케일/슬라이드는 여전히 0 이고, 선택 카드의 리프트 5.0px·스케일 1.028(160ms)은 _sync_choice_visual_selection
- **이어하기 기회의 보석 화면 (defeat continue)** — 주장: 열림 FADE (reveal 베일 걷힘 + 옥빛 블룸/wake 버스트) → 실제: 열림이 알파만이 아니다. draw_entry_reveal_glow 가 블룸 반경을 min(w,h)*(0.23+0.08*inverse) 로 줄이고 wake 버스트 반경을 min(w,h)*(0.19+wake*0.08) 로 키운다. 즉 배경 겹에 실제 스케일 모션이 있다. '보석/헤더/푸터가 reveal 인자를 안 받아 크로스페이드' 라는 지적 자체는 코드대로 맞으므로 정확한 표기는 '배경 MOTION + 내용 크로스페이드' 다. FADE / MOTION 경계라 등급
- **라운드 전광판 두루마리 (닫힘)** — 주장: 총시간 도달 시 :283-287 에서 두루마리·딤·점수판·꽃잎이 한 프레임에 전멸 → 실제: 일반 라운드 스크롤에는 꽃잎이 애초에 없다. 진달래 꽃잎·축하 겹·백플래시·승자 조명은 모두 player_stage_clear(= is_match_won) 게이트 안에서만 그려지므로 라운드 종료 프레임에 사라지는 것은 두루마리·스포트라이트 딤·점수판이다. 또 최종 승리 프레임은 :277-286 의 _final_victory_handoff_pending 이 스크롤을 정착 상태로 붙잡아 :283-287 컷을 타지 않는다. 닫힘 NONE 이라는 판정 자체는 확인됨.
- **정산 두루마리 결과화면 (stage_clear_result, 열림)** — 주장: 열림 MOTION: 0.18s 호흡 + 0.95s 세로 언퍼를 + source rect 크롭 + 그림자 타원 + 내용 알파 → 실제: 핸드오프가 하나 더 있다. 전리품 상자 겹의 전역 알파가 언퍼를 진행에 맞춰 1.0 -> 0.04 로 빠진다(get_box_global_alpha). 즉 상자에서 두루마리로 넘기는 실제 크로스페이드가 존재해 이 구역에서 유일하게 '앞 비트와 이어지는' 열림이다. 전면 딤 알파 램프 부재와 닫힘 NONE 지적은 그대로 맞다.

</details>

# 지시문 피드백23 배치 A — UI 소수리 4건: 캐릭터 선택 폰트 확대·수호령 카드 성급 테두리 제거·활주구슬 벽 간격·NPC 대화 화면 클릭 (Codex)

발행: 관제탑 2026-09-06. 원문: `피드백23.hwpx` 1·4·9·10 (정본 텍스트는 hwpx, PDF 동일). 참조 이미지 `D:/tmp/fb23_ref/image{1,4,7,8}.png`.
기준 HEAD: 발행 커밋의 부모. 격리 워크트리 신규 `codex/fb23-a-ui-small-fixes-20260906`.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 **커밋** 후 보고. 완전 체크아웃 + 형제 트리 임포트 캐시 씨딩.

## A1 — 캐릭터 선택 화면 폰트 전반 확대 (원문 1)

원문: "텍스트들이 전반적으로 폰트 크기가 너무 작다. 키우되 박스를 이탈하거나 정렬이 엉망이 되지 않게".

관제탑 확정 현황 (`scripts/ui/character_select_screen.gd`·`character_live_preview.gd`·`character_select_layout.gd`):
- 뷰포트 2020×1246 `canvas_items` 스트레치, 화면 전용 배율 없음. 모든 크기는 디자인 px 리터럴.
- 로스터 이름 18(:1554, 카드 폭 절반에서 시작, **맞춤 없음**) · 역할 태그 10→9 말줄임(:1563, :1595-1605) · 선택 캐릭터 이름판 34/compact 24
  (`character_live_preview.gd:1959`) · 클래스 칩 11 · 라틴/소속 11 · 설명 14 두 줄 21px(:1998, :2020) · 우측 레일 "정보" 섹션 14 / 라벨 12 /
  값 14→11 맞춤(:55-57, :2064-2092; 행 26/44px, `rows_band` 가 Live2D 아트 카드 높이를 **깎는다** :2071-2077) · 대표 스킬 헤더 12 ·
  툴팁 제목 17/메타 12/설명 13(:1946-1980) · 언어 버튼 15→11 맞춤(:2652) · 리그 탭 16(폭<100 이면 10, **맞춤 없음** :2475) ·
  확인 버튼 20→11 맞춤(:2463) · 뒤로 15→11.

지시:
1. 목표 배율 **약 +20~25%**. 권장 시작값: 로스터 이름 18→22, 이름판 34→40(compact 24→28), 설명 14→17(줄 간격 비례), 레일 섹션 14→17,
   라벨 12→14, 값 14→17(맞춤 하한 12), 대표 스킬 헤더 12→14, 툴팁 제목 17→20/설명 13→15, 언어 15→18, 리그 탭 16→19, 확인 20→24.
   실측으로 조정하되 **어느 항목도 현재보다 작아지면 안 된다**.
2. 맞춤이 없는 두 곳(로스터 이름, 리그 탭)에 실측 폭 기반 축소(하한 있음) 또는 말줄임을 넣는다. 역할 태그처럼
   `measured_text_width` 계열을 재사용. 7로케일(ko/en/zh/ja/es/pt-BR/ru) 최장 문자열로 검사.
3. 우측 레일: 값 폰트가 커지면 행 높이 26/44 를 같이 올리고, `rows_band` 증가가 Live2D 아트 카드를 얼마나 깎는지 실측해 아트 카드
   최소 높이를 지키는 쪽으로 배분(정보 행 수 감소가 필요하면 GRT-021 방식으로 통째로 끄고 보고).
4. 설명 두 줄 밴드(`available_height`)와 이름판 좌측 6% 시작점은 유지. 설명이 2줄을 넘으면 폰트 하한 15 까지만 내려간다.
5. 씰: 캐릭터 선택 화면 실제 draw 경로로 7로케일 × 5캐릭터 × 데스크톱/모바일(<980) 레이아웃에서 모든 텍스트 rect 가 컨테이너
   rect 안에 들어옴을 단언하는 스모크 신설(폭·베이스라인). 역방향: 맞춤 제거 시 ru 로스터 이름이 카드 밖으로 → RED.
6. 캡처: 2020×1246 before/after 쌍(ko, ru), 모바일 폭 1장, 툴팁 hover 1장. UI-009 검수(겹침·이탈 0).

## A2 — 전투 수호령 스킬카드 "1성" 파란 테두리 제거 (원문 4)

관제탑 확정: `scripts/stages/common/lingpet_rail_card.gd:542-568 _draw_level_badge` — :559 어두운 채움, **:560 `draw_rect(badge_rect,
accent(0.333,0.855,1.0), false)` 외곽선**, :561-568 성급 텍스트. UI-008(맨 외곽선 금지) 위반 사례.

지시: :560 외곽선을 제거하고 채움+텍스트만 남긴다(채움 알파는 글자 가독 유지 범위에서 조정 가능, 새 외곽선 금지). 씰
`feedback19_guardian_star_compression_smoke.gd:703-709`(38×12 카드 포함 판정) GREEN 유지 + 소스에 accent 외곽선 draw_rect 가
없음을 단언(역방향 RED). 캡처 1장(760×750 실전 레일 카드 확대).

## A3 — 보스/플레이어 활주구슬이 플레이필드 오른쪽 벽에 붙어 있음 (원문 9)

관제탑 확정: `scripts/hud/stage1_pillar_ui_layout.gd:46 right_center_x = game_offset.x + game_size.x + (PILLAR_UI_SIDE_MARGIN(25) +
PILLAR_ORB_RADIUS_BASE(55)) * scale`. 벽~구슬 좌단 간격 = 25×scale(2020×1246 에서 41px). 두 구슬(:47-54) 같은 x. 기둥 폭은
2020×1246 에서 약 378px, 구슬 지름 183px 이므로 우측 여유 약 150px.

지시:
1. `PILLAR_UI_SIDE_MARGIN` 25 → **50** 을 기본값으로 실측(간격 2배). 기둥 안 다른 요소(기력구슬·활주 토큰·초상·퍽 HUD 게이지)가
   같은 열을 쓰면 **함께** 이동해 세로 정렬을 유지하고, 우측 기둥 아트 무늬와 겹치지 않는지 캡처로 확인. 1456×1086 등 좁은
   창에서 기둥 밖으로 나가지 않도록 `min(여유, 50)` 클램프.
2. 씰 갱신: `backlog_ei2_dash_orb_state_atlas_smoke.gd:289-299` 하드 등식(1420,835)/(1420,235) 을 레이아웃 파생값으로 교체,
   `reactive_pillar_portrait_smoke`·`feedback16_t2_perk_hud_layout_smoke` GREEN(겹침 0). 역방향: 마진 25 복귀 시 신설 간격 단언 RED.
3. 캡처: 2020×1246 before/after(상단 보스 구슬·하단 플레이어 구슬 모두 보이게), 1456×1086 1장.

## A4 — NPC 대화창 밖을 클릭해도 대화 진행 (원문 10)

관제탑 확정: 세 대화 표면 모두 press-arm/release-confirm 이 **대화창 rect 안**일 때만 진행한다.
`tower_rpg_dialogue_state.gd:15 DIALOGUE_BOX_RECT(48,520,664,170)` → `get_input_rect`; 히트: 스크립트 이벤트
`tower_scripted_event_presentation_state.gd:122-137`, 태극노인 `tower_taiji_elder_presentation_state.gd:175-197`, 모닥불
`tower_campfire_presentation_state.gd:190-212`; 입력 라우팅 `tower_ascent_flow_node_progress.gd:740-774 / 660-680 / 565-600`
(키 ENTER/SPACE 는 rect 무관). 렌더러는 히트 없음.

지시:
1. 세 표면의 마우스/터치 진행 판정을 "화면 어디든 press → release" 로 넓힌다. 단 **선택지·카드·버튼 rect 위 클릭은 그 요소가
   먼저 먹는다**(스크립트 이벤트 최종 선택지, 태극노인 카드/예·아니오, 모닥불 액션 행) — 대화 타이핑 중이라도 그 요소 위
   클릭이 대화를 넘기지 않게 한다. ESC/키 동작 불변. press 와 release 가 다른 요소에 걸치면 진행하지 않는다(드래그 오작동 방지).
2. 씰: 세 표면 각각 생산 입력 경로(`BattleSceneInputController` → node_progress)로 (a) 창 밖 클릭 → typing 스킵 → 다음 줄 → 완료,
   (b) 선택지 rect 위 클릭은 대화 미진행, (c) press 안/release 밖 미진행. 역방향: rect 게이트 복원 시 (a) RED. 기존
   `tower_scripted_event_dialogue_line_smoke`·태극노인/모닥불 대화 씰 GREEN.
3. 캡처 1장(창 밖 클릭 직후 다음 줄).

## 공통
표준 게이트 전체(접촉 .gd 경고 스캔, headless load, diff --check), CI/pre-push 락스텝, 7로케일 카피 동기화(새 문구 없음 예상).
접촉 파일에 타 세션 WIP 가 있을 수 있다(character_select_screen 계열·pillar 계열) — 최소 헝크.

## 보고
항목별 diff 요지, 씰 정/역 라인, 캡처 목록(A1 4장+, A2 1, A3 3, A4 1), 브랜치 tip SHA·접촉 경로.

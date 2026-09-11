# 지시문 피드백24 배치 D — UI/HUD 크롬 리디자인 3건: 좌측 필러 스킬카드 트레이·보유 무공 프레임 / 메인 메뉴 확인 대화상자 / 현재무공 강화하기 패널·계속하기 버튼 (Codex imagegen)

발행: 관제탑 2026-09-11. 원문: `피드백24.hwpx` 6·8·21. 참조 `D:/tmp/fb24_ref/image{4,7,12}.png`, 색인 `docs/feedback24_review_and_batch_index.md`.
기준 HEAD: 발행 커밋 이후 최신 HEAD. 격리 워크트리 신규 `codex/fb24-d-ui-chrome-20260911`.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 **커밋** 후 보고(후보 PNG·프롬프트·소스 포함). 완전 체크아웃 + 형제 트리 임포트 캐시 씨딩.
아트 레인: Codex 내장 imagegen. 스킬 `.claude/skills/ui-hud-generation/SKILL.md`. 후보 승인 → 배선 순서. 규율: UI-008(맨 외곽선 금지),
★[[reference_hud_empty_slot_form_not_alpha]](빈 자리는 알파가 아니라 형태로), 부분 상태 캡처 필수.
이미 있는 환격전 크롬을 **먼저 재사용**: 통일 버튼 9패치 `scripts/ui/hwangyeok_unified_button_drawer.gd`
(`assets/ui/unified_buttons/hwangyeok/v1/*` primary/secondary × idle/hover/pressed), NPC 대사 패널/명판(`assets/ui/npc_dialogue_chrome`),
수호령 부화 모달 크롬(`assets/ui/hud/guardian_hatch_modal_chrome_imagegen_v1.png`), 상단 미니판 프레임(`assets/ui/hud/scoreboard_top_mini_hwangyeok_frame_v1.png`).

## D1 — 좌측 필러: 보스 스킬카드 트레이 + 좌상단 보유 무공 프레임 (원문 6)

관제탑 확정:
- 보스 스킬카드(image4 하단 3장 세로 스택): 공용 스펙 `scripts/stages/common/boss_skill_card_hud_spec.gd`(카드 38×12 원본 단위, 간격 2, 우측 여백 3,
  좌측 띠 주사색), 스테이지별 렌더러 9종(`stage1_dalji/gaksital/pododaejang`·`stage3`·`stage4_ponk`·`stage5_hongryun`·`stage6_tetriser`·
  `stage7_akamu`·`stage8_minotaur` `_boss_skill_hud_renderer.gd`)이 각자 `draw_rect` 로 카드 바탕·테두리를 그린다(dalji `:182-216`).
  카드 아트 자체(스테이지별 비트맵)는 이미 있다 — **감싸는 트레이(받침·테두리·모서리 장식)** 가 없다.
- 보유 무공 스트립(image4 좌상단 2칸): `scripts/hud/runtime_perk_hud_strip_renderer.gd:395-420` — 셀 = 어두운 `draw_rect` 채움 + 계열색
  외곽선(UI-008 위반 사례) + 아이콘. 통화 띠 아래 `TOP_MARGIN_BASE 52` 에서 세로 스택.

지시:
1. **트레이** imagegen 1장(9패치 가능한 세로 트레이: 상단 캡·반복 몸통·하단 캡, 먹/금/단청 소량, 카드 3~5장 수용, 필러 폭 안에서 우측 정렬).
   9 렌더러의 카드 바탕 `draw_rect` 는 트레이가 대신하고, 카드 테두리(활성 맥동·준비 녹·충전 노랑)는 **채움 발광**으로 바꿔 UI-008 준수.
   공용 드로어 1개를 `boss_skill_card_hud_spec.gd` 옆에 두고 9 렌더러가 호출(9곳 복제 금지). 트레이 rect 는 스펙에서 파생(카드 수·간격).
2. **보유 무공 프레임** imagegen 1장(정사각 메달 소켓 9패치 또는 원형 받침 + 빈 소켓 형태): 셀 배경·소켓, hover 발광은 채움. 빈 슬롯은
   형태(받침)로만 — 저알파 복제 금지. 기존 활성 FX(`runtime_perk_hud_activation_fx_host`)와 겹침 검사.
3. 프리웜: 두 텍스처를 필러 HUD 프리웜 목록에(`stage1_pillar_ui_renderer` 계열이 쓰는 로더). 드로우 핫패스 로드 금지.
4. 씰: 트레이 rect ⊂ 필러 rect(2020×1246·1456×1086), 카드 3/5장 시 트레이 높이 파생, 스트립 셀 ∩ 통화 띠 = ∅, 소스에 accent 외곽선
   `draw_rect(..., false)` 부재. 역방향: 트레이 높이 상수 고정 사본에서 5장 RED.
5. 캡처: 2020×1246 좌측 필러 before/after(카드 3장·5장, 무공 0/1/2칸 부분 상태), 1456×1086 1장.

## D2 — 메인 메뉴 확인 대화상자 리디자인 + 세로 정렬 (원문 8)

관제탑 확정: 템플릿 `scenes/main_menu.tscn:301-377 QuitConfirmOverlay/DialogPanel`(PanelContainer + StyleBoxFlat, 460×220, 24 마진, VBox 간격 22,
버튼 150×62 StyleBoxFlat). `main_menu_run_controls.gd:32-42` 가 이를 `duplicate` 해 새 여정 대화상자로 쓰며 패널을 **800×280** 으로 늘린다 —
`DialogVBox` 가 상단 정렬이라 문구·버튼이 위로 쏠린다(image7). 문구 키 `main_menu.new_journey_prompt`/`main_menu.new_journey`/`main_menu.cancel`.

지시:
1. 정렬: `DialogVBox.alignment = ALIGNMENT_CENTER`(또는 `size_flags_vertical = SIZE_SHRINK_CENTER`) — 템플릿에 넣어 종료 대화상자도 같이 고친다.
   패널 크기는 내용 기반(`custom_minimum_size`)으로 바꾸고 run_controls 의 ±400/±140 하드 오프셋은 최소 폭만 남긴다.
2. 크롬: 패널 = 환격전 먹지/금테 9패치(imagegen 1장, 또는 NPC 대사 패널 크롬 재사용 판단 후 보고), 버튼 = 통일 버튼 v1 PNG 를
   `StyleBoxTexture`(9패치) 로 `normal/hover/pressed/focus` 에 매핑(예/새 여정 = primary, 아니오/취소 = secondary). 폰트·외곽선 현행.
   `main_menu_settings_registry`·`_make_touch_start_clear_style` 등 다른 메뉴 스타일은 손대지 않는다.
3. 게임패드 포커스 표시(focus 스타일)는 채움 발광 텍스처로(외곽선 금지).
4. 씰: 두 대화상자에서 PromptLabel/ButtonRow 의 세로 중심이 패널 중심 ±6px(7로케일 최장 문구 포함), 버튼 StyleBoxTexture 텍스처 존재.
   역방향: alignment 복귀 시 중심 편차 RED.
5. 캡처: 2020×1246 새 여정·종료 대화상자 각 1장(ko), ru 1장, 게임패드 포커스 1장.

## D3 — 승리 보상: "현재무공 강화하기" 패널 + "계속하기" 버튼 (원문 21)

관제탑 확정: 패널 rect `scripts/tower_ascent/tower_reward_pick_upgrade_layout.gd:54/:104 REFERENCE_PANEL_RECT`, 띠·슬롯 `runtime_perk_overlay_renderer.gd:2760-2800`
(`draw_rect` 채움/외곽선), 슬롯 6칸(image12: 빈 칸 = 어두운 사각 + ◇), 우측 정보 박스("선택 대기/무공 골드/슬롯"). 계속하기
`:2895-2928` = `draw_rect` 채움+테두리+`draw_string`(18px). 통일 버튼 드로어는 같은 파일이 이미 preload 한다(다른 버튼에 사용 중).

지시:
1. 계속하기 = `hwangyeok_unified_button_drawer.draw_chrome`(primary, idle/hover/pressed, 비활성은 채도 다운) 로 교체. 좌측 상태 문구
   ("카드를 여러 장 살 수 있습니다") 위치 유지. 폰트 크기 18→22 실측.
2. 패널 = imagegen 9패치 1장(가로 긴 먹지 두루마리/현판 계열, 카드 종이 `RuntimePerkTraditionalChrome` 와 같은 팔레트) + 슬롯 소켓 1장
   (원형 메달 받침, 빈 칸은 받침 형태로; ◇ 글리프 제거). 우측 정보 박스는 패널 안 명판 형태. 제목 "◆ 현재무공 강화하기" 는 현판 라벨.
3. 히트 rect·선택 강조(`_draw_tower_reward_upgrade_current_highlight :3761`)·승인 모달(:3409)·화살표/체크(:4312/:4331) 는 배치 위치 불변,
   강조는 채움 발광. 배치 B-B5 가 같은 파일의 제목 y 를 만진다 — 그 함수(`_fit_tower_reward_title_position`)는 건드리지 않는다.
4. 프리웜: 퍽 오버레이 크롬 프리웜 경로(`_traditional_ornament_atlas_texture` 와 같은 자리)에 등록.
5. 씰: 패널 9패치 텍스처 존재·프리웜 포함, 슬롯 rect 6칸이 패널 안, 계속하기 chrome 라우트 == `unified_nine_patch`(폴백 아님).
   역방향: 텍스처 경로 오타 사본에서 라우트 `procedural_fallback` RED.
6. 캡처: 2020×1246 승리 보상 전체 before/after(슬롯 2/6·0/6 부분 상태), 계속하기 hover 1장.

## 공통
표준 게이트(접촉 .gd 경고 스캔 `-Paths`, headless load, `git diff --check`), CI/pre-push 락스텝, 7로케일(신규 문구 없음 예상).
접촉 파일 `runtime_perk_overlay_renderer.gd`·`stage1_pillar_*` 에 타 세션 WIP·배치 B 접촉이 있다 — 최소 헝크, 함수 단위 보고.
PNG 는 LFS 규칙·포인터/실바이트 동반, 헤드리스 `--import` 금지(에디터 포커스 재임포트 폴링).

## 보고
후보 시트(D1 2·D2 1~2·D3 2) 경로·프롬프트, 승인 대기 표시, 배선 diff 요지, 씰 정/역, 캡처 목록(D1 5·D2 4·D3 3), 브랜치 tip SHA.

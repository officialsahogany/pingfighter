# 지시문 피드백23 배치 D — 비트맵 크롬 3건: 지속형 게이지바 통일 크롬·초식 교체 UI·층 제목 명판 (Codex imagegen + 배선, 관제탑 미술 방향)

발행: 관제탑 2026-09-06. 원문: `피드백23.hwpx` 2·6·11(명판). 참조 `D:/tmp/fb23_ref/image2.png`(현행 게이지), `image6.png`(**초식 교체
사용자 목업 = 정본 레퍼런스**), `image9.png`(**층 제목 사용자 목업 = 정본 레퍼런스**).
기준 HEAD: 발행 커밋의 부모. 격리 워크트리 신규 `codex/fb23-d-bitmap-chrome-20260906`.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 **커밋** 후 보고. 완전 체크아웃 + 형제 트리 임포트 캐시 씨딩.
레인: 픽셀 = imagegen(`.claude/skills/ui-hud-generation/SKILL.md` 절차, **Codex 내장 imagegen**으로 생성, 누끼·알파 검수) → Codex.
Gemini 는 imagegen 이 불가한 예외 상황에만 쓰고 그 사실을 보고에 남긴다(사용자 결정 2026-09-07). FLUX 금지 불변. 미술 방향·팔레트·
승인은 관제탑(Claude). 후보는 `docs/art_candidates/feedback23_d_*/` 에 소스·알파·QA 프리뷰로 보존하고 승인 전 런타임 승격 금지
(후보 → 관제탑 판정 → 승격 배선 순서. 후보 캡처가 오면 관제탑이 회신한다).

## 공통 미술 방향 (환격전 = 먹·한지·금박·옥·주사)
- 바탕: 한지 질감(따뜻한 상아 `#efe3c8` 계열) 또는 흑단 옻칠(`#151a1f` 계열) 두 계열 중 화면 성격에 맞게. 테두리: 금박 이중선 + 모서리
  회문(回文) 장식, 옥(청록 `#3fd3bd`) 포인트 1~2곳, 주사(`#b3372c`) 인장 1곳 이하. 먹 번짐·구름 문양은 배경 저채도로.
- 알파: 완전 투명 여백을 가진 9-patch 또는 고정 비율 플레이트. `#ff00ff` 크로마 원본 보존, 프린지 검수(어두운/밝은 배경 프리뷰).
- 통일 버튼 v1·합일 모달·부화 UI 크롬과 같은 세대감(금박 두께·모서리 장식 언어 일치).

## D1 — 지속형 게이지바 통일 크롬 (원문 2)

원문: "경신보·건곤환문 같은 지속형 초식 게이지바도, 액티브 아이템 흡인진·금강결계 같은 지속형 게이지바 UI 도 환격전 스타일로".

관제탑 확정 현황:
- 위치: 플레이필드 **우하단**(x≈594, y≈722, 위로 스택). 공용 행 배정기 `scripts/hud/horizontal_timer_gauge_stack.gd`(`claim_rows`).
- 그리기 소유자는 **한 곳이 아니다**: 액티브 아이템 7종 `scripts/items/active_item_timer_gauge_renderer.gd`(:58~:538, 본문 복붙,
  `DURATION_GAUGE_*` 비트맵 크롬 v1 `assets/ui/hud/active_item_duration_gauge_frame_imagegen_v1.png` FB16 T5 9/1, 텍스처 있으면 절차
  프레임 생략·행 span 2) / 초식·퍽: 경신보 `characters/smasher_recovery_renderer.gd:504-563`, 건곤환문 `smasher_warp_gate_presentation.gd
  :654-688`(170×14, 눈금 없음), `smasher_cleanse_renderer.gd:234`, `smasher_wheel_state.gd:1047`, `dalji_vision_chosik_renderer.gd:91`,
  `runtime_perk_hyeonmun_charyeok_renderer.gd:16`, `viper_skill_timer_gauge_renderer.gd`(:168/:188 공용 헬퍼), `horn_strawberry_timer_gauge
  _renderer.gd`, `mythic_item_armor_field_renderer.gd:128`, `mythic_item_field_effect_renderer.gd`. 디스패치 `battle_playfield_effects_drawer
  .gd:625-685`, `active_item_runtime_render_facade.gd:318-384`.
- 공통 기하 `TIMER_BAR_SIZE(150,12)`·`MARGIN(16,28)`·`SPACING 18` 이 8개 파일에 중복. 초식 바는 비트맵 경로 0.
- 씰: `feedback16_t5_active_item_duration_gauge_smoke`(SHA·채널 rect·행 span), `horizontal_timer_gauge_stack_smoke`, 각 렌더러 씰
  (recovery/cleanse/warp/viper/adversity/hyeonmun/active_item facade 계열).

지시:
1. 먼저 현행 v1 크롬을 실창 캡처(금강결계·흡인진 활성)로 관제탑에 보고 — 관제탑이 v1 유지/v2 재생성을 판정한다. v2 가 필요하면
   공통 미술 방향으로 후보 2~3안(좌측 아이콘 소켓 + 긴 채널 + 눈금은 채널 안쪽 금박 점으로) 생성 → 승인 후 승격.
2. **공용 드로어 신설** `scripts/hud/sustained_timer_gauge_drawer.gd`(가칭): 입력 = 행 인덱스·비율·아이콘/라벨·팔레트 키(스킬별 색은
   채움 색만 다르고 크롬은 같다). 액티브 아이템 7종 + 초식/퍽 10곳이 전부 이 드로어를 호출하도록 치환(복붙 본문 제거). 행 span·
   스택 간격은 배정기와 한 곳에서. 정적 HUD LOD 에서는 글로우만 내리고 크롬은 유지.
3. 프리웜: 텍스처는 부트 워밍업 플랜에서 1회 로드, draw 경로 로드 0(GRT-003/004). 매 프레임 비용은 현행 이하(스택 3행 활성 기준
   draw 호출 수 표로 보고, GRT-043).
4. 씰: 신설 `sustained_timer_gauge_unified_smoke` — 17 호출처가 공용 드로어 route receipt 를 남김(각 1), 행 배정 불변, 비율 0/0.5/1
   채움 rect, 정적 LOD 분기. 기존 렌더러 씰 GREEN(기하 상수 참조로 갱신). 역방향: 한 호출처를 옛 절차 본문으로 되돌리면 receipt 부재 RED.
5. 캡처: 경신보+금강결계+흡인진 동시 3행(760×750·2020×1246), 정적 LOD 1장, 7로케일 라벨 1장.

## D2 — 초식 교체 UI 리디자인 (원문 6, 레퍼런스 image6)

관제탑 확정 현황: 렌더 `scripts/hud/runtime_perk_overlay_renderer.gd:5608 draw_standalone_unlock_swap_dialog` → `:5653
_draw_unlock_swap_dialog`(패널 draw_rect+금선 :5661-5663, 카드 draw_rect 쌍 :5680-5681, 선택 = 맨 외곽선 펄스 — UI-008 위반), 아이콘
`runtime_perk_icon_renderer.draw_icon`. 레이아웃 정본 `scripts/characters/runtime_perk_unlock_swap_layout.gd`(카드 184×116, 간격 14,
패널 높이 292, `get_option_rects`/`get_index_at` = 히트 정본). 호스트 `guardian_spring_chosik_swap_overlay_host.gd`(문구 주입), 입력
`runtime_perk_modal_input.gd:154`(Enter/Space/Z 확정, Esc/X 취소, 좌클릭 press 히트). 씰 `runtime_perk_unlock_swap_layout_smoke`(rect 핀),
`_flow_`, `runtime_perk_modal_input_smoke`, `unlock_showcase:271-283`, `unlock_choice_apply`, `gamepad_navigation`,
`tower_guardian_spring_slot_and_prayer_smoke:457,591`, `battle_overlay_input_priority_preservation:847`, `battle_intro_first_draw_cache_seal:174`.

레퍼런스 해석(image6): 한지 두루마리 패널(먹 산수 저채도, 우측 매화·노리개, 좌측 소나무·정자), 상단 붓글씨 제목 "초식 교체" + 주사
인장, 부제 "새 초식: …" 얇은 금선 위, 정사각 슬롯 5개(한지 카드, 모서리 회문, 원형 옥테 아이콘 소켓, 아래 이름), 선택 슬롯 = 금박
테두리 발광 + 하단 꽃 장식, 하단 "Enter 선택, Esc 취소".

지시:
1. imagegen 후보(패널 배경 1장 16:7 근처, 슬롯 카드 9-patch 또는 고정 카드 1장, 선택 발광 오버레이 1장, 아이콘 옥테 소켓 1장). 제목은
   **라이브 텍스트**(7로케일) — `assets/fonts/NanumBrushScript-Regular.ttf`(OFL 동봉) 를 ko/ja/zh 에, 나머지 로케일은 기존 제목 폰트.
   주사 인장 "환격전" 은 비트맵 장식으로 허용(문구 고정).
2. 승인 후 배선: `_draw_unlock_swap_dialog` 의 draw_rect 들을 페인티드 크롬으로 교체, 선택 표시는 발광 오버레이(외곽선 금지 UI-008).
   레이아웃 상수는 **패널 자산의 실측 inner content rect** 에서 파생(UI-009) — 카드 rect·히트 rect 정본은 그대로 layout 소유.
   슬롯 수 3~6 가변 대응(간격 재계산). 아이콘은 소켓 안 원형 클립.
3. 프리웜: 부트 워밍업(`battle_boot_warmup_plan.gd:117` 호스트 워밍)에서 텍스처 로드. 콜드 진입 0 스톨.
4. 씰: `runtime_perk_unlock_swap_layout_smoke` 를 inner rect 파생값으로 갱신, 신설 레그 = 크롬 route receipt·선택 발광 receipt·7로케일
   제목/이름 폭 맞춤·슬롯 3/5/6 레이아웃. 기존 flow/input/showcase/gamepad/샘터 씰 GREEN. 역방향: 크롬 제거 시 receipt RED.
5. 캡처: 760×750·2020×1246 idle/선택 이동(2쌍), ru 로케일 1장, 슬롯 3개 1장.

## D3 — 층 제목 명판 (원문 11 의 비트맵 부분, 레퍼런스 image9)

관제탑 확정 현황: `tower_ascent_flow_renderer.gd:2123 _draw_floor_reveal_title` 은 **순수 텍스트**(그림자+먹 외곽선+채움, 명판 없음).
카탈로그 `tower_ascent_floor_title_catalog.gd`(1~12층 7로케일, `TITLE_FADE_IN_END 0.16`/`HOLD_END 0.78`, 선형 알파만). 상태
`tower_ascent_floor_reveal_state.gd`(2.0초, 검은 막 아래 소모 금지). 씰 `tower_floor_entry_title_production_smoke`(starts==1·alpha>0.99·
obscured 0·duration≈2.0·클릭 스킵·RNG 불변·Vulkan 레그), `tower_map_floor_reveal_cloud_contract_smoke`, `tower_ascent_map_overlay_render
_smoke:568`(GRT-043 예산).

레퍼런스 해석(image9): 흑단 옻칠 가로 명판 + 금박 이중 테두리·모서리 회문, 상단 중앙 주사 원형 인장에 "N층", 좌우 옥 장식 마디, 뒤로
금색 동심 원호·십자 광선(얇은 선), 주위 먹 구름 4~6개, 제목은 금박 붓글씨.

지시(이 배치는 **명판·인장·구름 조각만**; 등장/소멸 모션은 배치 E(Claude) 소유):
1. imagegen 후보: 명판 9-patch(가로 가변, 제목 폭에 맞춰 늘어남), "N층" 인장(숫자는 라이브 텍스트, 인장 원판만 비트맵), 먹 구름
   조각 3~4종(알파), 동심 원호/광선은 배치 E 가 절차로 그리므로 **넣지 않는다**.
2. 승인 후 배선: `_draw_floor_reveal_title` 이 명판(제목 폭+여백) → 인장 → 라이브 텍스트(금박 채움 + 먹 외곽선 유지) 순으로 그리고,
   구름 조각은 명판 좌우 고정 앵커에 정적 배치(움직임은 E). 알파 곡선은 현행 카탈로그 값 그대로(E 가 교체). 7로케일 제목 폭 실측으로
   명판 폭 결정(ru/es 최장), 인장 숫자 로케일(`FLOOR_LABELS`)도 원판 안.
3. 예산: 명판+인장+구름 draw ≤ 8/프레임, 텍스처는 지도 오버레이 프리웜에서 로드. `tower_ascent_map_overlay_render_smoke:568` 예산
   갱신은 락스텝으로.
4. 씰: `tower_floor_entry_title_production_smoke` 유지 + 명판 route receipt·7로케일 폭 레그. 역방향: 명판 제거 시 receipt RED.
5. 캡처: 2층·9층(긴 제목) 760×750·2020×1246, ru 1장.

## 공통
표준 게이트 전체, CI/pre-push 락스텝, 부트 워밍업 플랜에 새 텍스처 등록(콜드 진입 측정). 후보 아트는 승인 전 런타임 미승격.

## 보고
D1 판정용 캡처(먼저), 후보 아트 프리뷰(D1 v2·D2·D3), 승격 후 diff 요지·receipt 표·씰 정/역 라인·캡처, 브랜치 tip SHA·접촉 경로.

## 관제탑 판정 (2026-09-07, 후보 c01 · 격리 커밋 704bc7458)

검토물: `docs/art_candidates/feedback23_d_review/{c01_swap_review,c01_floor_review,c01_contact_dark}.png`(오프라인 조합, 9부품).

- **D2 초식 교체 c01 — 승인(승격 진행).** 한지 산수 패널·모서리 회문·옥테 소켓·선택 금박 발광이 레퍼런스(image6)와 같은 언어.
  3/5/6칸 모두 이름이 카드 안에 들어온다. 승격 시 조건: (1) 선택 표시는 `d2_selection` 오버레이를 **부드러운 발광(ADD 또는 알파
  번짐)**으로 그려 맨 외곽선으로 읽히지 않게(UI-008), 호버는 같은 오버레이 알파 0.5. (2) 레퍼런스의 제목 옆 주사 인장("환격전"
  세로 3자)은 **선택 사항** — 넣는다면 비트맵 장식으로 소형(제목 높이의 0.8배), 로케일 무관 고정. (3) 제목 붓 폰트는 ko/ja/zh 만,
  나머지 로케일은 기존 제목 폰트. (4) 카드 rect·히트 정본은 여전히 `runtime_perk_unlock_swap_layout.gd` 소유, 패널 실측 inner rect
  에서 파생(`candidate_anchors.json` 은 제안일 뿐).
- **D3 층 명판 c01 — 승인(승격 진행).** 흑단 옻칠 명판·금박 이중선·옥 마디·주사 원형 인장·구름 3종이 레퍼런스(image9)에 부합.
  ru 11층 가로 확장도 성립. 승격 시 조건: (1) 인장 지름을 조합 시안 대비 **0.85배**(명판 높이의 약 0.9배)로, 명판 상단에 1/3 겹침.
  (2) 구름은 지도 위 가독성을 위해 런타임 modulate 알파 0.85~0.9, 가장 큰 `cloud_2` 는 명판 뒤쪽(z 아래)에. (3) 제목 라이브
  텍스트는 금박 채움+먹 외곽선 현행 유지, 명판 폭 = 7로케일 최장 폭 + 좌우 여백. (4) 원호·광선·모션은 배치 E 와의 앵커만 맞춘다.
- **D1 — 보류.** 레인 해제 후 v1 실캡처(760×750·2020×1246, v1/크롬 제거/정적 LOD 6장) 제출 → 관제탑이 유지/v2 판정.

승격 후 요구: 지시 D2-2~5·D3-2~5 그대로(프리웜 등록·receipt 씰·7로케일 폭·Vulkan 캡처), 후보 아트 원본은 `docs/art_candidates/`
에 LFS 로 보존(이미 `.gitattributes` 범위 규칙 있음).

## 관제탑 판정 2 (2026-09-07 02:30) — D1 v1 유지, D2·D3 착지 d7f427670

- **D1 판정: v1 유지.** 실캡처 6장(`docs/art_candidates/feedback23_d_gauge/qa/`, 760×750·2020×1246 × v1/제거/정적 LOD)에서 v1 금박
  프레임·아이콘 메달리온·금박 채널이 이미 환격전 언어이고 정적 LOD 에서도 크롬이 유지된다. 사용자 체감("게이지바를 환격전 스타일로")의
  원인은 초식/퍽 바 10곳이 크롬 0(평면 사각형) 이라는 점이다. → **D1 후속 = 지시 D1-2~5 그대로**: 공용 드로어 `sustained_timer_gauge
  _drawer.gd` 신설, 액티브 7 + 초식/퍽 10 = 17 호출처를 v1 크롬으로 통일, 프리웜 1회, 씰 `sustained_timer_gauge_unified_smoke`
  (17 receipt·역방향), 캡처 3행 동시. v2 재생성은 하지 않는다.
- D2·D3 승격 착지 `d7f427670`(후보 9ac4d0b00, 149경로). 착지 검증은 커밋 메시지 참조.

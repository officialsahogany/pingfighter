# 지시문 피드백25 배치 C — 금기개함(판도라의 유산 선택) 리디자인: 거대한 자개·금 함이 열리며 아이템 함 3개가 튀어나온다 (Codex imagegen + 배선)

발행: 관제탑 2026-09-13. 원문: `피드백25.hwpx` 4. 참조 `D:/tmp/fb25_ref/image4.png`(현행). 색인 `docs/feedback25_review_and_batch_index.md`.
기준 HEAD: 발행 커밋 이후 최신 HEAD(`57f45e2a1` 이후). 격리 워크트리 신규 `codex/fb25-c-forbidden-casket-20260913`.
**금지**: 본 트리 편집·통합·푸시·헤드리스 import. 자기 브랜치에 **커밋** 후 SHA 보고. 완전 체크아웃 + 형제 트리 임포트 캐시 씨딩.
스킬: `.claude/skills/ui-hud-generation/SKILL.md`(크롬) + `.claude/skills/item-generation/SKILL.md` 톤 참조(아이템 함). **아트 승인 게이트**: 후보 PNG 를 먼저 커밋·보고 →
관제탑/사용자 승인 뒤 배선. 절차 폴백·플레이스홀더로 대체 금지(직접 그리기 요청 라우팅 규칙).
레인 분담: 이 배치 = 비트맵 크롬 + 레이아웃 + 개함 **타임라인 상태** + 입력 패리티 + 프리웜 + 씰. 개함 순간의 빛 폭발·자개 광택·먼지/불티는 Claude E2 가 타임라인을 소비.

## 관제탑 확정 현황 (줄번호 57f45e2a1)

- 렌더러 `scripts/items/mythic_item_pandora_selection_renderer.gd`(187줄): 전체 어둠 `draw_rect(0.72×intro_alpha)` → 제목 "판도라의 유산"(로케일 표기 금기개함) 30px +
  "아이템을 선택하세요" → 카드 3장 `get_card_rect(:117-130)`(150×174, 간격 34, y = 뷰 높이 0.40) 각각 `draw_choice_card_body`(어두운 사각 + 보라 테두리, 선택 시 노란 테두리 =
  UI-008 위반) + 출처 배지(액티브/패시브/신화) + 아이콘 + 이름 + "선택" → 하단 힌트 "←/→ / 클릭 / Enter". `intro_alpha = timer_frames/20`.
- 상태 `scripts/items/pandora_legacy_selection_state.gd`: `items[3]·selected_index·timer_frames(프레임 단위, 매 프레임 +fps_scale)`, `start()` 시 0.
- 런타임 `mythic_item_pandora_legacy_runtime.gd`: `CARD_COUNT 3`, 라운드 승리 시 55% 큐(`try_queue_round_win :83-110`), 전광판 결과 뒤 시작
  (`battle_scene_match_flow_driver.gd:261-263 → :351-357 start_pending_pandora_legacy_selection`), 입력 `handle_selection_input :182-238`(마우스 호버 = 선택 이동, 클릭 확정,
  ←/→·A/D, Space/Enter 확정, **Esc = 0번 확정**(cancel_selection :143-144), 게임패드 동일), 확정 시 `grant_selected_item` + `play_pickup_audio`.
- 드로우/업데이트: `battle_scene_overlay_frame_controller.gd:119-127`(update, 물리 차단 모달 게이트 `:539-540`), `:233-238`(draw). 입력 라우터
  `battle_reward_modal_input_router.gd:37-55`. 모달 개폐 계약 GRT-058(쿨다운·루프 오디오 정지 GRT-034 는 기존 게이트가 처리 — 손대지 말 것).

## C1 — 아트 (imagegen, 승인 게이트)

전부 투명 PNG, 알파 253→255 정규화, VRAM 압축 임포트, 각 ≤ 1024² (큰 함 몸체는 1024×768 허용). 팔레트: 흑칠 바탕 + 자개(나전) 무지개빛 문양(구름·학·매화) + 금장
경첩/자물쇠 + 붉은 술. 환격전 상점/보상 크롬과 같은 먹·금 톤(UI-002). 글자 없음.
1. `forbidden_casket_body_imagegen_v1.png` — 열린 함 **몸체**(뚜껑 없음), 정면 살짝 위에서 본 시점, 안쪽은 붉은 비단 + 금빛 안광의 근원이 될 어두운 속(E2 가 빛을 얹는다).
2. `forbidden_casket_lid_imagegen_v1.png` — **뚜껑 단독**, 뒤쪽 경첩축을 기준으로 회전할 수 있게 하단 가장자리가 경첩. 닫힌 상태에서 몸체 위에 딱 맞도록 몸체와 같은 폭.
   매니페스트에 경첩 피벗(px)·닫힘 정합 오프셋 기록(UI-009: 측정값이 정본).
3. `forbidden_casket_item_box_imagegen_v1.png` — 작은 **아이템 함**(칠기 상자 + 자개 테두리, 위에 아이콘이 놓일 어두운 창 + 아래 이름 명판 창). 3개 공용 1장. 선택/호버 상태는
   별도 `forbidden_casket_item_box_glow_imagegen_v1.png`(안쪽 발광 알파 스프레드, D2 `d2_selection` 방식 — 사각 테두리 금지 UI-008).
4. (선택) `forbidden_casket_title_plaque_imagegen_v1.png` — 제목 현판. 기존 붓글씨 제목 규칙(`unlock_swap_chrome_drawer.title_font`)으로 충분하면 생략.
후보는 `docs/art_candidates/feedback25_forbidden_casket/{source,candidate,qa}/` 에 원본·정리본·QA 미리보기(어두운 전장 배경 위 합성 760×750 + 2020×1246)로 커밋.

## C2 — 레이아웃·타임라인·배선 (승인 뒤)

1. 신규 `scripts/items/pandora_casket_chrome_drawer.gd`(텍스처 로드/프리웜/그리기) + `pandora_casket_layout.gd`(순수 기하). 기존 렌더러 `draw_selection_overlay` 는 새 드로어에
   위임(기존 함수 시그니처 유지 — 호출자 `mythic_item_pandora_legacy_runtime.draw_selection :171-179` 무변경). `get_card_rect/get_card_index_at` 는 **최종 착지 위치**를 돌려준다
   (히트 = 최종 위치, GRT-022: 그린 자리와 클릭 자리 정본 1곳).
2. 기하(뷰 기준): 함 몸체 폭 = `min(view.x*0.46, 930px)`, 중심 = (0.5, 0.58); 아이템 함 3개 최종 위치 = 함 위쪽 가로 1열(중앙 함이 조금 높게, 호 형태), 함 폭의 0.26 씩,
   간격 함 폭 0.06; 제목 = 뷰 상단 0.14(띠와 겹치지 않게 F2 `board_rect` 아래 12px 클램프); 힌트 = 함 아래.
3. **타임라인**(`timer_frames`/60 = t, `pandora_casket_layout.phase(t)` 가 단일 정본, E2 도 같은 함수를 읽는다):
   - `0.00~0.25` 어둠 페이드 인 + 함(닫힘) 0.85→1.0 스케일 인(ease out).
   - `0.35~0.75` 뚜껑 덜컹(±2px·±1.5°, 3회) — "열리려 한다".
   - `0.75~1.10` 뚜껑 열림: 경첩 피벗 회전 0→−78°(3D 흉내: 뚜껑 세로 스케일 1.0→0.18 + 위로 이동, 텍스처 회전이 아니라 `draw_set_transform` 없이 정점 4개 `draw_primitive`
     (GRT-061·066)). t=0.75 가 E2 의 광 폭발 트리거.
   - `0.95~1.55` 아이템 함 3개가 함 속에서 **튀어나옴**: 0.12s 간격, 각각 0.45s 포물선(함 속 중심 → 최종 위치, 정점 오버슈트 +6%) + 스케일 0.6→1.0, 착지 시 2px 바운스.
   - `1.55~` 선택 가능: 제목·힌트 페이드 인, 호버/선택 발광 활성. 그 전 입력은 **스킵**(0.35s 이후 확인 입력 → t=1.55 상태로 점프; 이동/호버 입력은 무시).
   - 확정 시: 선택한 함이 0.18s 밝게 떠오르고 나머지 둘은 0.18s 페이드(기존 `confirm_selection` 즉시 종료 대신 짧은 꼬리 — 물리 차단은 꼬리 끝까지 유지, 그 뒤 기존 grant/audio).
     꼬리 중 입력 무시. 꼬리 길이는 상수 1곳.
4. 카드 내용: 아이콘(`get_choice_icon_texture`, 창 안 0.92 채움) + 출처 배지(액티브/패시브/신화 — 기존 색 3종을 작은 자개 인장으로, 텍스트 유지) + 이름(명판 창, 2줄 맞춤) +
   선택 시 "선택" 대신 발광. 힌트 텍스트 유지(7로케일 그대로).
5. 프리웜: 텍스처 4~5장을 미시크 아이템 런타임 프리웜 단계(장착 시 `pandora_legacy` 가 있을 때만 — 없는 런에 VRAM 낭비 금지; `is_equipped` 게이트)에서 스레드 로드,
   드로우는 캐시만(GRT-003·005). 미프리웜 프레임 = 현행 사각 폴백이 아니라 **함 없이 카드만**(폴백은 보고에 명시).
6. Esc = 0번 확정 규칙은 유지(기획 변경 아님). 게임패드 경로도 스킵/확정 동일.

## 씰
`tests/fb25_c_forbidden_casket_smoke.gd`: (a) `phase(t)` 경계값(0.25/0.35/0.75/0.95/1.55) 와 함 위치·아이템 함 최종 rect == `get_card_rect` (b) 스킵: t=0.5 확인 입력 →
다음 프레임 `phase` 가 selectable, 확정 아님; t=1.6 확인 → 확정+꼬리 (c) 드로우 영수증(body 1·lid 1·boxes 3·glow ≤1·rect 테두리 0) (d) 프리웜 게이트: 미장착 런에서 텍스처 로드 0.
역방향: 스킵 게이트를 뺀 사본에서 (b) RED. 기존 `pandora_legacy`·`mythic_item` 계열·모달 게이트 씰 GREEN.
캡처(Vulkan 실창, 2020×1246·3840×2160): t=0.6 닫힘 흔들림 / t=1.0 열림 중 / t=1.3 튀어나옴 / t≥1.55 선택 가능(호버 1) / 확정 꼬리 1 = 5장 + 760×750 1장.

## 공통
표준 게이트, CI/pre-push 락스텝. 접촉: 렌더러·상태(`timer_frames` 의미 불변)·런타임 입력 함수·프리웜 오너·신규 3파일·아트. 프레임당 할당 0.

## 보고
아트 승인 요청(1차) → 배선 보고(2차): diff 요지·씰 정/역·캡처 6장·타임라인 상수 표·프리웜 게이트 근거·브랜치 tip SHA.

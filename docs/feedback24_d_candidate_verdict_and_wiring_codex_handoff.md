# 피드백24 배치 D 후보 판정 + 배선 지시 — 트레이·확인 패널·강화 패널 승인 / 소켓 2종 조건부 (Codex)

발행: 관제탑 2026-09-11. 후보 `codex/fb24-d-ui-chrome-20260911` @ `101aebba0`(14경로, `docs/art_candidates/feedback24_d/`).
같은 브랜치·같은 워크트리(`C:/codex_gate_trees/fb24_d_ui_chrome_20260911`)에서 이어서 작업하고 커밋 후 보고.
**금지**: 본 트리 편집·통합·푸시. 헤드리스 `--import` 금지.

## 판정

| 후보 | 판정 | 근거·조건 |
|---|---|---|
| D1 `d1_boss_tray_v1_source.png` 1122×1402 | **승인** | 먹 몸통·황동 캡·모서리 격자·상하 꽃 장식이 필러 톤과 맞다. 9패치: 상단 캡(위 꽃~위 사엽 장식 포함)·하단 캡(아래 사엽~아래 꽃 포함)을 고정, **가운데 민무늬 레일만** 늘린다. |
| D1 `d1_owned_socket_v1_source.png` 1254×1254 | **조건부** | 바깥 격자·단청 띠까지 다 쓰면 85px 셀에서 잡음. **안쪽 황동 링 + 네 모서리 브래킷 정사각(≈15%~85%)** 만 잘라 셀 크롬으로 쓰고, 하단 받침 발판은 제거. 85px 실측에서 링·브래킷이 읽히지 않으면 링만 남긴 v2 재생성 후 보고(선승인 불필요, 캡처로 판정). |
| D2 `d2_confirm_panel_v1_source.png` 2115×744 | **승인** | 간결한 먹지·모서리 매듭·중앙 소형 장식. 대화상자 비율(≈2.9:1)과 일치. 9패치: 좌우 모서리 매듭 고정, 상하 중앙 장식은 고정 중앙 구간으로 두고 그 양옆만 늘린다(보고서 지적대로). |
| D3 `d3_upgrade_panel_v1_source.png` 2149×732 | **승인** | 좌상단 제목 명판 + 우측 정보 명판이 현행 레이아웃과 정확히 대응. 9패치: 좌측(제목 명판 포함)·우측(정보 명판 포함) 고정, 가운데만 늘린다. 내부 콘텐츠 rect(슬롯 띠·제목·정보) 는 **실측 상수**로 기록(UI-009). |
| D3 `d3_reward_socket_v1_source.png` 1254×1254 | **조건부** | 링 + 하단 레벨 명판은 좋다. 좌우 마름모 날개는 6칸 피치에서 이웃과 겹친다 — **날개를 마스크로 제거**하고 링·상하 소형 장식·명판만 남긴 세로형으로 정리. 실제 6칸 피치·아이콘 크기 캡처로 판정. |

공통 기술 조건(정본 전 필수): 중앙 알파 253 → 불투명 영역 알파 255 로 정규화(임계 ≥240 → 255), 가장자리 잔여 알파 제거(bbox 가 이미지 경계에
닿지 않게), 9패치 앵커를 `_manifest.json` 으로 기록(`guardian_hatch_modal_chrome_imagegen_v1_manifest.json` 형식 재사용). `inspect_assets.py`
엄격 검사 PASS=5 로 재실행. **`cache_seed_receipt.json`(1.3MB) 은 커밋에서 제거**(증거는 워크트리 밖 `D:/codex_tmp` 계열에 두고 경로만 보고).

정본 경로: `assets/ui/hud/fb24_d/{boss_skill_card_tray,owned_mugong_socket,confirm_dialog_panel,reward_upgrade_panel,reward_upgrade_socket}_imagegen_v1.png`
+ 각 `_manifest.json`.

## 배선 지시 (원 지시문 D1~D3 그대로, 확정 사항 추가)

- D1: 공용 드로어 1개(`scripts/stages/common/boss_skill_card_tray_drawer.gd`)를 9 스테이지 렌더러가 호출. 트레이 rect 는 스펙에서 파생(카드 수·간격),
  카드 바탕 `draw_rect` 는 트레이가 대신, 상태 테두리는 채움 발광. 무공 스트립은 `runtime_perk_hud_strip_renderer.gd:401-420` 의 3 `draw_rect` 를
  소켓 텍스처 + 채움 발광 hover 로. 정적 필러 LOD·고주사 LOD 에서도 그려지는 축소 변형(UI-004). 프리웜 = 필러 HUD 로더.
- D2: `main_menu.tscn` 템플릿에 `DialogVBox.alignment = ALIGNMENT_CENTER`, 패널 = `StyleBoxTexture`(9패치, 후보 앵커), 버튼 = 통일 버튼 v1
  PNG `StyleBoxTexture` 매핑(예/새 여정 primary, 아니오/취소 secondary, focus 는 hover 텍스처 재사용). run_controls 하드 오프셋은 최소 폭만.
- D3: 보고서가 확인한 실제 소유자(보상 화면 상태 띠 + `_get_status_slot_rect`/`_get_status_counter_rect`) 기준으로 패널·소켓 배선.
  계속하기 = `hwangyeok_unified_button_drawer.draw_chrome` primary. `_fit_tower_reward_title_position`·히트 rect·승인 모달·화살표·체크 위치 불변.
- 씰·캡처는 원 지시문 D1-4/5·D2-4/5·D3-5/6 그대로. 추가: 소켓 2종은 실제 셀 크기(무공 85px·보상 6칸 피치) 캡처를 **먼저** 보고하고 배선 확정.
- 표준 게이트(접촉 .gd 경고 스캔 `-Paths`, headless load, `git diff --check`), CI/pre-push 락스텝, LFS 포인터/실바이트 동반.
  접촉 파일(`runtime_perk_overlay_renderer.gd`·`stage1_pillar_*`)은 배치 B 와 겹친다 — 함수 단위 최소 헝크.

## 보고
정리본·매니페스트 경로, 소켓 2종 실크기 캡처(선보고), diff 요지, 씰 정/역 라인, 캡처 목록(D1 5·D2 4·D3 3), 브랜치 tip SHA.

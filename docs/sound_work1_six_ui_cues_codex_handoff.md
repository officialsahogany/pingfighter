# 지시문 사운드작업1 — 효과음 6종 에셋 편입·배선: 연장전 알림판·샘터 손바닥·초식 학습 예·카드 선택·버튼 호버·버튼 클릭 (Codex)

발행: 관제탑 2026-09-06. 원문: `사운드작업1.hwpx`(9/6, 6항목, PDF 동일). 소스 WAV 6개는 관제탑이 역할명으로 복사해 두었다:
`D:/tmp/snd1_src/*.wav`(SHA-256 앞 16자: overtime 5fca35bf091a17e4 · palm 50cbd86a87541e1e · learn 8f2814552ca5173a ·
card 5d238b2942b14fa6 · hover cf44ce2b727ad6ed · click cb956e4ceb3f6fb4). 원본은 `C:\Users\woduq\Downloads\`.
기준 HEAD: 발행 커밋의 부모. 격리 워크트리 신규 `codex/sound-work1-ui-cues-20260906`.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 **커밋** 후 보고. 완전 체크아웃 + 형제 트리 임포트 캐시 씨딩. 헤드리스 `--import` 는
격리 트리에서만(본 트리는 에디터가 열려 있을 수 있다).

## 소스 컨테이너 실측 (관제탑, GRT-036 대상)

| 역할 | 원본 파일 | 포맷 | 길이 | 컨테이너 |
|---|---|---|---|---|
| 연장전 알림판 | SOLTAN_percussion_roll_08_fast_buka (1).wav | 2ch 44.1k 24bit | 7.72s | LIST 82B |
| 샘터 손바닥 | suhotouch.wav | 2ch 44.1k 16bit | **12.00s** | JUNK 28B |
| 초식 학습 예 | ESM_FX_achievement_common_card_pack_03.wav | 2ch **96k 24bit** | 4.60s | bext·**ID3 40KB·SMED 118KB**·LIST·iXML·_PMX |
| 카드 선택 | ESM_FX_card_deck_flip_flick_generic_movement_02.wav | 2ch **96k 24bit** | 0.43s | bext·**ID3 40KB·SMED 118KB**·LIST·iXML·_PMX |
| 버튼 호버 | OS_6IX_perc_aways.wav | 2ch 48k 24bit | 0.21s | JUNK·LGWV·bext |
| 버튼 클릭 | MO_GXM_percussion_ringtone_flam.wav | 2ch 44.1k 24bit | 0.66s | LIST 82B |

RIFF 크기 필드는 6개 모두 파일 길이와 일치. 문제는 트레일링 메타 청크(ESM 2개는 160KB+)와 24bit/96k 포맷이다.

## 관제탑 확정 현황

- 자산 = `res://assets/sounds/*.wav`(평면 333개, LFS `.gitattributes:21`), `.import` 사이드카(`compress/mode=2`, trim/normalize/loop 없음,
  예 `ui_character_select_difficulty_check.wav.import`). 마지막 편입 d56b10e3f(9/5): RIFF 검사 → 파일 투입 → 격리 트리 headless import
  → 오너 스모크·경고 스캔.
- **인테이크 도구 없음**(GRT-036 절차는 수동 .NET 바이트 편집). 런타임 감사 `project_resource_loader.gd:938 get_wav_intake_issue`
  (RIFF 불일치·≥1MiB 트레일링만 잡는다 — 이번 ESM 의 160KB 는 임계 아래지만 `load_from_file` 소스 우선 로드라 경고 원인은 같다).
  씰 `stutter_b_boot_warmup_smoke:238`(클린 픽스처 감사), `audio_import_uid_pair_smoke`(uid 쌍).
- UI 큐 카탈로그 = `scripts/audio/game_ui_feedback_audio.gd:7-26`(`CUE_SPECS` path/gain, `setup`, `get_sfx_bus_players`, `get_prewarm_stream
  _paths` → 부트 프리웜 **step 0** `game_audio_setup_manifest.gd:38`). 파사드 `game_audio.gd`(`play_ui_move :3870`(pitch 0.96-1.05),
  `play_ui_confirm :3874`, `play_ui_back :3889`, `play_runtime_perk_select :3897`, `_play_with_pitch :3902`), SFX 버스 투영 `:4127`.
  전투 씬 밖(메인 메뉴·캐릭터 선택)은 GameAudio 를 쓰지 않고 `main_menu_audio_controller.gd`·`character_select_audio_controller.gd` 가
  자체 플레이어를 가진다.
- 기존 UI 소리: 호버 = 일시정지 메뉴만(`pause_menu_overlay.gd:1254-1271` `ui_move`, 엣지 dedupe `pause_menu_selection_feedback_state.gd:42
  consume_hover_change`). 통일 버튼 드로어(`hwangyeok_unified_button_drawer.gd`)는 오디오 0. 카드 선택 = 런타임 퍽 선택만
  `ui_perk_select`(`runtime_perk_choice_confirm_flow.gd:104` 적용 성공 뒤) — **타워 승리 보상 카드**(`tower_reward_pick_state.gd:1422/1052`
  가 confirm_flow 우회) · 노드 모달 카드(파계승/태극노인/수련장/상점) · 합일 재료 · 부화 UI 는 **무음**.
- 노드 모달 카드 확정 단일 관문 = `tower_ascent_flow_node_progress.gd:827 _confirm_node_modal_action`(비활성 :838-851 → end_work :852 →
  수련 타이밍 :857-869 → 샘터 의식 :872-877 → `execute_node_action :878`). 샘터 손바닥은 여기서 `begin_guardian_spring_ritual` 로
  분기(ASCEND 3.4s → REVEAL 0.4s → CONFIRM 대기 → 예: ABSORB 3.0s → IMPACT 0.4s → :1266 `_complete_guardian_spring_ritual_if_ready`
  → 초식 학습 커밋; 아니오: `_return_to_menu_without_dispatch`). 예/아니오 입력 `tower_ascent_node_modal_state.gd:297-332`, 수락
  `tower_guardian_spring_presentation_state.gd:253 confirm_palm_absorption`. 샘터 계열 파일에 오디오 참조 0, 씰에도 오디오 단언 0.
- 연장전: `match_score_state.gd:14 DEUCE_TRIGGER 6` → `match_scoreboard_flow_controller.gd:36-48 _queue_deuce_entry_announcement`
  (`battle_scene_match_flow_driver.gd:242-254` 거울) → `round_flow_state.gd:140-190`(update/dismiss/is_active) → 클릭 해제
  `serve_flow_controller.gd:84-118` → 그림 `serve_wait_indicator_renderer.gd:68 _draw_deuce_entry_announcement`("연장전!"). SFX 0
  (6:6 득점 자체는 `match_score_event_controller.gd:255-277` 라운드 큐가 울린다 — 알림판 등장 큐는 별개).
- 호버 엣지 후보: `tower_ascent_node_modal_state.gd:990 update_hover_at_position`(:1033-1039 `_set_hover_target` enter/exit),
  `runtime_perk_modal_input.gd:138-150`(모션 → 선택), `character_select_screen.gd:837 _update_hover_from_mouse`, 일시정지 feedback state.

## 지시

### S0 — 인테이크 도구 + 편입 (6개 공통)
1. `godot/tools/wav_intake_normalize.py`(또는 .ps1) 신설: 청크 파싱 → `fmt`/`data` 외 청크 제거 → RIFF 크기 재기록(무손실). 24bit/96k
   는 프로젝트 관례(16bit, 44.1k 또는 48k)로 변환 — 변환은 손실이므로 사용 도구(ffmpeg/sox/soundfile)와 필터를 보고에 명시. 스테레오
   유지. 도구는 `--check` 모드로 6파일 결과(청크 목록·크기·`get_wav_intake_issue` 등가 판정)를 표로 출력.
   **재사용**: `godot/tools/derive_guardian_enhance_audio.py` 에 GRT-036 정본 컨테이너 원시 함수가 이미 있다 — `_read_pcm_mono`(:30 청크
   워커), `_canonical_wav`(:193 `fmt`+`data` 만 기록, RIFF = body+4), `_validate_canonical_wav`(:201 RIFF 불일치·비정본 청크 거부),
   CLI `--write/--check`(:233-237). 이 원시 함수를 공용 모듈로 빼서 새 도구와 기존 스크립트가 같이 쓰게 하고(스테레오·16bit 일반화),
   `_validate_canonical_wav` 를 신설 씰의 컨테이너 판정에 쓴다.
2. 파일명(`assets/sounds/`): `ui_overtime_notice.wav`, `tower_spring_palm_touch.wav`, `tower_spring_chosik_learn.wav`, `ui_card_select.wav`,
   `ui_button_hover.wav`, `ui_button_click.wav`. LFS 규칙 자동. 격리 트리 headless import 로 `.import`(uid) 생성(PS 5.1 에서 `2>&1`
   금지). `audio_import_uid_pair_smoke` 에 6쌍 추가.
3. 게인 초기값(실측 LUFS/peak 로 조정해 보고): 호버 −14dB, 클릭 −9, 카드 −7, 초식 학습 −4, 손바닥 −6, 연장전 −2. 피치 랜덤은 호버/
   클릭/카드에만 ±3%(프레젠테이션 RNG, 게임플레이 RNG 금지).

### S1 — 연장전 알림판 등장 (원문 1)
알림판이 **inactive → active 로 바뀌는 프레임**(라이브 경로가 scoreboard_flow_controller 인지 match_flow_driver 거울인지 생산 씰로
확인해 한 곳에만)에서 `play_ui_overtime_notice()` 1회. 6:6 득점 큐(round_set)와 겹치면 알림판 큐를 0.15초 뒤로. 클릭 해제·재개에는
재생 없음. 7.7초 소스는 알림판이 먼저 닫히면 **끊지 말고** 자연 종료(루프 아님, 정지 등록 불필요 — 단 라운드 리셋/씬 전환에서는 정지:
`gameplay_loop_audio_cleanup.gd` STOP_METHODS 등록).

### S2 — 샘터 "손바닥을 대본다" (원문 2)
`begin_guardian_spring_ritual` 이 palm 으로 시작하는 순간 `play_tower_spring_palm_touch()`. 12초 소스는 **1회 재생**하고 CONFIRM 대기에서 반복하지 않는다(피드백24 B3).
**아니오/ESC/모달 종료/라운드 리셋**에서 조기 정지(STOP_METHODS 등록, GRT-034). prayer(기도)에는 재생하지
않는다. 오디오 객체는 수련 프레젠테이션과 같은 방식으로 주입(`node_modal_state.configure_*(…, audio)`, `flow_node_progress:963` 패턴).

### S3 — "초식을 배우시겠습니까?" 예 (원문 3)
`confirm_palm_absorption(true)` 경로에서 `play_tower_spring_chosik_learn()` 1회(ABSORB 시작 시점). 아니오는 S6 클릭 큐만. 예 버튼 자체의
클릭 큐(S6)는 **울리지 않는다**(이중 재생 금지 — 예는 학습 큐가 대신한다).

### S4 — 카드 선택 (원문 4)
새 파사드 `play_ui_card_select()`. 발화 지점:
- `tower_ascent_flow_node_progress.gd:827` 비활성 검사 뒤, `end_work` 분기 **앞**: 카드 액션(파계승 초식·태극노인 카드·수련장 카드·상점
  상품 카드·휴식/스크립트 이벤트 카드형 액션)에서 1회. `end_work`·페이지·버튼형 액션은 제외(S6). 샘터 palm/prayer 분기는 카드가 아니라
  제외(S2).
- 타워 승리 보상 카드: `tower_reward_pick_state.gd:1422/:1052` 커밋 직후(성공 시).
- 런타임 퍽(무혼) 선택: `runtime_perk_choice_confirm_flow.gd:104` 의 perk_select 큐를 카드 큐로 교체(비행 분기 :143 은 현행 유지).
  합일/주사위 모달 **열기** 큐(`_play_perk_select_audio` at open)는 그대로 둔다.
- 합일 재료 토글/선택(`runtime_perk_fusion_runtime_state.gd:264-267`), 부화 UI 카드형 선택(`lingpet_overflow_choice_overlay_host.gd:320`
  CHOICE/COMPARE 단계의 카드 확정)에서 1회.
- 상점 상품 구매는 카드 큐 + 기존 거래 큐 둘 다 울리면 겹친다 — 카드 큐만 남기고 거래 큐는 판매(우클릭/드래그)에만 유지.

### S5 — 버튼 호버 (원문 5)
- 공용 헬퍼 `scripts/ui/ui_button_audio_feedback.gd`(가칭): `(scope, index)` 엣지 dedupe(일시정지 feedback state 와 같은 계약), **마우스
  모션 이벤트로 인한 enter 에서만** 발화(레이아웃 변화·터치·키보드 이동은 제외), 최소 간격 60ms.
- 적용 표면: 통일 버튼 전부(노드 모달 end_work·페이지 ◀▶·샘터 메뉴/확인·스크립트 이벤트 선택지·엔딩·모닥불 행·수련장 끝내기·태극노인
  예/아니오·보상 화면 버튼·합일 뒤로/확인·부화 UI 교체/흡수), 일시정지 메뉴(현 `ui_move` 호버를 새 호버 큐로 교체, 키보드 이동은
  `ui_move` 유지), 메인 메뉴 버튼·캐릭터 선택 버튼/리그 탭/언어/확인·뒤로(각 오디오 컨트롤러에 같은 자산으로 플레이어 추가),
  캐릭터 정보창 버튼. **카드에는 호버 큐를 넣지 않는다**(스팸).
- 엣지 소스: `tower_ascent_node_modal_state.gd:1033-1039`(enter 타깃 세팅 시), `runtime_perk_modal_input.gd:138-150`, `character_select_screen
  .gd:837`, 메인 메뉴 hover 갱신, 일시정지 feedback state.

### S6 — 버튼 클릭 (원문 6)
`play_ui_button_click()`: 버튼 활성화 순간(release-confirm 또는 키보드 확정) 1회 — S5 표면과 동일 집합. 예외: 샘터 예(S3), 카드(S4),
게임플레이 클릭(대화 진행 클릭은 무음 유지), 비활성 버튼(무음). 기존 `ui_confirm`/`ui_back` 을 쓰던 곳(일시정지 확정/뒤로 등)은 클릭
큐로 통일하되 `ui_back` 은 ESC 키 취소에만 남긴다.

### 씰 (정/역 라인 보고)
신설 `sound_work1_ui_cues_smoke`(CI/pre-push 등재, 락스텝·GRT-035 앵커 파생):
- 등록: 6 큐 spec·프리웜 step 0 포함·SFX 버스 투영·`.import` uid 쌍 유효·`get_wav_intake_issue == ""` + 트레일링 청크 0(도구 `--check`).
- 생산 경로(가짜 오디오 카운터, `tower_node_modal_pointer_smoke` 의 FakeModalAudio 패턴): (1) 6:6 → 알림판 active 프레임에 overtime 1회,
  해제 클릭 0회; (2) palm 시작 → palm 1회, 아니오 → stop 1회, prayer → 0; (3) 예 → learn 1회 + click 0; (4) 파계승 카드 확정 → card 1,
  end_work → click 1·card 0, 보상 카드 커밋 → card 1, 무혼 선택 → card 1(perk_select 0), 상점 구매 → card 1·trade 0; (5) 통일 버튼 위
  모션 enter → hover 1, 머무름/재모션 0, 키보드 이동 0, 카드 위 enter 0; (6) 버튼 활성화 → click 1, 비활성 0.
- 역방향: 각 발화 지점 제거 시 해당 레그 RED(최소 3개 지점 시연). 기존 GREEN: `runtime_perk_choice_confirm_flow_smoke`·
  `runtime_perk_choice_audio_smoke`(교체에 맞춰 갱신)·`tower_node_modal_pointer_smoke`(GRT-034 stop 1회 유지)·샘터 씰 8종·
  `stutter_b_boot_warmup_smoke`·`audio_import_uid_pair_smoke`·`game_audio_*`.

### 실창 확인
Vulkan 1판: 6:6 연장전 알림판, 샘터 손바닥→예, 파계승 카드, 버튼 호버/클릭 각 실제 재생 로그(`[GameAudio]` 또는 신설 디버그 로그로
큐 id·프레임) 캡처. SCRIPT ERROR 0, 부트 프리웜 step 0 시간 증가량 보고(6파일 추가분).

## 범위 밖
BGM·볼륨 옵션 UI·다른 효과음 교체·사운드 자체 편집(트림 이외).

## 보고
인테이크 표(청크 제거 전/후 크기·포맷 변환 내역·LUFS), 발화 지점 표(파일:줄), 씰 정/역 라인, 실창 로그, 브랜치 tip SHA·접촉 경로.

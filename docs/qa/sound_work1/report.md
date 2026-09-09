# 사운드작업1 검증 기록

상태: 구현 후보 검증 중. Godot 검증 완료/착지 승인 보고가 아니다.

- 기준: `8a5920984006246abd0519257a75880e77ca9f7b` (`b13911a97` 후손).
- 브랜치: `codex/sound-work1-ui-cues-20260906`.
- 격리 트리: `D:/codex_tmp/bosspong_sound_work1_8a5920984`.
- 관제탑 지시에 따라 미검증 후보를 체크포인트 커밋한다. 상태는 계속 검증 중이다.
- 신규 WAV `.import` 및 GDScript `.uid` 생성, Godot 게이트, 역방향 검증과 결과 갱신 커밋이 남았다.
- 본 트리 편집·통합·푸시 없음. WAV 및 `.import`의 본 트리 착지는 관제탑 담당.

## 인테이크

6개 입력 SHA-256의 지시문 접두 16자리 일치 확인. 스테레오 유지, 트림/정규화 없음.
`wav_container.py`가 RIFF 크기·청크 워커·정본 PCM16 작성/검사를 공유한다.
기존 `derive_guardian_enhance_audio.py --check`의 3개 파생 WAV는 바이트 동일성 GREEN.
신규 `test_wav_container.py`: 스테레오 PCM 보존 및 크기/잘림/메타 청크/잘못된 포맷
거부 2개 테스트 GREEN. `wav_intake_normalize.py --check --loudness` 6개 GREEN.

| 큐 | 입력 bytes | 출력 bytes | 변환 | 입력 메타 청크 | LUFS | true peak dBFS | gain dB |
|---|---:|---:|---|---|---:|---:|---:|
| 연장전 | 2,043,866 | 1,362,532 | 44.1k 24→16bit | LIST | -12.24 | +0.39 | -2 |
| 손바닥 | 2,116,880 | 2,116,844 | PCM 무변경 | JUNK | -21.70 | -3.87 | -6 |
| 초식 학습 | 2,815,900 | 883,244 | 96k 24bit→48k 16bit | bext/ID3/SMED/LIST/iXML/_PMX | -16.44 | -1.03 | -4 |
| 카드 선택 | 415,566 | 83,244 | 96k 24bit→48k 16bit | bext/ID3/SMED/LIST/iXML/_PMX | -17.25 | -1.00 | -7 |
| 버튼 호버 | 60,824 | 40,044 | 48k 24→16bit | JUNK/LGWV/bext | 측정 불가 | -0.99 | -14 |
| 버튼 클릭 | 174,896 | 116,552 | 44.1k 24→16bit | LIST | -16.28 | -1.00 | -9 |

출력은 모두 `fmt `·`data` 2청크, trailing 0, stereo PCM16. 0.208초 호버음의
integrated LUFS는 ffmpeg가 `-inf`로 반환하므로 피크를 근거로 초기 gain을 유지했다.
연장전도 초기 gain 적용 후 true peak가 -1.61dBFS로 내려간다(버스 gain 적용 전).
변환 필터: ffmpeg `aresample=<44100|48000>:resampler=swr:dither_method=triangular`,
`-ac 2 -c:a pcm_s16le -f s16le`. 손바닥은 ffmpeg 재인코딩 없이 PCM bytes를 보존했다.
LUFS/true peak 측정은 `loudnorm=I=-23:TP=-1:LRA=7:print_format=json`을 null 출력으로
실행한 입력 측정값이며, 그 필터의 결과를 소스 파일에 기록하지 않았다.

## 생산 경로

| 이벤트 | 오너 | 정책 |
|---|---|---|
| 연장전 inactive→active | `battle_scene_match_flow_driver.gd` | 단일 발화; round_set 재생 중이면 0.15초 지연; 클릭 해제는 자연 종료 |
| 손바닥 시작·확인·종료 | `tower_guardian_spring_presentation_state.gd` | loop 스트림 복제, 아니오/ESC/close 정지, 예는 learn 단독 |
| 라운드 리셋 | `gameplay_loop_audio_cleanup.gd` | 두 presentation stop을 STOP_METHODS에 등록 |
| 서브 대기 반복 정리 | `battle_effects_update_controller.gd` | combat loop는 정지, UI presentation은 보존 |
| 노드 카드/버튼 | `tower_ascent_flow_node_progress.gd`·`tower_ascent_node_modal_state.gd` | disabled 이후, end_work 이전; palm/sale 중복 제외 |
| 보상 카드 | `tower_reward_pick_state.gd` | grant 성공 후 card |
| 무혼 선택 | `runtime_perk_choice_confirm_flow.gd`·`runtime_perk_choice_audio.gd` | card로 교체; modal-open 및 flight 기존 큐 보존 |
| 합일 재료 | `runtime_perk_fusion_runtime_state.gd` | 실제 토글 성공 시 card |
| 부화 UI | `lingpet_overflow_choice_overlay_host.gd` | CHOICE/COMPARE card, CONFIRM click |
| 메뉴/캐릭터 선택 | 개별 audio controller + `menu_button_audio.gd` | 동일 큐 사양으로 사전 준비, SFX 버스 |
| 버튼 호버 | `ui_button_audio_feedback.gd` + 각 입력 오너 | 마우스 모션 진입만, `(scope,index)` dedupe, 최소 60ms |

## 게이트

- CI/pre-push: 각각 422개, 집합 차이 0. 신규 `sound_work1_ui_cues_smoke` 등재.
- `git diff --check`: GREEN (진행 중 스냅샷).
- 별도 gdtoolkit 파서: 변경/신설 GDScript 38개 구문 파싱 GREEN.
  Godot 타입 검사·경고·런타임 검증을 대체하지 않는다.
- Godot 임포트·경고 스캔: `measurement lane is busy` 차단 후 대기·재시도 중.
- 집중/역방향/헤드리스 로드/실창: 미실행.
- **부트 step 0 추가 디코드 6개 합계 ms: 미측정**.
  `run_sound_work1_qa.ps1 -Mode Decode`는 실제 step 0 카탈로그 포함을 확인한 뒤
  fresh process의 `ProjectResourceLoader.load_audio_stream`으로 각 파일 디코드/I/O
  시간을 측정하고 합계를 출력한다. 전체 부트의 병렬 wallclock 증가량과 구분한다.

### 준비한 생산 씰과 실행 제약

신규 씰은 6:6 활성화, 실제 플레이어의 150ms 지연/리셋 취소, 서브 대기 중 UI
재생 보존, 손바닥 아니오/ESC/모달 종료/라운드 리셋 4경로 정지, 예의 learn 단독,
노드 카드/end_work/disabled, 보상 grant 성공·실패, 호버 입력 종류·엣지·60ms를 검사한다.
기존 상점 생산 포인터 씰은 구매 card=1/trade=0, 판매 trade=1로 갱신했다.
실창 QA에는 확인창을 12.9초 유지한 뒤 실제 palm player 재생 유지 검사도 있다.
이 항목들은 아직 **실행 결과가 아니라 준비된 검증 범위**다. 역방향 3지점 제거
실행도 Godot GREEN 이후 진행해야 한다.

2026-09-06 22시대에 D: 여유 공간이 0이 된 것을 확인했다. 이후 약 0.7GB로
늘었지만, 아직 미생성 import 328개(해당 소스 합계 3,413,203,550 bytes)가 있다.
Godot 임포트 전에 추가 공간 확보가 필요하다. D: 파일시스템은 exFAT라 압축을
지원하지 않는다. 격리 캐시 이동·정리 명령은 자동 승인 검토에서 `blocked by policy`로
거절되었으며 실행되지 않았다. 다른 세션의 파일/캐시 삭제는 하지 않았다.

2026-09-06 23:57 재확인: D: 여유 934,805,504 bytes. 측정 레인 플래그의
LastWriteTime은 **23:48:16으로 갱신**되어 있었다. 따라서 이전 20:37 기준의
00:37 stale 예상은 더 이상 적용되지 않는다. 추가 갱신이 없으면 03:48:16 이후
가드의 4시간 stale 조건이 충족된다. 플래그 삭제/토큰 우회 없이 표준 래퍼를 재시도한다.
임포트는 관제탑의 공간 확보 이후 시작한다. 연장전 알림판 픽셀 증명은 관제탑 착지
판단에 남기고, 이 후보는 오디오 경로 증명을 수행한다.

## 기준선 의존성

기준 HEAD의 `serve_wait_indicator_renderer.gd`에는 연장전 알림판 그리기가 없다.
본 트리 WIP에는 해당 추가(118행 추가/3행 삭제)가 있다. 상태/입력/알림판 활성화
경로는 기준 HEAD에 있다. 렌더러는 별도 착지를 기본 가정으로 두며, 본 후보에
타 세션 WIP를 임의 편입하지 않았다. 오디오 경로 증명과 알림판 픽셀 증명을 구분한다.

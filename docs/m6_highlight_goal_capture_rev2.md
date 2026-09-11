# M6 rev2 — 득점 캡처 준비와 프레임 버퍼 해제

부모: `d29fa2686427ebc3ea14b7bf5055ba030284c2c8`.
브랜치: `codex/m6-highlight-budget-20260911`.
작업 트리: `C:/codex_gate_trees/m6_highlight_20260911`.
증거: `C:/codex_gate_trees/m6_highlight_evidence_20260911/rev2`.
본 트리 편집·착지·푸시 없음.

## 문제와 확인 범위

`D:/tmp/live_play_20260910_loadout/run9a_0218.log`의 득점 라벨은 67개 창,
각 `n=1`, 최대 8704us이며 7개 창이 1ms를 넘는다. 승격 커서는 31개 창,
평균 514.774us, 최대 1040us다. 전체 추출 행·행 번호·원본 SHA-256은
`run9_extracted.json`에 보존했다. run9에는 하위 라벨이 없으므로 그 로그만으로
특정 함수에 8704us를 귀속할 수는 없다.

생산 호출은 `match_score_event_controller` → `victory_highlight_recorder` →
`victory_highlight_frame_capture_state.request_goal_capture`다. 요청 함수에는
크롭/arming 외에 `_prune_frame_clips`도 있었다. 오래된 녹화 클립은 최대
108개의 760x750 RGBA 버퍼를 마지막 참조로 소유할 수 있다.

실제 Vulkan/RD 캡처와 생산 득점 컨트롤러를 사용하는 픽스처에서, 108개의
서로 다른 버퍼를 가진 오래된 클립을 해제했다. 최초 AB/BA의 동기 경로에서
해제는 13440/8090us, 크롭은 34/36us였다(`pixel_a2/result.json`).
이는 이 재현 조건에서 해제가 지배적이라는 증거이며 실판 하위 비용의 확정은 아니다.

## 변경과 관측 라벨

득점 호출은 기존 선택 규칙으로 ID를 구하고, 최대 3개 유지 ID와 작은 골
메타데이터를 등록한다. 대형 픽셀 버퍼 해제, 크롭 동기, 뷰포트 arming은
그 호출에서 실행하지 않는다. registry의 기존 `battle_perf_logger`를 recorder의
두 setter 순서 모두에서 캡처 상태로 전달하며 별도 logger는 만들지 않는다.

| 라벨 | 의미 |
| --- | --- |
| `physics.score_event.victory_highlight_record.select_clip_ids` | 기존 provisional 선택 ID 계산 |
| `physics.score_event.victory_highlight_record.request_goal_capture` | 요청 전체, 자식 `retain_ids`, `queue_goal` |
| `process.frame.victory_highlight_goal_capture` | 다음 process 신호의 준비 전체 |
| 위 라벨의 `prune_frame_clips` | 폐기할 클립 참조 목록 분리 |
| 위 라벨의 `arm_capture` | arming 전체, 자식 `pending_capture`, `viewport_update` |
| 위 `arm_capture.sync_blit_crop` | 크롭 전체, 자식 `viewport_texture`, `viewport_geometry`, `apply_texture`, `apply_crop` |
| `process.frame.victory_highlight_frame_retirement` | 이후 프레임의 픽셀 버퍼 해제 커서 |
| `victory_highlight.goal_capture_retry.*` | 기존 post-draw/readback 복구 경로에서 재시도한 arming의 하위 비용 |

부모 측정은 자식 비용을 포함한다. 서로 더해서 총비용으로 해석하지 않는다.
기존 `process.frame.victory_highlight_promotion`은 논리 샘플/이벤트 복사 전용으로 유지한다.

`STUTTER_M6_GOAL_CAPTURE_SYNC_REVERSE=1`로 시작한 프로세스는 비교용 동기 경로를
사용한다. 이 경우 `request_goal_capture.prune_frame_clips`와
`request_goal_capture.arm_capture.*`가 득점 라벨 아래에 나타난다.
기본값은 지연 경로이며 판정용 정상 플레이에서는 이 변수를 설정하지 않는다.

## 어느 프레임을 녹화하는가

생산 물리 득점을 수락한 렌더 회차를 G라 한다. 기존 정상 경로는 G의 물리
판정 중 blit을 arm하고 G의 draw/post-draw에서 읽기 요청을 제출했다.
자식 blit이 읽는 이미지는 물리 판정 시점에 이미 완성된 루트 이미지 G-1이다.
득점 뒤 공 리셋/점수판이 그려진 G의 루트 이미지로 바꾸지 않는다.

rev2는 G의 물리 판정 뒤 **처음 오는 `process_frame` 신호**에서 arm한다.
그 신호도 G의 draw 전이므로 같은 G-1 루트 이미지를 읽는다. 논리 승격 커서의
`Engine.get_process_frames() > queued_frame` 조건을 캡처 준비에 복제하면
G+1에서 arm하여 다른 이미지를 찍게 된다. 이를 금지하는 픽셀 반증을 추가했다.
`goal_sec`, 골 메타데이터, 프레임 리샘플링 및 0.5초 홀드 규칙은 유지한다.
비동기 바이트 도착 시각은 캡처 대상 프레임의 시각과 구분한다.

[Godot 4.6 SceneTree 신호 계약](https://docs.godotengine.org/en/4.6/classes/class_scenetree.html#class-scenetree-signal-process-frame)과
[4.6.2 메인 루프](https://github.com/godotengine/godot/blob/4.6.2-stable/main/main.cpp#L4519)의
물리 → process → 렌더 순서를 확인했다. 실제 검증은 아래의 RD 읽기 결과로 했다.
물리 판정 외부의 도구 호출도 다음 process 신호를 기다린다.

기존 pending/in-flight 포화, 뷰포트 퇴화 및 readback 오류는 기존 재시도와
복구 정책을 유지한다. 최초 process 준비 전에는 readback 콜백이 골 arming을
앞당길 수 없다. 준비 이후의 기존 post-draw/readback 재시도 경로는 유지한다.
30회 뷰포트 재시도 제한, 3연속 오류 폴백, 최종 골 링 복구를 다시 검증했다.

## 해제 커서와 소유권

process 준비에서 오래된 클립의 **작은 배열 참조 목록만 얕게 복제**하고 클립
등록을 제거한다. 픽셀 바이트는 복사하지 않는다. 원본 배열을 공유하는 재생/도구
소비자의 내용은 유지하며, 해제 커서는 별도 배열에서 참조를 하나씩 놓는다.

실제 해제는 G보다 뒤의 process 회차에서 하나의 2000us 예산으로 진행한다.
한 PackedByteArray의 해제는 중단할 수 없는 최소 단위이므로 예산을 약간 넘길
수 있다. 마지막 배치가 끝나면 신호를 끊는다. reset/release는 골 준비 신호,
해제 신호, 대기 메타데이터와 남은 버퍼 참조를 취소한다.

## 검증

- `focused_final.log`: 관련 스모크 7개, `PASS=7 FAIL=0 TOTAL=7`, wrapper exit 0.
  기존 CI·pre-push 등록 두 M6 스모크 중 score-route가 새 생산 경로 씰도 호출한다.
- `warning_a1.log`: 변경/추가 GDScript 7개, 경고 없음, exit 0.
- `load_final.log`: graceful shutdown 및 `Godot headless load check passed.`, exit 0.
- `harness_final.log`: 하네스와 기존 CI/pre-push 락스텝 검사 통과, exit 0.
- `pixel_budgeted/result.json`: Vulkan Forward+, RTX 5070. 1800x1500 framebuffer /
  900x750 canvas를 생산 normalized crop으로 760x750 캡처했다. 매 회차 바뀌는
  회색 프레임 표식으로 G-1을 식별하고 전체 바이트를 비교했다. AB/BA 모두
  즉시/지연 arming 회차가 G로 같고 캡처 전체 바이트도 동일, engine/wrapper exit 0.
- `negative_sync.log`: 동기 reverse 환경변수로 득점 중 arming/해제 재도입을
  검출, `PASS=0 FAIL=1`, engine/wrapper exit 1 as intended.
- `negative_late_pixel/result.json`: 한 렌더 회차를 더 기다리는 사본에서 arm
  회차 2→3, 픽셀 gray 0.6→0.8로 변경됨을 검출, engine/wrapper exit 1 as intended.
- `negative_retirement_alias.log`: 복제 없이 원본 배열을 해제하는 임시 패치가
  기존 attached 배열 손상을 검출, engine/wrapper exit 1 as intended. 소스 바이트
  복구 뒤 최종 스모크 GREEN을 확인했다.

최종 픽스처의 AB/BA 측정은 각각 다음과 같다. 실판 max 판정 수치가 아니다.

| 경로 | AB | BA |
| --- | ---: | ---: |
| 동기 득점 전체 | 13261us | 9084us |
| 그중 오래된 클립 해제 | 13089us | 8899us |
| rev2 득점 전체 | 64us | 83us |
| rev2 process 캡처 준비 | 50us | 69us |
| 이후 해제 커서 | 8회, max 2084us | 5회, max 2054us |

초기 픽스처 수정 과정의 실패 로그도 보존했다. `focused_a1.log`는 headless
루트 크기/비최종 선택 및 새 process 경계 미반영 테스트 실패, `pixel_a1.log`는
테스트 상수 `Logger`의 엔진 클래스명 충돌이었다. 생산 폴백을 완화하지 않고
명시 크기 뷰포트, 올바른 payload 조회와 process 경계, 상수명으로 수정했다.

전체 CI/nightly 완료를 주장하지 않는다. rev1에서 확인된 별도 Serin allowlist
STALE 항목은 변경하지 않았다. 실판 `victory_highlight_record max < 1000us`는
새 하위 라벨이 들어간 후속 플레이 로그로 관제탑이 판정해야 하며, run9 및
이 픽스처 결과로 그 판정을 대신하지 않는다.

재현: `godot/tools/run_m6_goal_capture_qa.ps1 -EvidenceDirectory <고유 경로>`.
레인 가드, BelowNormal 호출자, 고유 엔진 로그·userdata를 사용한다.

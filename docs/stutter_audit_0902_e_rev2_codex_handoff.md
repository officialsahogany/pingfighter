# 지시문 끊김조사 0902 배치 E 수정2 — 로딩 페이싱 컴포넌트를 걷어내라 (원인 확정 후 수정)

발행 2026-09-05 (관제탑 Claude). 대상 Codex. 근거 = `docs/stutter_audit_0902_g_loading_result_controltower_20260905.md`
(18레그 컴포넌트 매트릭스, 관제탑 직접 실측). 원 지시문 E 수정1 `docs/stutter_audit_0902_e_rev1_codex_handoff.md`, 착지 `bd89c816c`.

## 0. 확정된 사실

- E 수정1 의 세 컴포넌트 중 **로딩 페이싱(`battle_loading_frame_pacing_controller.gd`: 로딩 중 `Engine.max_fps` = max(사용자 캡, 240)·
  VSync 해제·2.5ms 예산)** 만이 첫 로딩을 느리게 만든다. 페이싱 OFF 프레임 p50 13.9ms(3/3) vs ON 36~43ms(15/15).
  깨끗한 레그 벽시계: OFF 29~45초, ON 47~86초.
- 준비분 일괄 수확·스텝 경계 선요청은 켜고 꺼도 프레임 p50 이 변하지 않는다(원인 아님). 유지한다.
- 페이싱 ON 에서 프레임당 약 36ms 가 `RenderingServer` 프레임(pre_draw→post_draw) 안에 있다(잔여 77%). 스크립트는 22%.
  **왜** 캡 해제·VSync 해제가 렌더 프레임을 36ms 로 늘리는지는 미확정(present/acquire 대기·DWM 합성·GPU 포화 후보).

## 1. 요구

### E2-1 — 페이싱 컴포넌트 제거 또는 기본 OFF (차단급)

1. 기본 동작을 **페이싱 없음**으로 되돌린다: 로딩 중 `Engine.max_fps`·VSync 를 건드리지 않는다(사용자 캡 72 그대로).
   방법은 둘 중 하나. (a) 컨트롤러·셸 훅·인트로/프레임 플로우 `finish_loading_pacing` 호출을 제거하고 스모크
   `stutter_e_rev1_loading_pacing_smoke.gd` 의 페이싱 씰을 삭제/전환, (b) 컨트롤러를 남기되 기본 비활성(명시적 opt-in 플래그) 으로 두고
   "비활성 시 `Engine.max_fps`·VSync 를 읽지도 쓰지도 않음" 씰 추가. 관제탑 추천은 **(a) 제거** — 켤 근거가 없는 코드는 남기지 않는다.
2. 복원 씰(정상·비정상 경로 스냅샷 복원)은 페이싱이 사라지면 대상이 없다 → 함께 정리. `battle_scene_shell.gd` 의 `_exit_tree` 훅도.
3. 일괄 수확·선요청·인트로 병렬 준비는 **그대로 유지**(각각의 씰도 유지).
4. 락스텝(CI/pre-push)에서 삭제된 스모크는 두 목록에서 같이 빼고 `verify_agent_harness.ps1` 통과.

### E2-2 — 렌더 서버 36ms 의 메커니즘 진단 (HIGH, 수정 아님)

배치 G 도구(`stutter_g_loading_probe`·`run_stutter_g_matrix.ps1 -Matrix attribution`)로 페이싱 ON 1레그·OFF 1레그를 돌려
`render_server_frame` 안을 나눈다: `RenderingServer.frame_pre_draw` 직후 → `frame_post_draw` 직전 사이에서 (i) `RenderingDevice`
스왑체인 acquire/present 대기, (ii) 실제 GPU 시간(`RenderingDevice.get_captured_timestamps*` 또는 `Performance.RENDER_*`), (iii) 텍스처
업로드 커밋 수/바이트를 분리 라벨로 기록. 결론은 "present 대기 / GPU 포화 / 업로드" 중 하나로, 그렇지 않으면 미확정으로 남긴다.
이 결과는 향후 "로딩 중 캡 해제" 류 제안을 막는 GRT 후보 근거가 된다.

### E2-3 — 수락

- 단독 실행·companion 0·같은 캐시·smasher S1 픽스처, `run_stutter_g_matrix.ps1 -Matrix commit` 은 역패치가 필요하니 대신
  `-Matrix attribution` 을 수정 전/후 각 3레그(새 프로세스) 실행. 수락 = 수정 후 확정→워밍업 **프레임 p50 13.9ms, 벽시계 ≤ 45초 3/3**,
  수정 전 대비 벽시계 감소. 역검증 = 페이싱을 다시 켠(코드 되돌린) 1레그에서 p50 36ms 이상 재현(RED).
- 표준 게이트: 오너 스모크(E 계열 6종), 경고 스캔, 헤드리스 로드, diff --check, 하네스 검증기.
- 실플레이 판정(LiveGate 40초·25초)은 착지 뒤 관제탑이 사용자에게 1판 요청한다. Codex 가 대신 주장하지 마라.

## 2. 하지 말 것

- 일괄 수확·선요청 코드를 페이싱과 함께 걷어내지 마라(무해가 실측됨).
- 헤드리스 프로브의 캡 핀 로직(G4, `loading_pacing_observed`)은 유지 — 페이싱이 사라지면 자연히 72 유지가 관측된다.
- 매트릭스 실행 중 다른 Godot 을 띄우지 마라. 사용자 에디터·게임 종료 금지(있으면 대기).

## 3. 회신

수정 전/후 attribution 3+3 레그 표(벽시계·p50·p95·n·render_server_frame 합), 역검증 1레그, E2-2 분리 라벨 표와 결론(3택1/미확정),
게이트 최종 라인·래퍼 exit, 삭제/유지 파일 목록. 확정/유예/차단/미검증 구분.

## 4. 트리 위생

편집 sparse 트리(`D:\codex_tmp\bosspong_stutter_e_rev2_<tip>`), 측정은 배치 G 게이트 트리 `D:\codex_tmp\bosspong_g_gate_4e6817c99`
재사용(현재 `9d5817bfe`, 임포트 캐시·WAV 산출물 시딩 완료). 다른 세션 Godot 과 순차. 후보는 브랜치 커밋, 착지·푸시는 관제탑.

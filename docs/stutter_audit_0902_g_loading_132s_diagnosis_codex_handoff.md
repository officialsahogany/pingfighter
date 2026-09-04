# 지시문 끊김조사 0902 배치 G — 첫 로딩 132초의 원인을 확정하라 (진단 전용, 수정 금지)

발행 2026-09-05 (관제탑 Claude). 대상 Codex. 배치 F(전투 더블링)와 **별건·별 트리**. 이 배치는 원인을 **확정**하는 것이 산출물이며
코드 수정은 진단 플래그·라벨 추가에 한정한다. 수정은 G 수정1 에서 따로 발주한다.

## 0. 증거 (원인 미확정 상태를 그대로 적는다)

| 세션 | 코드 | 첫 로딩 | 확정→워밍업 | 프레임 p50 | 경합 | 출처 |
|---|---|---|---|---|---|---|
| 9/4 3차 실판 | 배치 E 착지 직후 | **38.2초** | — | 13.9ms | companion 0 | `docs/stutter_audit_0902_*` 실판 기록 |
| 9/4 23:05 | E 수정1 포함 | **238초** | 185.6초, n=2,485 | 71.7ms | **companion 있음** | `user://logs/godot2026-09-04T23.05.53.log` |
| 9/5 01:26 | E 수정1 포함 | **132.2초** | 103.0초, n=1,700 | 59.0ms | companion 0, editor_f5 | `D:\tmp\stutter_audit_0902\live_play_20260905_0126\godot.log` |

- 워밍업 구간 프레임이 13.9ms → 59~72ms 로 4~5배. 프레임 수(1,700)는 줄지 않았다. 즉 "프레임당 일이 늘었다".
- `[BootWarmup-Slice]` 96개, p50 102ms·최대 681ms, **합계 13.3초**. 103초를 설명하지 못한다. 나머지 90초가 어디에 있는지가 핵심 질문.
- 두 판 모두 LiveGate 무효(`headless_baseline_invalid`, `charselect_idle_under_60s`). 판정 도구로 쓰지 말고 경계 마커만 쓴다.
- 같은 세션의 에디터 Output 에 `QueuePresentKHR VK_ERROR_SURFACE_LOST_KHR` 스팸(에디터 프로세스). 계측 플래그 5종 ON.
- E 수정1(`bd89c816c`)은 **용의자**다. 로딩 경로에서 그 사이 바뀐 유일한 코드지만, 위 두 판은 A/B 가 아니다.

## 1. 요구

### G1 — E 수정1 역검증, 교차 반복 (차단급)

새 프로세스·에디터 없음(단독 실행)·companion Godot 0·같은 로드아웃(smasher)·같은 캐시 상태(콜드=`.godot/imported` 그대로,
셰이더 캐시 포함 상태를 명시)에서 **제거 → 유지 → 유지 → 제거 → 제거 → 유지** 6판. 지표 = LiveGate 경계 마커로 계산한
`selection_confirm→boot_warmup_finished`(총시간·프레임 수·프레임 p50/p95/max)·`→battle_playable`·총 로딩.
"제거"는 두 방식 모두 보고: (i) 커밋 단위 — E 수정1 16경로를 되돌린 빌드, (ii) 컴포넌트 단위 — 페이싱 캡(240)·준비분 일괄 수확·
스텝 경계 선요청을 각각만 끈 빌드. 세 컴포넌트 모두 기존 역검증 환경변수가 있다 — 페이싱 캡
`battle_loading_frame_pacing_controller.gd` `DISABLE_LOADING_PACING_REVERSE_FIXTURE_ENV`, 일괄 수확 `project_resource_loader.gd`
`THREADED_TEXTURE_BATCH_HARVEST_REVERSE_FIXTURE_ENV`, 선요청 `battle_boot_warmup_controller.gd` `CROSS_STEP_LOOKAHEAD_REVERSE_FIXTURE_ENV`.
새 플래그를 만들지 말고 이 셋을 자식 프로세스 환경에 넣어 레그를 만든다.
판정 용어: **E 제거 시 개선 = GREEN(용의자 확정), 재활성화 시 악화 = RED 재현**. 1판 대 1판은 증거가 아니다.
자동 하네스 허용(배치 F 의 `run_stutter_f_probe.ps1`/전투 probe 재사용 가능). 사용자 플레이는 이 배치에서 요구하지 않는다.

### G2 — 프레임당 59ms 의 내용을 채워라 (HIGH)

슬라이스 합 13.3초 밖의 90초를 지목한다.
1. 로딩 구간에서 프레임 링을 arm 할 수 있게 확장(현재는 전투 stage 진입에서 arm). 프레임 ID·단조시각·physics tick·draw 누적으로
   워밍업 프레임 200개 이상을 덤프. residual(미귀속) 비율을 보고.
2. 일괄 수확의 한 프레임당 텍스처 커밋 수와 시간(GPU 업로드는 `RenderingServer` 호출 구간으로), 스레드 하베스트 대기(`load_threaded_get`
   블로킹 여부), 선요청으로 늘어난 스크립트 컴파일 수를 라벨로 분리. `try_resolve_finished_threaded_prewarm` 안에서 IN_PROGRESS 경로를
   `load_threaded_get` 으로 동기 대기하는지 코드로 확인하고 씰.
3. 페이싱 컨트롤러가 실제로 적용됐는지(`Engine.max_fps` 관측값, VSync 상태)를 로딩 중 매초 로그. 240 이 아니었다면 왜인지.

### G3 — 관찰자 분리 (HIGH)

같은 빌드(E 수정1 유지)에서 2×2×2: 에디터 F5 vs 단독 실행 × 플래그 5종 ON vs perf 로그·샘플만 vs 전부 OFF × 각 2회.
에디터 F5 레인은 에디터 창을 가린 상태와 최소화한 상태를 구분. 로딩 총시간과 프레임 p50 표. 이 표가 F7(전투)과 짝이 된다.

### G4 — 헤드리스 프로브 캡 핀 충돌(L 수정3 R7) 해소 (MEDIUM)

`battle_perf_live_gate_headless_probe.gd` 가 매 프레임 72 로 되돌리는 핀을 로딩 페이싱 활성 구간에서는 멈추고
`loading_pacing_observed` 를 기록. 이게 있어야 헤드리스 A/B 가 의미를 갖는다. G1 은 이것 없이 단독 실행 실창으로 먼저 간다.

## 2. 하지 말 것

- E 수정1 로직·L 게이트 판정 수정 금지(진단 플래그·라벨·핀 조건만). 원인을 "추정"으로 고치지 마라.
- 배치 F 하네스와 **동시에** 돌리지 마라(companion 0 조건 위반). 두 배치가 같은 기계면 순차.
- 스매셔 상승무공 반쪽 랜딩 오류(전투 중 165회)는 관제탑 처리 중. 로딩 구간 측정에는 영향이 없어야 하지만 `battle_first_3s` 에는
  섞일 수 있으니 그 수치는 참고만.
- 사용자 게임·에디터 종료 금지, 헤드리스 `--import` 금지, 표준 래퍼(`-AllowDuringPlay`·BelowNormal·고유 로그) 사용.

## 3. 회신

G1 6판 표(레그별 총시간·n·p50·p95·max, 캐시 상태, 경합 스냅샷), G2 90초의 귀속 표(라벨별 합계·프레임당 max), G3 2×2×2 표,
G4 착지 여부. 결론은 다음 넷 중 하나로만: **E 수정1 확정 / 에디터·플래그 관찰자 확정 / 둘의 결합 / 미확정(무엇이 더 필요한지)**.
확정/유예/차단/미검증 구분, 래퍼 exit 와 최종 라인 인용.

## 4. 트리 위생

편집은 sparse 트리(`D:\codex_tmp\bosspong_stutter_g_<tip>`), 측정은 풀 체크아웃 트리 1개(LFS smudge 허용, 배치 F 게이트 트리
재사용 가능하되 동시 실행 금지). 후보는 브랜치에 커밋. 본 트리 착지·푸시는 관제탑. 착지 후 트리 삭제·경로·크기 보고.

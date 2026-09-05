# 지시문 끊김조사 0902 배치 H 수정1 — H 는 사다리를 지웠지만 로딩은 안 줄었다. 임계 경로는 스크립트·오디오 준비 대기다

발행 2026-09-05 (관제탑 Claude). 대상 Codex. 선행 = 배치 H 후보 `e5bdc7a8a`(관제탑 착지, 아래 실측 첨부), 원 지시문
`docs/stutter_audit_0902_h_loading_frame_count_codex_handoff.md`, 코덱스 결과 `docs/stutter_audit_0902_h_loading_frame_count_codex_result_20260905.md`.

## 0. 관제탑 실측 (게이트 `bosspong_g_gate_4e6817c99` @ afd52a6a8 + H 오버레이, 단독 실행, smasher S1, dwell 1초, -StopAtWarmup)

| | 워밍업 프레임 | 벽시계 | p50 | 오염 |
|---|---|---|---|---|
| H 이전 (E 수정2 A1~A3) | 2,990 / 2,831 / 1,756 | 57.0 / 49.9 / 29.5s | 13.9ms | 0/0/0 |
| **H 이후** | **2,683 / 1,670 / 1,712** | **49.6 / 28.8 / 31.3s** | 13.9ms | 4 / 0 / 2 companion 이벤트 |

분포가 겹친다. 깨끗한 H 레그(1,670·28.8s)는 H 이전 최선(1,756·29.5s)과 같다. **H 는 로딩 시간을 유의하게 줄이지 못했다.**
그러나 H 가 겨눈 것은 실제로 사라졌다(서브스텝 프레임, H 이전 A1 vs H 이후 leg1):

| 서브스텝 | H 이전 | H 이후 |
|---|---|---|
| 12 . active_item_runtime | 849 | **0** |
| 17 . 01_active_item | 163 | **0** |
| 17 . 03_mythic_cinematic.host.build_poll | 161 | **0** |
| 02 . battle_resources_script_ready_poll | 248 | 280 |
| **11 . result_script_ready_poll** | (표 밖) | **298** |
| 11 . 00_battle_scene_config | (표 밖) | 215 |
| 02 . sub_00_ball_runtime_128 | 68 | 222 |
| 08 . 오디오 stream loading.status_poll 합 | (표 밖) | ≈330 |
| 17 . 12_tower_ascent_runtime.instance.request_poll | 133 | 129 |
| 12 . 01_mythic_item_runtime.01_audio_router / 03_context_builder / 15_throw_bonus | 131(합) | 153 / 104 / 100 |
| 17 . 07_selected_character.smasher.21_smasher_overdrive_state | — | 131 (R9 착지 후 신규) |
| 17 . 11_lingpet_rail_card | 80 | 125 |
| 13 . prewarm_update.13_lingpet_egg_runtime | 174 | 115 |

해석: 사다리 하나를 지우면 다음 대기에 더 빨리 도달할 뿐이다. **임계 경로 = 스레드 스크립트 준비(result·battle_resources·tower_ascent
instance ≈ 700프레임) + 오디오 스트림 로딩 폴링(≈330) + 100~200프레임짜리 초기화 10여 개.** 메인 스레드는 그 동안 13.9ms 프레임을
빈손으로 돌린다. 결과 화면 스크립트는 **step 11 에서야 요청**하고 `STAGE_CLEAR_RESULT_USE_SUB_THREADS := false` 다.
프레임 수 분산(1,670~2,990)도 크다 — 원인 미확정(companion 오염·스레드 컴파일 타이밍·캐시 상태).

## 1. 요구

### H1-1 — 모든 스레드 요청을 부트 첫 프레임(또는 캐릭터 선택 유휴)으로 앞당겨라 (차단급)

결과 화면 스크립트, battle_resources 스크립트, tower_ascent 런타임 인스턴스 스크립트, step 08 오디오 스트림 전부, 그리고 step 11~17 이
나중에 요청하는 모듈 스크립트를 **확정 직후 첫 프레임에 일괄 요청**하라(선택 캐릭터 필터 유지). 슬롯/한도는 배치 H 의 텍스처 배치(8)와
같은 계약으로 스크립트·오디오에도 in-flight 한도를 두고, 요청은 requester 가 소유·터미널 get 으로만 닫는다(GRT-005 계약 준수).
`STAGE_CLEAR_RESULT_USE_SUB_THREADS` 를 true 로 바꿀지는 측정으로(컴파일 락 경합 vs 병렬). 씰: 요청 시각이 확정 후 ≤ 2프레임,
`*_script_ready_poll`/`instance.request_poll`/`stream.loading.status_poll` 프레임 합 ≤ 150.

### H1-2 — 대기 프레임에 다른 초기화를 채워라 (H1 확대) (차단급)

배치 H 의 스케줄러는 startup→item 초기화만 겹친다. 위 스크립트·오디오 대기 동안 **이미 준비된 모듈의 초기화·프리웜 스텝(12·13·15·17 의
독립 항목)을 24ms 예산까지 진행**하라. 순서 계약(update/ball/draw 그룹 순서, intro/PSO 장벽, 첫 redraw 장벽)은 유지. 씰: 합성 픽스처에서
대기 프레임의 예산 사용률 ≥ 60%, 실측에서 "빈손 프레임"(step 작업 < 1ms) 비율 ≤ 20%.

### H1-3 — 100~200프레임 초기화 항목 10개 분해 (HIGH)

`02.sub_00_ball_runtime_128`(222), `11.00_battle_scene_config`(215), `12.mythic audio_router/context_builder/throw_bonus`(153/104/100),
`17.smasher_overdrive_state`(131, R9 신규), `17.lingpet_rail_card`(125), `13.lingpet_egg_runtime`(115), `13.runtime_perk_state`(90).
각각 "왜 프레임당 한 단계인가"를 분해하고 콜드 생성·시트 대기·폴링 중 무엇인지 표로. 상위 5개를 H1-1/H1-2 위에서 ≤ 30프레임으로.

### H1-4 — 프레임 수 분산 원인 (MEDIUM)

같은 조건 3레그가 1,670~2,683. `analyze_stutter_h_loading.py` 로 레그 간 서브스텝 차이표를 만들고, 변동이 큰 항목(스레드 컴파일? 캐시?)을
지목. companion 오염 레그는 분리.

### H1-5 — 수락

배치 H 와 같다: 게이트 트리(HEAD 로 갱신) attribution 3레그 -StopAtWarmup, companion 0, smasher S1 dwell 1초, **≤ 600프레임·≤ 20초 3/3**,
p50 13.9 유지, 전투 첫 사용 스파이크 회귀 없음(배치 F 정지 지표), 캐릭터 필터 씰 유지. H1-1 만으로 ≤ 1,000 이면 중간 보고.

## 2. 하지 말 것

원 지시문 §2. 추가: 배치 H 가 착지한 텍스처 배치/스케줄러/캐릭터 필터를 되돌리지 마라. `battle_resources.gd` 는 본 트리에 타세션 리팩터 WIP
(+360, 전환 텍스처 프리웜 컨트롤러 분리)가 있다 — HEAD 의 H 변경과 다르니 본 트리 파일을 후보 기준으로 덮지 말고 HEAD 기준으로 작업.

## 3. 회신

전·후 3레그 표(프레임·벽시계·p50·companion), 서브스텝 표 전·후(요청 시각·대기 프레임), 빈손 프레임 비율, 게이트 최종 라인. 확정/유예/차단/미검증.

## 4. 트리 위생

편집 sparse(`D:\codex_tmp\bosspong_stutter_h_rev1_<tip>`), 측정은 G 게이트 트리(`bosspong_g_gate_4e6817c99`, HEAD 체크아웃 갱신). 다른 세션
Godot 과 순차. 후보 브랜치 커밋, 착지·푸시는 관제탑.

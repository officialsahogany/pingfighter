# 지시문 끊김조사 0902 배치 F 수정1 — 1차 부분 후보(`f6f303ef8`) 접수, 보류 동의, 다음 라운드 요구

발행 2026-09-05 (관제탑 Claude). 대상 Codex. 원 지시문 `docs/stutter_audit_0902_f_doubling_components_codex_handoff.md`
(F1~F8, `491e34498`). 후보 보고서 `docs/stutter_audit_0902_f_doubling_components_codex_result_20260905.md`(후보 트리).

## 0. 관제탑 판정

**접수, 착지 보류에 동의.** 후보 커밋은 코드 28 + 문서 1 로 깨끗하다(워크트리의 `.import`/`.uid` 변경은 커밋에 없음, 확인).
보고서의 보정 5건은 전부 맞고 원 지시문 F8 에 이미 반영했다. "성능 합격 아님·미측정은 0 으로 대체하지 않음" 자세도 맞다.

관제탑이 본 트리에서 확인한 것:
- 본 트리 `run_headless_load_check.ps1` = **GREEN**(exit 0). 후보 트리의 헤드리스 RED 는 sparse 에셋 부재로 인한 폴백 경로
  실행 때문이다. 그 경로에서 드러난 **HEAD 잠복 결함 2건**은 관제탑이 직접 고친다(아래 §3). Codex 는 손대지 마라.
- 후보 경로 28개 중 본 트리 WIP 와 겹치는 파일 5개: `battle_perf_logger.gd`(+69, **다른 세션의 프레임 링 배선 변형**),
  `battle_scene_teardown_lifecycle.gd`(+6, 하이라이트 레코더 해제), `active_item_runtime_update_driver.gd`(+21, 캠프파이어 갱신 게이트),
  `lingpet_egg_runtime.gd`(+163/−31, 마운트 연출 상태), `active_item_runtime_update_driver_smoke.gd`(+49). 착지 시 3-way 는 관제탑이 한다.
- HEAD 드리프트: `battle_boot_resource_prewarm_controller.gd` 가 `ea9ff5b1a` 이후 HEAD(`e23b152d3`+)에서 바뀌었다. 재기반 필요.

## 1. 요구

### R1 — 현재 HEAD 로 재기반하고 커밋을 셋으로 갈라라 (차단급, 착지 전제)

관제탑이 계측만 먼저 착지해 다음 실플레이에서 아이템별·승리 하위·프레임 링 데이터를 받을 수 있어야 한다.
1. (a) **계측 전용**: F1 아이템 키 라벨, F2 하위 라벨, F6 update driver 라벨 + 프레임 링 배선, `analyze_stutter_f_samples.py`, 문서.
   행동 변화 0 이어야 한다(라벨·링은 플래그 뒤). 씰: 플래그 꺼진 상태에서 기존 스모크 전부 GREEN, 라벨 추가 외 diff 없음.
2. (b) **F3 보상 캐시**(행동 변화: 스냅샷 재사용·무효화 경계). 전용 스모크 + 역검증 동봉.
3. (c) **F4 영물 전환 프리웜 이동**(행동 변화: step 10 대기 계약). 전용 스모크 + 역검증 동봉.
각 커밋은 단독으로 게이트를 통과해야 한다. (a) 는 즉시 착지 대상, (b)(c) 는 R5 측정 뒤 착지.

### R2 — 프레임 링 배선을 본 트리 WIP 변형과 대조하라 (HIGH)

본 트리에는 커밋되지 않은 링 배선 변형(115줄, 한국어 주석, `arm_frame_ring_for_battle`/`ring_target_stage` 없음)이 있다.
패치: `D:\tmp\stutter_audit_0902\f_rev1_inputs\main_wip_battle_perf_logger_ring_wiring.patch`. 후보와 55줄 다르다.
**후보가 정본**이다. WIP 에만 있는 것(퍼널 위치·게이트 순서·주석의 계약 문구)을 검토해 필요한 것만 흡수하고, 차이표를 보고서에
남겨라. 착지 시 WIP 변형은 폐기한다(관제탑 처리). GRT-031(반쪽 랜딩)의 "연결부 부재 → 덤프 0건 RED" 씰은 유지.

### R3 — 게이트는 풀 트리에서, 기준 RED 와 후보 RED 를 표로 갈라라 (HIGH)

원 지시문 §4 의 풀 체크아웃 게이트 트리 1개(`D:\codex_tmp\bosspong_f_gate_<tip>`, LFS smudge 허용)를 쓰라. sparse 트리의
헤드리스·시각 QA RED 는 증거가 아니다. 보고서에 언급한 다음은 **pristine HEAD 재현 여부**를 같은 풀 트리에서 확정해 표로:
- `victory_highlight_replay_smoke` "highlight finish must fall through loot failure…" (pristine 재현 주장)
- boot smoke 의 staged threaded loading-screen / 18-ray impact-burst 단언 (pristine 재현 주장)
- `feedback14_upgrade_card_ui_smoke` (승인 스탬프 에셋 부재 — 풀 트리에서 재판정)
- 보상 Vulkan QA `Z16 comparison fixture` raw level 2 vs effective level 3 기대 불일치 — **어느 쪽이 계약인지** 문서
  (`docs/feedback13_*`, 업그레이드 모달 오너 체크리스트)로 판정하고, QA 기대값 변경은 근거 문서 인용과 함께만.
pristine 재현이 확정된 항목은 관제탑 삼각(수리 캠페인)으로 넘긴다. 후보 원인이면 후보에서 고친다.

### R4 — 사용자 플레이 없이 주인을 지목하는 측정 하네스 (HIGH)

실플레이는 마지막 판정용이다. 주인 지목은 자동화한다(풀 트리, 실제 에셋, windowed 또는 headless 허용, 표준 래퍼).
1. **F1**: 실제 전투 씬에서 smasher 가 얻을 수 있는 액티브 아이템 전부를 각각 **새 프로세스**에서 첫 사용 1회 → 
   `physics.items.active_runtime.<key>` max 표. 6.8초의 주인을 지목하고, 콜드 자원을 부트 프리웜으로 옮긴 뒤 같은 하네스로
   ≤4ms 를 보여라. 역검증: 프리웜 등록 제거 → RED.
2. **F2**: 스테이지 1~7 각각 클리어를 하네스로 유발 → 승리 하위 라벨 max 표. 상위 1~2개를 선준비/슬라이스로 옮기고 ≤8ms.
   첫 프레임 타이밍·픽셀 동일(760x750 캡처 전후).
3. **F4**: 스테이지 2~7 진입을 하네스로 유발 → 진입 후 5초 `physics.shell.total`/`draw.shell.total` max 와 step.6·필러 HUD
   하위 라벨. 962ms step.6 의 내용을 분해해 옮기고 씰(physics ≤8ms, draw ≤12ms). 4 진입 벽시계 전·후.
4. **F3**: 보상 화면을 선택지 3세트로 열고 200프레임 `draw.scene.tower_reward_pick` p95 ≤4ms. 캐시 off 역검증(p95 상승 = RED).
5. **F5**: `battle_playfield_scene_drawer` 기존 하위 라벨(`01.actors.total` 등)을 프레임 단위(링)로 정렬해 p95 기여 상위 3개를
   지목 → 최적화 → S1~4 하네스 2분 draw p95 ≤8ms.

### R5 — 회신 형식

원 지시문 §3 + F8 정지 지표(n<100 창 수·Boundary proc 최댓값·컴포넌트 max ≥250ms). 컴포넌트 표는 보고서 §2 형식(전체/교집합
분리) 유지. 확정/유예/차단/미검증 구분. 래퍼 exit 와 최종 라인 인용. 실플레이 S1~4 각 2분 정본 표는 (a)(b)(c) 착지 후 관제탑이
사용자에게 요청한다 — Codex 가 대신 주장하지 마라.

## 2. 하지 말 것

원 지시문 §2 그대로. 추가: 본 트리 WIP 5파일을 후보에 끌어오지 마라(관제탑이 3-way). HEAD 잠복 결함 2건(§3)은 건드리지 마라.

## 3. 관제탑 직접 수리 (Codex 범위 밖)

- `godot/scripts/ui/character_select_prewarm.gd:245` — `Array[String]` 반환 함수가 조건식 배열 리터럴을 반환(GRT-051).
  에셋 부재 폴백 경로에서만 실행되어 본 트리에서는 잠복. 관제탑이 타입 배열로 고쳐 착지.
- `godot/scripts/resources/project_resource_loader.gd:963` `push_warning(template % path)` — `%s` 없는 템플릿이 들어오면
  포맷 오류. 호출자 템플릿 감사 후 관제탑이 고침(템플릿에 `%s` 가 없으면 그대로 출력하도록 방어).

## 4. 트리 위생

원 지시문 §4(sparse 편집 + 풀 게이트 트리 1개, LFS skip-smudge 는 편집 트리만). 후보 트리의 미커밋 `.import`/`.uid` 변경은
커밋에 넣지 않은 것이 맞다. 게이트 트리는 착지 후 삭제하고 경로·크기를 보고.

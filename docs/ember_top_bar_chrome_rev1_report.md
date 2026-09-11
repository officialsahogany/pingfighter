# Ember 상단 띠 rev1 후보 보고

2026-09-11. 트리 `D:/codex_tmp/bosspong_ember_top_bar_chrome_20260911`,
브랜치 `codex/ember-top-bar-chrome-20260911`에서
`2a678799e98dc50c4098c6b406ddafca39928f52`에 이어 작업했습니다.
본 트리 편집·통합·푸시는 하지 않았습니다. 최종 후보 SHA는 완료 응답에 별도로 적습니다.

**기능 GREEN: 기존 7종 스모크 PASS=7 FAIL=0 TOTAL=7, wrapper exit 0.**
접촉 GDScript 11개 경고 0, 헤드리스 로드 정상 종료, diff check exit 0입니다.
Vulkan 1920×1080 / 2560×1440 / 3440×1440 각각 7캡처, 총 21캡처를
완료했고 각 wrapper exit 0, ObjectDB 누수 0입니다. 성능 측정이나 전체 전투
플레이 수락으로 확대하지 않습니다. nightly 전체는 실행하지 않았습니다.

## R1: 쿼드 전체를 홈 안에 배치

소켓 기하의 높이 범위는 중심 대비 `[-0.1775, +0.20] × icon_height`입니다.
소켓 바닥을 `groove_bottom - 0.06 × groove_height`에 고정하고,
불꽃 쿼드 바닥을 소켓 꼭대기에 맞췄습니다. 불꽃의 몸체/쿼드 높이 비율
0.82도 포함하여 다음 식으로 역산합니다.

`icon_height = groove_height × 0.90 / (1 / 0.82 + 0.3775) × fit`

따라서 fit=1일 때 쿼드 위 여백은 홈 높이의 4%입니다. 좁은 가로 공간에서는
fit에 따라 더 작아집니다. 실루엣·흔들림·꺼짐·불티는 같은 새 불꽃 앵커를
사용합니다. 연출 포락/시간은 그대로이며, 띠가 없는 경로는 기존 0.62 계수와
앵커를 유지합니다. 비트맵이나 셰이더를 바꾸지 않았습니다.

화면 좌표, px. 7/7 및 최대 12슬롯에서 양쪽이 같은 높이입니다.
전 값은 반증 실행에서 기존 높이/앵커를 실제로 되살려 측정했습니다.

| 해상도 | 홈 y 범위 | 전 쿼드 y 범위 | 후 쿼드 y 범위 |
|---|---:|---:|---:|
|1920×1080|16.6831–52.9577|2.8919–41.4529|18.1341–43.0642|
|2560×1440|22.0775–70.4437|3.6892–55.1039|24.0121–57.2522|
|3440×1440|22.0775–70.4437|3.6892–55.1039|24.0121–57.2522|

픽셀 검사는 3해상도 × 7/7·8/12 × 좌우 = 12프로파일입니다. 같은 슬롯의
꺼진 상태와 비교해 휘도 증가 20/255 초과 및 불꽃의 청색/적색 조건을 함께
검사했습니다. 실제 검출 불꽃은 프로파일당 962–2923픽셀로 공허 통과가 아니며,
**띠 상단 테두리 위 0픽셀, 홈 상단 위 0픽셀**입니다. 각 행의 휘도·차이·개수는
[프로파일](qa_evidence/ember_top_bar_chrome_rev1/flame_column_luminance_profiles.json),
쿼드/픽셀 수치는 [측정표](qa_evidence/ember_top_bar_chrome_rev1/pixel_measurements.json)에 있습니다.
연출 중 불티/연기는 이 정지 상태 제한 대상이 아닙니다.

## R2: 좌우 독립 충돌 게이트

보스 구슬의 원 내부보다 실제 아틀라스 프레임 쿼드가 큽니다. 기존 필러 레이아웃이
정한 중심/반경을 사용하고, 구슬 렌더러의 실제 target rect를 만드는
`get_state_atlas_draw_rect()`를 공유합니다. 새 오브 위치 계산식은 없습니다.
이 프레임 footprint는 폴백 상태에서도 구슬을 위한 예약 영역으로 유지합니다.

기존 통화 배치, 플레이어 스킬 클러스터 bounds, Stage 1 스킬 카드 레이아웃의
rect와 추가 화면 HUD rect를 scene drawer → stakes → chrome으로 전달합니다.
명판을 8px 팽창한 영역이 해당 측 HUD와 만나면 그 명판 region만 발행하지 않습니다.
레일은 기존 명판 미표시 경로를 따릅니다. 좌측 충돌은 통화의 inside 경로를 강제합니다.
리테인드 키는 `left_plaque_visible`과 `right_plaque_visible`을 따로 포함합니다.

명판 원 rect와 보스 프레임 rect의 교차 면적, px²:

| 해상도 | 전 / 충돌 검사 OFF | 후 / 표시된 명판 |
|---|---:|---:|
|1920×1080|2706.7231|0|
|2560×1440|4852.8877|0|
|3440×1440|4852.8799|0|

QA에는 실제 보스 아틀라스, 플레이어 스킬 클러스터, 달지 스킬 카드와 함께
**좌상단 플레이어 아이콘 3개짜리 QA 행**을 넣었습니다. 이 행은 테스트용 위치이며
게임의 실제 플레이어 클러스터를 위로 옮긴 것이 아닙니다. 행을 정상 간격으로
두는 3필수 상태와 명판에 일부러 겹치는 `left_skill_collision`을 별도로 캡처합니다.
그리는 rect와 충돌 입력 rect가 동일하며, 후자는 세 해상도 모두 좌측 명판 숨김과
inside 통화를 실제로 렌더합니다.

## 게이트와 반증

- 최종 스모크: `PASS=7 FAIL=0 TOTAL=7`, wrapper exit 0.
  chrome smoke는 `ok checks=1947`이며 아래 정방향 씰을 출력합니다.
  `EMBER_REV1_SEALS flame_containment=PASS boss_overlap=PASS left_inside=PASS independent_keys=PASS`.
- 충돌 검사를 임시로 끄면 `FAILED checks=1947 failures=13`, wrapper exit 1.
  `R2 visible boss overlap must be zero (3440.0, 1440.0)`와
  `before=4852.8799 after=4852.8799`를 확인했습니다.
- 기존 불꽃 높이/앵커를 임시로 되살리면 `FAILED checks=1947 failures=252`,
  wrapper exit 1. 3해상도 × 7/12에서 `R1 quad top inside groove` 실패를 확인했습니다.
  소켓 경계 단언들도 함께 실패하며 모두 로그에 남겼습니다.
- 두 반증 뒤 대상 2파일 SHA-256이 반증 전과 같음을 확인했습니다.
  `REV1_REVERSE_RESTORE hashes=2/2 identical=true`; 원복 후 7종을 다시 통과했습니다.
- 경고 스캔: 접촉 11스크립트, warnings=0, exit 0.
  헤드리스 로드: `[ApplicationQuitCoordinator] graceful headless shutdown complete`, exit 0.
- 픽셀: `EMBER_REV1_PIXELS profiles=12 nonvacuous=PASS above_border=0 above_groove=0 quad_bounds=PASS boss_overlap=0`.
- CI/pre-push inventory: 464개 일치, missing=6 / allowed=6 / new=0 / stale=0 / errors=0.
  기존 승인된 누락 6개는 실행 통과로 세지 않았습니다. 테스트 목록 변경은 없습니다.
- 실제 QA 프로세스는 windowed / Vulkan mobile, BelowNormal, PID·시각 고유 로그를 사용합니다.

## 캡처와 재현

각 해상도에서 7/7 정지, 8/12 부분, 차감 중간, row OFF, 7슬롯 꺼짐,
12슬롯 꺼짐, 좌측 강제 충돌을 캡처했습니다. 차감 캡처의 실제 envelope elapsed와
draw count는 로그에 보존합니다. 최대 row draw는 26/40입니다.

- [3440 정지 상단](qa_evidence/ember_top_bar_chrome_rev1/top_static_7_7_3440x1440.png)
  / [보스 확대](qa_evidence/ember_top_bar_chrome_rev1/boss_zoom_static_7_7_3440x1440.png)
- [1080 부분 상단](qa_evidence/ember_top_bar_chrome_rev1/top_compressed_8_1920x1080.png)
  / [1440 차감 상단](qa_evidence/ember_top_bar_chrome_rev1/top_deduction_2560x1440.png)
- [좌측 충돌·통화 이동](qa_evidence/ember_top_bar_chrome_rev1/top_left_skill_collision_1920x1080.png)
- [원본 및 좌표 JSON](qa_evidence/ember_top_bar_chrome_rev1/final_captures/)
  / [정·역·실패 로그](qa_evidence/ember_top_bar_chrome_rev1/logs/)

`godot/`에서 각 해상도별로 실행합니다:

```powershell
./tools/run_ember_top_mini_row_visual_qa.ps1 -Rev1 -Resolution 3440x1440 -OutputPath ../docs/qa_evidence/ember_top_bar_chrome_rev1/final_captures
py -3 tools/measure_ember_top_bar_rev1_pixels.py ../docs/qa_evidence/ember_top_bar_chrome_rev1/final_captures
```

최초 QA의 카드 LFS 미실물화는 해시가 일치하는 원본/캐시 2쌍을 준비해 해결했습니다.
보스 아틀라스도 같은 방식으로 준비했습니다. 기존 97개와 새로 준비한 3개,
총 100개 자산이 HEAD 원본/LFS oid와 바이트 단위로 같음을
[보존 검사](qa_evidence/ember_top_bar_chrome_rev1/materialization_preservation.json)로 확인했습니다.
이 M 표시 자산 및 `.godot` 캐시는 커밋하지 않습니다.

확장 QA의 초기 종료 누수는 배경 프리웜의 무대기 반복을 프레임별 비동기 스텝으로
바꾸고, 종료 시 로더 요청 회수와 coroutine 종료를 마친 뒤 quit하도록 수정한 뒤
3해상도 연속 실행에서 사라졌습니다. 실패 로그도 보존합니다. 추가된 실제 배경의
시간 변화 때문에 전체 화면 정지 픽셀 동일성은 rev1 모드에서 판정하지 않습니다.
기존 평면 배경 QA의 동일성 검사는 유지되며, 정지 retained 재발행은 smoke의
121회 호출 → 최초 1회 / 정지 재발행 0회로 검사합니다.

## 파일별 변경 이유

아래 `scripts/`, `tests/`, `tools/`는 `godot/` 기준입니다.

| 파일 | 이유 |
|---|---|
|`scripts/hud/ember_top_mini_row_renderer.gd`|홈 제약으로 높이 역산, 소켓 바닥·불꽃 앵커 정착|
|`scripts/hud/ember_top_bar_chrome.gd`|8px 충돌 검사와 좌우 독립 명판 region 발행|
|`scripts/hud/pillar_dash_orb_body_renderer.gd`|실제 아틀라스 target rect의 공유 함수|
|`scripts/hud/stage1_pillar_ui_layout.gd`|필러 중심/반경에서 동일 보스 footprint 제공|
|`scripts/hud/stage1_pillar_ui_renderer.gd`|기존 HUD rect 수집, 통화 inside 강제 경로|
|`scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd`|카드 레이아웃 소비, 충돌 입력 전달, 통화 폴백 선택|
|`scripts/stages/stage1/stage1_top_mini_scoreboard_scene_drawer.gd`|HUD rect를 기존 stakes로 전달|
|`scripts/hud/scoreboard_top_mini_renderer.gd`|같은 충돌 입력으로 region·통화 발행|
|`scripts/hud/scoreboard_renderer.gd`|좌우 표시 상태를 독립적으로 retained 키에 반영|
|`tests/ember_top_bar_chrome_smoke.gd`|불꽃 경계·교차 면적·8px guard·inside·독립 키 단언|
|`tests/ember_top_mini_row_visual_qa.gd`|3해상도 확장 UI 캡처, 비동기 프리웜/종료 정리|
|`tools/run_ember_top_mini_row_visual_qa.ps1`|rev1·출력 경로·verbose 옵션, 환경값 복원|
|`tools/measure_ember_top_bar_rev1_pixels.py`|불꽃 열 휘도/색 검출, 공허 통과 방지, 비율 유지 확대|
|`docs/godot_port_architecture.md`, `docs/godot_module_ownership_ledger.md`|공유 기하·충돌 입력·폴백 소유권 기록|
|이 보고서와 rev1 증거 파일|수치·캡처·실패 포함 정역 영수증|

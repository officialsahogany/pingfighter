# Ember 상단 띠 B 구현 후보 보고

2026-09-11. 작업 트리 `D:/codex_tmp/bosspong_ember_top_bar_chrome_20260911`,
브랜치 `codex/ember-top-bar-chrome-20260911`. 시작 HEAD
`20470955303b1d24d7de830cbd5b85e140687366`에서 이어 작업했습니다.
본 트리 소스·인덱스 편집, 통합, 푸시를 하지 않았습니다.

**기능 게이트 GREEN: 최종 스모크 PASS=7 FAIL=0 TOTAL=7, wrapper exit 0.**
접촉 GDScript 14개 경고 0, 헤드리스 로드 exit 0 및 graceful shutdown,
Vulkan 3해상도 54캡처, CI/pre-push 464/464 일치, diff check 통과입니다.
staged tree의 focused inventory도 errors=0입니다. 기존 누락6개는 승인된
allowlist6개와 일치(new=0, stale=0)하며, 이6개를 실행 통과로 세지 않았습니다.
의도적인 폭 6% 변형은 3개 비율 씰을 실패시켰고 wrapper exit 1;
원복 후 exit 0을 확인했습니다. nightly 전체는 실행하지 않았습니다.
기존 텍스처 독립 준비 키를 false로 고정한 추가 반증도
`missing c07 must not mask legacy texture ready reapply`로 exit1이었으며 원복 후 exit0입니다.

**원문 휘도 게이트는 측정 조건 확인 대기입니다.** 인계문의
“몸체 중앙 32x32 … 바로 위 필러 아트 32x32”는 두 필수 해상도에서
위쪽 사각형이 화면 밖으로 나갑니다. 픽셀을 만들어 채우지 않았습니다.
대신 동일 좌표의 띠 OFF/ON 32×32 비교와 확보 가능한 바로 위 배경을 모두
측정했고, 이 대체 방식의 허용 여부를 사용자에게 질의했습니다.
아래 수치를 원문 32×32 위쪽 영역의 통과로 대신 표시하지 않습니다.

## 수락 자산과 배치

수락 c07 alpha를 그대로 `godot/assets/ui/hud/top_bar_chrome_imagegen_v1.png`로 복사했습니다.
양쪽 SHA-256은 `165fc2fe412dc2018f3fb0dbbf5a1911cca24dcfc20a0706cb779c0ffd230bd6`로 같습니다.
원본 크기 1986×178, 몸체 BOARD source `(754,26,476,142)`, 창
`(817,52,153,96)` / `(1019,52,153,96)`, 홈 중심 y=96.5, 높이101,
좌 명판 홈 `(43,43,450,111)`, 구분선 x=261입니다.

`compress/mode=2`, high quality, mipmaps, BPTC/ASTC ctex 2개와 `.import`를
확인했습니다. 사용자의 에디터와 캐시는 건드리지 않고 이 트리 `.godot` 아래
PNG 하나만 넣은 별도 **windowed editor import**를 실행했습니다. headless import 0회,
editor exit 0, BelowNormal 확인. `run_ember_top_bar_import.ps1`로 재현합니다.

판 몸체 비율은 **476/142=3.352112676**입니다. 윗매듭·양옆 안쪽 고리는
같은 배율의 확장 source region에 포함하며, 그 안의 몸체가 `board_rect`와
정확히 겹치는 것도 씰로 검사합니다. 명판·고리·매듭을 가로로 늘리지 않습니다.
가로로 늘리는 것은 레일의 평탄한 1px source column뿐입니다.
명판 포함 5회, 미표시 3회의 region draw를 사용합니다.

몸체 중심을 레터박스 중심에 맞추며 위 돌출을 포함해 높이 여유를 확보합니다.
창·소켓·명판은 같은 실측 좌표에서 파생합니다. 소켓의 중심은 홈 중심과 일치하고
불꽃이 위로 솟습니다. 기존 레일 plate 2장과 끝 cap만 끄고 소켓·실루엣·포락은 유지합니다.
54캡처에서 줄의 최대 draw는 **26/40**입니다. 전투 규칙·물리·RNG 변경은 없습니다.

## 통화 및 리테인드 상태 키

명판 폭+16px 게이트를 통과할 때 기존 통화 렌더러를 미니판 리테인드 호스트에서
호출합니다. 순서는 c07 띠 → 금화/무혼 → 기존 빈 실루엣/소켓/불꽃 → 기존 숫자/광채입니다.
빈 실루엣은 기존처럼 소켓 뒤에 그려 입술을 덮지 않습니다.
좌 명판 홈을 `context.top_bar_currency_rect`로 넘기고 실측 구분선 양옆에 배치합니다.
아이콘은 홈 높이의0.55, 숫자는 그보다 작은 폰트 높이 상한과 실제 문자열 폭으로 맞춥니다.
99,999 양쪽 셀의 홈·구분선 포함 검사를 수행했습니다. 우 명판은 장식만 있습니다.

상태 키 추가: c07 준비 bool, 기존3개 텍스처의 독립 준비 bool, 명판 표시 bool, 통화 렌더러 identity,
명판 홈 rect와 구분선 x, 금화 값, 무혼 값, 무혼 표시 bool.
기존 texture-ready는 c07까지 포함합니다. 별도의 기존3개 준비 키가 c07 부재 중
늦게 로드된 기존 픽셀의 재적용도 보장합니다. `stakes`로만 새 데이터를 넘기며
호스트 11인자 위임을 유지했습니다. 121회 정지 update에서 최초 redraw1,
정지 재발행0, 금화·무혼 변경은 각1회 재발행입니다. 화면 좌표 호스트와
physics interpolation OFF를 유지했습니다.

## 폴백 씰

- 텍스처 부재: `EMBER_CHROME_FALLBACK_PIXELS identical_to_pre_B=true`.
  3해상도 모두 기존204709553의 미니/normal/deuce/row 소스를 불러온 기준과
  전체 화면 픽셀이 같습니다. 기준 소스의 내부 dependency 경로만 격리 위치로 바꿉니다.
- 명판 공간 부족: `explicit offset.x=46 plaques=0`,
  `explicit offset.x=478 plaques=2`; 좁은 창에서 통화는 기존 inside 경로입니다.
  실제 viewport layout과 문서의 예시 offset 수치는 구분하며 둘 다 검사했습니다.
- y<20: `FALLBACK_MARGIN top_bar=none`; 미니판·줄·명판이 발행되지 않습니다.
- 실제 region의 X/Y 배율과 몸체 rect의 일치, 숫자창 내부 rect, 소켓 홈 내부,
  통화 홈 내부 및 구분선 양옆 포함을 별도로 검사합니다.

전체 씰의 터미널:
`EMBER_CHROME_SEALS fallback_texture=PASS fallback_space=PASS fallback_margin=PASS aspect=PASS plaques=PASS retained=PASS`.

## 픽셀 증거와 휘도

`modulate=Color(1,1,1,1)`을 채택했습니다. 밝기 증가는 필요하지 않았습니다.
Stage1PillarBackground의 실제 달지 필러 아트/레이어/색보정을 그 위에서 사용했습니다.
전투 오브젝트는 QA 기준물이며 전체 전투 플레이 수락이나 성능 측정은 아닙니다.

| 해상도 | 몸체32×32 | 같은 위치 OFF 필러32×32 | ON−OFF | 확보 가능한 위쪽 영역 | 몸체−위쪽 |
|---|---:|---:|---:|---|---:|
|1920×1080|17.414|110.677|−93.263|32×19|−90.204|
|760×750|27.281|103.115|−75.834|32×8|−75.668|
|2560×1440|17.617|109.226|−91.609|32×30|−91.186|

값은 A-3와 같은 8bit sRGB 가중 휘도입니다. 화면 내 실제32×32를 사용하며
760×750에서는 얇은 몸체의 테두리도 샘플 일부에 들어갑니다. 고리·숫자·불꽃을
피한 왼쪽 레일 위치를 레이아웃 공식으로 고정했습니다. 최종 좌표는
[pixel_measurements.json](qa_evidence/ember_top_bar_chrome_stage_b/pixel_measurements.json)에 있습니다.
중간 측정에서 플레이필드 좌측을 계산할 때 상하 여백 중 한쪽을 빠뜨린 식을
고쳐 최종 고정좌표로 재측정했습니다. 캡처 원본은 바꾸지 않았습니다.

직접 확인할 증거:

- [1080p 달지 필러](qa_evidence/ember_top_bar_chrome_stage_b/captures/stage_currency_1920x1080.png)
  / [760×750 달지 필러](qa_evidence/ember_top_bar_chrome_stage_b/captures/stage_currency_760x750.png).
- [1080p 숫자·홈·통화 확대](qa_evidence/ember_top_bar_chrome_stage_b/zoom_stage_currency_1920x1080.png)
  / [760×750 8/12 확대](qa_evidence/ember_top_bar_chrome_stage_b/zoom_compressed_8_760x750.png).
- [실측 영역 표시](qa_evidence/ember_top_bar_chrome_stage_b/measured_1920x1080.png).
- 원본54장: `qa_evidence/ember_top_bar_chrome_stage_b/captures/`.
  각 해상도에7/7,4/7,12/12,8/12,입장,차감,0hold,0settled,마지막불씨,
  얇은/없는여백,통화,달지필러OFF/ON,기존/부재폴백 등이 있습니다.
  각 `regions_<resolution>.json`에 화면 rect를 보존했습니다.

## 파일별 이유

| 파일 | 이유 |
|---|---|
|`assets/ui/hud/top_bar_chrome_imagegen_v1.png` + `.import`|수락 c07 및 VRAM 압축 export 경로|
|`scripts/hud/ember_top_bar_chrome.gd`|실측 좌표·게이트·region draw 단일 소유|
|`scripts/resources/battle_core_texture_paths.gd`|런타임 경로 상수|
|`scripts/resources/battle_resources.gd`|실제 core prewarm 사다리에 imported spec 등록|
|`scripts/hud/scoreboard_top_mini_renderer.gd`|c07 조회, 띠→통화→줄 순서 및 이전 크롬 폴백|
|`scripts/hud/scoreboard_top_mini_normal_renderer.gd`|c07에서는 기존 프레임 억제, 실측 창 숫자 배치|
|`scripts/hud/scoreboard_top_mini_deuce_renderer.gd`|같은 창 정합 및 c07 프레임 중복 억제|
|`scripts/hud/ember_top_mini_row_renderer.gd`|홈 중심 앵커, 기존 레일만 조건부 억제|
|`scripts/hud/scoreboard_renderer.gd`|새 입력의 retained invalidation|
|`scripts/hud/stage1_pillar_ui_renderer.gd`|명판 홈 안 통화 맞춤과 기존 폴백|
|`scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd`|통화 snapshot/anchor 준비, 중복 immediate draw 억제|
|`scripts/stages/stage1/stage1_top_mini_scoreboard_scene_drawer.gd`|stakes로 통화 전달|
|`tests/ember_top_bar_chrome_smoke.gd`|콜드 프리웜·실측·예산·폴백·상태키 씰|
|`tests/scoreboard_top_mini_hwangyeok_restyle_smoke.gd`|기존3개만으로 준비 완료를 주장하지 못하게 계약 갱신|
|`tests/ember_top_mini_row_visual_qa.gd`|54캡처, 실제 필러, B이전 픽셀 비교, 리소스 해제 후 종료|
|`tools/run_ember_top_mini_row_visual_qa.ps1`|기준 소스 자동 준비, 로그 보존, 객체 누수 실패 처리|
|`tools/run_ember_top_bar_import.ps1`|단일 자산의 격리 editor import와 ctex 확인|
|`tools/prepare_ember_top_bar_cache.py`|해시 일치 원본/캐시만 준비,80GiB예산,기준소스·보존검사|
|`tools/measure_ember_top_bar_pixels.py`|실제 픽셀 휘도·좌표·확대 재현|
|`.github/workflows/godot-ci.yml`, `godot/tools/run_pre_push_checks.ps1`|새 smoke 양쪽 동시 등록|
|`docs/godot_port_architecture.md`, `docs/godot_module_ownership_ledger.md`|통화 명령 소유권 이동 기록|
|이 보고서·`docs/qa_evidence/ember_top_bar_chrome_stage_b/`|캡처·좌표·게이트·반증·보존 영수증|

위 표에서 `assets/`, `scripts/`, `tests/`, `tools/`는 `godot/` 기준입니다.

## 최초 실패와 최종 확인

첫 smoke4/4 실패는 원래 자산의 source/import 캐시 미준비였습니다. 소스·설정·캐시
해시가 맞는 파일만 준비한 뒤4/4 통과했습니다. 첫 load는 같은 원인, 두 번째는
기존MP3 LFS 미실물화였으며, 마지막 load는 정상 종료와 오류0입니다.
인접 restyle 테스트의 “3개 텍스처 준비” 기대는 B의4개 계약에 맞춰 갱신했습니다.
최종 상태 키 보강 후 7개 smoke, 해당3파일 warning, headless load를 다시 통과했습니다.
`logs/ember_b_smoke_retention_final.txt`, `ember_b_warnings_retention_final.txt`,
`ember_b_load_retention_final.txt`가 최종 실행입니다.

첫 정지 픽셀 비교는 QA의 기준 이미지 갱신 위치가 잘못됐습니다. 두 실제 정지
이미지는 동일함을 별도 비교로 확인했고 갱신 위치를 수정했습니다. 최초1440 QA의
ObjectDB 종료 경고는 지역 리소스가 해제된 뒤 deferred 종료하도록 바꾸었고,
누수를 RED로 판정하도록 wrapper를 강화한 재실행에서 exit0/누수0을 확인했습니다.
이전 실패 로그도 [logs](qa_evidence/ember_top_bar_chrome_stage_b/logs/)에 보존했습니다.
커밋용 로그는 UTF-8로 저장하고 줄 끝 공백만 제거했습니다. 원래 wrapper 출력은
작업 트리 `godot/.godot/ember_b_*.log`에도 그대로 보존합니다.

준비된 import 캐시는116파일,2,816,438,124바이트이며 commit 대상이 아닙니다.
Git이 M으로 표시한 기존 자산97개는 HEAD 원본/LFS oid와 모두 동일합니다:
[보존 검사](qa_evidence/ember_top_bar_chrome_stage_b/materialization_preservation.json).
이97개는 stage/commit 하지 않습니다. 기존 sparse 트리만 확장했고 새 worktree를 만들지 않았습니다.
80GiB reserve를 유지했으며 다른 세션의 게임·에디터·lane flag를 종료하거나 제거하지 않았습니다.

후보 브랜치 커밋 후 `review_pending`을 유지합니다. 원문 휘도 측정 방식의
확인과 관제탑의 통합 판단은 별개이며, 이 후보를 본 트리에 착지했다고 보고하지 않습니다.

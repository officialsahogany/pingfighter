# 배치 V0 — 셰이더 프리웜 씰 재귀화 + 미프리웜 4종 배선 (Codex 레인)

조사 원문: `docs/vfx_shader_audit_20260908_report.md` F1.

이 배치는 셰이더를 새로 만들지 않습니다. 계약 구멍을 막고, 뒤따르는 V1~V5가
append 할 표를 먼저 정돈하는 선행 배치입니다.

## 배경 (근거)

`tests/battle_shader_pso_coverage_seal_smoke.gd:25`가
`DirAccess.get_files_at("res://shaders")`를 씁니다. 비재귀 열거입니다.

그래서 하위 디렉터리 셰이더 6개가 씰 계약 밖입니다. 그중 4개는
`scripts/core/battle_pso_prewarmer.gd`에서 언급조차 0회입니다.

| 셰이더 | 프리웜 언급 | 씰 |
| --- | --- | --- |
| `hud/commando_firearm_hud_rainbow_border.gdshader` | 0회 | 밖 |
| `hud/pillar_orb_liquid.gdshader` | 0회 | 밖 |
| `playfield/starpoint_soft_halo.gdshader` | 0회 | 밖 |
| `playfield/tower_route_collision_fx.gdshader` | 0회 | 밖 |
| `hud/dash_token_boost_ring.gdshader` | 1회(주석) | 밖 |
| `playfield/starpoint_drop.gdshader` | 3회 | 밖 |

## 범위

포함

1. 씰을 재귀 열거로 고친다. `res://shaders` 이하 모든 `.gdshader`가
   `SHADER_PSO_COVERAGE`에 owner를 선언해야 GREEN이 되도록 한다.
2. 위 6개 셰이더의 실제 프리웜 상태를 하나씩 판정한다. 언급 0회 4종은 진짜로
   프리웜되지 않는지 확인하고, 프리웜되지 않는 것만 배선한다.
3. 이미 다른 경로로 프리웜되는 것이 있으면 배선을 새로 만들지 말고 owner
   문자열로 그 경로를 정확히 지목한다.
4. 첫 사용 프레임 비용을 재서 배선 전후를 비교한다.

제외

- 셰이더 내용 수정, 시각 변경. 이 배치는 런타임 픽셀을 바꾸지 않는다.
- `shaders/player_rain_wetness.gdshader`와 `shaders/vfx_forge_preview.gdshader`.
  둘 다 HEAD에 없는 미추적 WIP이고, 그 WIP 소유 세션이 마감할 항목이다. 재귀
  씰이 이 둘도 잡게 되므로, 본 배치는 워킹트리 기준으로는 RED가 정상이다.
  판정은 HEAD 기준 클린 트리에서 한다.

## 소유자 파일

- `godot/tests/battle_shader_pso_coverage_seal_smoke.gd`
- `godot/scripts/core/battle_pso_prewarmer.gd` (본 트리에서 이미 더티)

## 구현 요구

- owner 문자열은 실제 프리웜 지점을 가리켜야 한다. 표를 채우려고 없는 스텝
  이름을 적지 않는다. 씰이 표 존재만 보고 GREEN을 주면 공허 GREEN이다.
- 프리웜 배선을 새로 넣을 때는 GRT-042를 지킨다. 가벼운 값 하나를 얻으려고
  무거운 모듈을 콜드 생성하지 않는다.
- 프리웜은 부트/로딩/스테이지 진입에서 돈다. 첫 가시 전투 프레임에서 셰이더를
  컴파일하지 않는다.
- 표 편집 규칙(GRT-035 회피). 자기 키만 정렬 위치에 삽입하고 이웃 줄을
  재정렬하거나 공백을 정리하지 않는다. 절대 인덱스나 표 길이에 의존하는 씰을
  새로 만들지 않는다. 프리웜 함수는 파일 끝에 추가한다.

## 측정 요구

- 배선 대상 4종 각각에 대해 첫 사용 프레임 비용을 배선 전후로 기록한다.
- 1프레임 표본은 콜드 아티팩트다. 최소 100프레임 창의 평균과 최대를 함께
  적는다.
- 측정 레인(`D:/tmp/stutter_audit_0902/LANE_BUSY.flag`)이 점유 중이면 배타
  측정만 미루고 나머지 작업은 계속한다. 플래그 소유자가 아니면 침입하지 않는다.

## 검증 게이트

1. `godot/tools/run_smoke_tests.ps1`로 `battle_shader_pso_coverage_seal_smoke`
   포커스 실행. 실제 exit 코드와 종단 줄을 근거로 제시한다.
2. 역레그 필수. 표에서 키 하나를 임시로 빼면 씰이 RED가 되는지, 하위 디렉터리
   셰이더를 새로 하나 두면 RED가 되는지 둘 다 보인다. 재귀화가 실제로 잡는지
   증명되지 않으면 GREEN은 공허하다.
3. `godot/tools/run_headless_load_check.ps1`
4. `godot/tools/run_warning_scan.ps1 -Paths`로 접촉 파일만 집중 스캔. 전체 스캔
   기준선 실패는 따로 분리해 보고한다.
5. `git diff --check`

## 진행 규칙

- 격리 후보 트리에서 작업하고 본 트리를 편집하지 않는다.
- 반송 판정이 나오더라도 후보 브랜치에 커밋한다. 워크트리를 지우기 전에 반드시
  커밋한다.
- 착지(본 브랜치 병합·푸시)는 하지 않는다. 관제탑이 통합한다.
- 커밋은 항상 백그라운드로 돌린다. LFS 때문에 2분을 넘긴다.
- 사용자의 게임이나 에디터를 종료시키지 않는다. 표준 래퍼는 플레이 중에도
  돈다.

## 완료 보고

- 6개 셰이더 각각의 판정(이미 프리웜됨 / 새로 배선함 / 배선 불필요와 그 근거).
- 씰 재귀화 전후 GREEN·RED 레그 출력.
- 4종 첫 사용 프레임 비용 전후 표. 측정을 못 했으면 "미실행"이라고 적는다.
- 수리·유예·차단·미검증을 구분해서 적는다.

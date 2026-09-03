# 지시문 회귀수리 0903 배치 R5-D — [P1] 구식 소스-문자열 씰 재작성 (HEAD-RED 21건)

- 발행: 관제탑 2026-09-03. 기준 HEAD `804be130d` 이후 최신 HEAD. HEAD 락스텝 351/351 (배치 L `5ed625132` 가 `stutter_l_live_gate_smoke.gd` 를 추가해 R5 발행 시 표기한 350 은 스테일이다).
- 격리 워크트리: `D:\codex_tmp\bosspong_r5d_<HEAD7>` (브랜치 `codex/r5d-stale-seal-rewrite-20260903`).
- 금지: 본 트리 편집·통합·푸시. 사용자 실창·에디터 종료 금지.
- R5-A·B·C 와 병행 가능. 파일 교집합 없음.

## 배경

생산 리팩터가 착지했는데 **소스 문자열을 grep 하는 씰**이 옛 표현을 그대로 찾고 있다. 생산은 정상이고
씰이 구식이다. 이 배치는 씰을 새 계약에 맞게 다시 쓴다. **생산 코드를 되돌리지 말 것.**

## 클러스터

### D-1. 결과화면 핸들러 레지스트리 `.new()` 씰 14건

`bec41e2ad` 가 `stage_clear_result_handler_registry.gd` 의 `preload` 상수 21개와 직접 `.new()` 호출을
`SERVICE_SCRIPT_PATH_BY_FIELD` 경로 테이블 + `create_service()` 의 `load(path).new()` 로 바꿨다.
14개 씰이 아직 `registry_source.find("StageClearResult<X>.new()") >= 0` 을 단언한다.

- 확인: `grep -c '\.new()' godot/scripts/core/stage_clear_result_handler_registry.gd` → 2건이며 둘 다 제네릭
  (88행 `return script.new()`, 220행 `screen.set(field_name, script.new())`). 클래스명이 붙은 `.new()` 는 없다.
- 레지스트리 파일은 **클린**이다(HEAD 와 워크트리 동일). 그래서 두 트리에서 똑같이 실패한다.
- 재작성 템플릿은 `bec41e2ad` 가 이미 두 개 스모크에 적용해 뒀다. 그것을 따르라.
  `registry_source.find('"_x_handler": "res://scripts/core/stage_clear_result_x_handler.gd"') >= 0`
  (GDScript 작은따옴표 문자열로 감싸 안쪽 큰따옴표를 살린다.)
- **강화 요구**: 지연 테이블에는 핸들러 스크립트에 대한 컴파일타임 참조가 없다. 경로 문자열만 확인하면
  경로 오타를 못 잡는다. 필드명이 `FIELD_NAMES` 에 있는지, 그리고 **경로가 실제 존재하는 파일인지**
  (`ResourceLoader.exists` 또는 `FileAccess.file_exists`) 함께 단언하라.
- 대상 14종: `stage_clear_result_{finish_flow_handler, immediate_reward_flow_handler, input_flow_handler,
  mythic_acquisition_handler, plaza_enter_flow_handler, runtime_context_handler, runtime_overlay_presenter,
  scene_config_builder, scene_spawn_flow_handler, screen_state_handler, screen_status_handler,
  show_flow_handler, stage_snapshot_builder, starpoint_choice_handler}_smoke.gd`

### D-2. Stage 2 코디네이터 위임 씰 7건 (verdict=reclassify)

코디네이터 리팩터 뒤에도 씰이 `stage2_pillar_background.gd` 원문에서 심볼을 찾는다. 실제로는 그 심볼들이
전부 코디네이터로 옮겨 갔다.

- 검증자 지적: **7종 중 1종은 오배치**다. 순수 단언 6종은 근본원인이 확정이지만, 나머지 1종은 다른 원인이다.
  어느 것인지 직접 판정해 분리 보고하라.
- 씰을 코디네이터 파일 기준으로 다시 쓰되, "파일이 옮겨졌다" 만 확인하는 씰이 되지 않게 하라.
  위임이 실제로 호출되는지(호출자 원문에 코디네이터 참조가 있는지)도 함께 고정한다.
- **R5-A 의 A-1 과 같은 스테이지2 디렉터리를 다룬다.** A-1 이 먼저 착지하면 일부가 저절로 해소될 수 있으니,
  착수 전에 현재 HEAD 기준으로 7종을 다시 돌려 실제 잔여를 확인하고 시작하라.

## 요구

1. D-1 은 14종을 경로-테이블 기준으로 재작성하고, 경로 존재 단언을 추가한다.
2. D-2 는 먼저 현재 HEAD 재실행으로 잔여를 확정한 뒤, 오배치 1종을 가려내고 나머지를 재작성한다.
3. 두 클러스터 모두 **생산 파일 변경 0줄**이 기대값이다. 필요하면 고치지 말고 보고하라.
4. 반증 레그: 재작성한 씰이 실제로 계약을 지키는지 증명하라. 예를 들어 경로 테이블에서 한 항목을 임시로
   지웠을 때 해당 씰이 RED 가 되는지 확인하고 원복한다(임시 토글, 커밋 금지).
5. 표준 게이트: 변경 파일 워닝 스캔, 헤드리스 로드, `git diff --check`.

## 수용 기준

- 21종 전/후 표. 생산 diff 0줄.
- D-1 경로 존재 단언이 들어갔고, 반증 레그로 씰이 실제로 무언가를 잡는다는 것이 증명될 것.
- D-2 오배치 1종의 정체와 실제 원인.
- 락스텝 351 불변.

## 보고 형식

클러스터별 재작성 diff 요약 / 전후 표 / 반증 레그 / D-2 오배치 판정 / 격리 후보 tip.

# 인계 메모 — 커밋 `b25e09c13` 에 끊김조사 A(캐릭터 선택 프리웜) 13경로가 함께 담겼다

작성: 2026-09-02 피드백20 관제탑. 대상: 끊김조사 0902 관제 세션 / 배치 A 작업 세션.

## 무엇이 일어났나

피드백20 DD(거미각시) 착지를 `git commit --only -- <경로>` 로 올리면서 경로 목록을
**커밋 시점의 `git diff --cached`** 로 뽑았다. 그 사이 배치 A 세션이 공유 인덱스에
스테이징해 둔 13경로가 목록에 섞여 **DD 메시지의 커밋 `b25e09c13` 에 함께 커밋**됐다.
DD 자체 경로 10개는 정상이다. 히스토리 재작성은 하지 않았고, 이후 `19cdd7c29`(A 수정 1차
지시문)·`4fa27a041`(포웅귀 FX) 가 그 위에 얹혀 있어 되돌리지 않는다.

## 담긴 13경로 (커밋 시점 상태)

- 완전 스테이징(작업트리==인덱스) 12:
  `godot/scripts/resources/project_resource_loader.gd`,
  `godot/scripts/ui/battle_entry_background_prewarm.gd`,
  `godot/scripts/ui/character_live_preview.gd`,
  `godot/scripts/ui/character_select_prewarm.gd`,
  `godot/scripts/ui/character_select_screen.gd`,
  `godot/tests/battle_entry_background_prewarm_smoke.gd`,
  `godot/tests/character_live_preview_one_shot_restore_smoke.gd`,
  `godot/tests/character_select_prewarm_cancel_smoke.gd`,
  `godot/tests/character_select_stutter_a_vulkan_qa.gd`(+`.uid`),
  `godot/tests/large_texture_raw_decode_audit_smoke.gd`,
  `godot/tools/run_character_select_stutter_a_vulkan_qa.ps1`
- 부분 스테이징이었던 1: `godot/tests/character_selection_viper_start_smoke.gd`
  (커밋 뒤 작업트리가 HEAD 와 일치하는 것으로 확인됨).

## 커밋 상태에서 관제탑이 돌린 게이트

- 11개 `.gd` 경고 스캔 0, headless load GREEN.
- 스모크 5종 중 **RED 2**:
  - `character_selection_viper_start_smoke.gd` — 한미량 정지 컷·호란 초상·발토르/세린
    확인 인트로 단언 15건 실패(자산 계약 불일치 계열, 배치 A 이전부터 RED 였는지는
    관제탑이 기준선을 갖고 있지 않음).
  - `large_texture_raw_decode_audit_smoke.gd` — 신설 감사 씰이
    `tower_ascent/tower_guardian_spring_presentation_asset_catalog.gd` 의 raw
    `Image.load_from_file()` 을 지목. 배치 A-2 의 동반 수정 미완으로 보임.
- 두 씰의 CI 등재 여부는 배치 A 세션이 판단할 것(CI 목록은 이 커밋에 없다).

## 요청

배치 A 수정 라운드에서 위 두 RED 를 A 의 결과로 처리하고, 커밋 메시지 귀속 오류는 이
메모로 갈음한다. 피드백20 관제탑은 앞으로 `--only` 경로를 **스테이징 시점에 파일로 고정**
해 두고 커밋 시점 `diff --cached` 를 쓰지 않는다.

# 지시문 불씨 배치 1 최종 병합 커밋 담당 (Codex, 새 세션)

발행: 관제탑 2026-09-08. 트리 `D:/codex_tmp/bosspong_ember_rules_20260907`, 브랜치 `codex/ember-run-life-rules-20260907`(tip `fd1575e7b`).

## 상태
- `b1aa3b84a` 를 `--no-commit` 으로 병합한 채(`MERGE_HEAD` 존재) **두 이전 세션(rev1 보강·rev2)의 편집이 같은 워킹 트리에 섞여 있다.** 두 세션은 더 이상 입력을 받지 않는다.
- 인덱스 `UU` 2파일 `docs/godot_module_ownership_ledger.md`, `godot/scripts/tower_ascent/tower_ascent_map_generator.gd` 는 내용은 수리됐고 충돌 마커 0(스테이징만 안 됨).
  map_generator 는 `_tower_generation_inputs` 캐시 키 6번째에 불씨 플래그, `prewarm_tower_step` stage 6(무결성 뒤·청사진 공개 전)에서 `seed_node_embers` 1회 — 이 형태를 유지.
- 보고서: `docs/qa_evidence/ember_rules_20260907/rev2_report.md`(정본: P1 저장 4경계·`resolve_defeat` 정산 분기 수정, P2 10보스 종료 우선, R1 청사진, F5 SamplesOnly 공존),
  `rev1_supplement_report.md`(보강 기록). 지시문: `docs/ember_run_life_rules_rev2_save_phase_r1_codex_handoff.md`, `docs/ember_run_life_rules_rev1_integration_fixes_codex_handoff.md`.

## 할 일
1. 파일 mtime 으로 다른 세션이 아직 편집 중인지 확인(최근 10분 내 변경이 있으면 중지하고 보고).
2. 현재 워킹을 최종 소스로 본다. `UU` 2파일을 `git add`, 나머지 미스테이징 변경(` M`)도 내용 확인 후 `git add`. 스테이징 목록을 보고에 남긴다.
3. 최종 소스로 재검증(레인 가드 준수, 차단된 씰만 재실행):
   `tower_ascent_snapshot_recovery_smoke`·`tower_event_combat_lifecycle_smoke`(off/on 레그), `ember_run_life_rules_smoke`(4 저장 경계·2불씨 10보스),
   `feedback23_r1_static_cache_smoke`, `stutter_b_boot_warmup_smoke`, `tower_ascent_vertical_slice_smoke`, `victory_highlight_replay_smoke`,
   `tower_ascent_run_state_smoke`, `match_flow_driver_smoke` + 접촉 .gd 경고 스캔 + headless load + diff --check.
4. **병합 커밋 1개**(부모 `fd1575e7b` + `b1aa3b84a`)로 마무리. tip SHA·씰 라인·스테이징 목록 보고.

## 금지
`git reset`/`checkout`/`stash`/`clean`, 본 트리(`D:/main/bosspong`) 편집·착지·푸시, 새 기능 추가. 선재 RED(`tower_ascent_rest_node_smoke`, `tower_reward_pick_upgrade_rework_smoke`,
`stage8_minotaur_wiring_smoke` 기존 연결 2단언)는 분리 기록만.

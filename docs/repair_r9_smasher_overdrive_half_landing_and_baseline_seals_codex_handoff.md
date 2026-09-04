# 지시문 수리R9 — 벽력유성(smasher_overdrive) 반쪽-랜딩 회수 + 잔여 선재 RED 3종 (Codex)

발행: 관제탑 2026-09-05. 격리 워크트리 신규 `codex/repair-r9-overdrive-half-landing-20260905`. 기준 HEAD: 발행 커밋의 부모.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 **커밋** 후 보고. 완전 체크아웃 + 형제 트리 임포트 캐시 씨딩.
에디터 열린 본 트리에서 `--import` 금지.

## A. 벽력유성 반쪽-랜딩 (클린 HEAD 전투당 오류 165회, 배치 F 성능 행렬 차단 원인)

### 관제탑 확정 원인
- `c2cc477a6`(8/17 "퍽 WIP 통합 스냅샷 착지")이 **소비자만** 착지했다: HEAD `ball_frame_motion_controller.gd:525` 가
  `apply_ball_motion(pos, vel, boost, context)` 4인자로 부르고, `battle_playfield_effects_drawer.gd:151
  draw_smasher_overdrive_meteor_effect` 가 유성 FX 를 그리려 한다. 그러나 HEAD `smasher_overdrive_state.gd:70` 은 3인자,
  유성 FX 호스트/프레젠테이션 파일은 HEAD 에 없다. 끊김조사 배치 F 수정1 후보(타 관제 세션)가 pristine 트리에서
  "smasher 호출 인자 불일치" 로 전투 성능 측정이 차단됐다고 보고한 것이 이것이다.
- 본 트리에는 완성본이 **미커밋 WIP 로만** 살아 있다(사용자 확정 설계 7/27 "우클릭 홀드 무장 + 타구 발사 + 기만활강/
  늦은 역꺾임 + 보스가드 종료", 8/8 유성 파쇄 연출): `smasher_overdrive_state.gd` +598 −56(함수 18→47, 4인자 시그니처),
  `smasher_overdrive_ball_trail_renderer.gd` +355 −45, 미추적 `smasher_overdrive_meteor_fx_host.gd`·
  `smasher_overdrive_meteor_presentation.gd`(+.uid), 미추적 씰/QA 7파일, 미추적 컷인 정지컷 PNG
  `assets/ui/skill_cutin/smasher_byeokryeok_yuseong_cutin_miryang_still_v1.png`(+.import). 사용자가 매일 플레이하는 본 트리
  상태가 이것이므로 **HEAD 를 본 트리와 같게 만드는 회수**다. 새 설계·새 미술 금지.

### 정본 입력 (관제탑이 본 트리에서 추출, 2026-09-05 HEAD 70341ddfd 기준)
`D:/tmp/r9_meteor_wip/`
- `tracked_wip_vs_70341ddfd.patch` — 추적 2파일(state·ball_trail_renderer)의 워킹 diff(1,290줄).
- `untracked/` — 미추적 20파일(위 목록 + `.uid`), `untracked_list.txt`, `untracked_sha256.txt`.
격리 트리에서 패치를 `git apply --3way`(또는 `apply_patch`)로 얹고 untracked 를 같은 경로에 복사, SHA-256 대조 보고.
PNG 임포트 캐시는 본 트리 `godot/.godot/imported/smasher_byeokryeok_yuseong_cutin_miryang_still_v1.png-1c4428a5fc24bb18fae54104a5f1bd23.{astc,bptc}.ctex`(+.md5) 씨딩.

### 관제탑 본 트리 사전 게이트(WIP 그대로)
- 씰: `smasher_overdrive_runtime_smoke` ok · `smasher_overdrive_ball_trail_renderer_smoke` ok · `smasher_overdrive_voice_smoke`
  ok · `odins_eye_dark_swamp_runtime_smoke` ok · **`smasher_overdrive_cutin_smoke` RED 4**("the warm step must finish once a
  frame has actually been drawn" / "a rendered warm must report complete (got 'pending')" / "warm draw must hide itself once
  the pipeline is compiled" / "completed warm must stay completed"). 헤드리스 러너에서 PSO 워밍 프레임이 실제로 그려지지
  않는 환경 문제인지, 8/9 씰이 그 뒤 바뀐 프리웜 계약(prewarm_assets_step 사다리, `get_meteor_pipeline_warm_status`)에
  낡은 것인지 **원인부터 가르라**. 단언 삭제 금지. 필요하면 Vulkan 창 러너로 분리.
- 경고 스캔 7파일 무경고.

### 지시
1. 패치·미추적 적용 → 클린 트리에서 `apply_ball_motion` 4인자 일치, 유성 FX 호스트 존재, 전투 1판 `SCRIPT ERROR` 0
   (배치 F 결과 보고서의 "전투당 오류 165회" 재현 → 0 으로).
2. 씰 5종 GREEN(컷인 씰은 원인 판정 후 수리), 미등재 씰(`smasher_overdrive_cutin_smoke`·`voice_smoke`)은 CI/pre-push 동시
   등재(락스텝). QA 러너 5파일은 `godot/tools/` 소속이 맞으면 이동 없이 `tests/` 유지 여부를 보고에 적어라(이동 금지, 판단만).
3. 역방향: `apply_ball_motion` 을 3인자로 되돌리면 runtime 씰 RED.
4. 실창 캡처 3장(Vulkan, 760x750): 우클릭 홀드 무장 → 타구 발사 기만활강 → 늦은 역꺾임·유성 파쇄 연출 → 컷인 정지컷.
5. 표준 게이트 전체.

## B. 잔여 선재 RED 3종 (씰 측 수리, 생산 변경 시 근거 필수)
1. `game_audio_smasher_skill_audio_owner_smoke:239` "stage-clear gong should follow the ordinary round-set cue" —
   `shared_stage_feedback_audio.gd:24 PRIMARY_CUE_IDS` 는 round_set·round_defeat·stage_clear_gong 순(c2cc477a6). 씰이
   낡았는지 순서가 잘못 바뀐 것인지 가르고(원본 파리티: 라운드 셋 큐 다음에 징인가?) 한쪽만 고쳐라.
2. `battle_boot_resource_prewarm_smoke:1868·1895` 소스 단언 2 — `LoadingInkHazeHost.prewarm_assets_threaded_step` 텍스트
   (로딩 렌더러는 현재 `LoadingCameoHost`)와 `impact_flare_texture_cache.gd` 의 `for ray_idx in range(BURST_RAY_COUNT)`
   금지. 전자는 현행 소유자에 맞춘 **행동 단언**으로, 후자는 실제 18-ray 루프가 hot path 인지 측정해 수리/씰 갱신 중 하나.
3. `tower_ascent_flow_owner_refactor_smoke` "sealed shared flow dependency list must remain eager and exact" — SE-C
   `3c8e21682` 가 `tower_ascent_flow_state.gd:312,316` 에 `CanvasLayer.new()`·`TowerScriptedEventCurrencyFxHost.new()` 를
   더해 `.new()` 38 ≠ EAGER 36. 씰 EAGER 목록에 2종 추가(설계상 eager 가 맞는지 GRT-003/042 관점에서 한 줄 판단 첨부).

4. `plaza_save_config_codec_smoke` — 클린 트리 RED 3단언(typed ConfigFile codec 보유·encode 위임·decode 위임, 허실쌍투 rev1
   보고 §C 발견). 본 트리에서는 이 씰의 **WIP 판(+더티)** 이 GREEN 이라 테스트 측 반쪽-랜딩. 관제탑이 본 트리 WIP 판을
   `D:/tmp/r9_meteor_wip/plaza_save_config_codec_smoke.gd.wip` 로 내보내니 그 의도를 흡수해 생산 코덱 계약과 대조 후 커밋.

## 범위 밖
벽력유성 설계·미술 변경, 배치 F (b) 보상 캐시·(c) 영물 프리웜(타 관제 세션 소유), 컷인 WIP(Codex 01a061b0 세션).

## 보고
A: 적용 SHA 대조, 오류 165→0 로그, 씰 정/역 라인, 컷인 씰 원인 판정, CI 등재 diff, 캡처 3장. B: 3건 각각 원인/수리/정·역.
브랜치 tip SHA·접촉 경로 목록.

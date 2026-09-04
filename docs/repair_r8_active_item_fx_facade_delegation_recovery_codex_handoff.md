# 지시문 수리R8 — 액티브 아이템 필드 FX 파사드 위임 소실 복구 (축지부·요술 회중시계·경신단 + 흡인진·금강결계) (Codex)

발행: 관제탑 2026-09-05. 사용자 보고(9/5): "경신단·회중시계·축지부 이펙트가 옛날 싸구려 이펙트로 회귀".
기준 HEAD: 발행 커밋의 부모. 격리 워크트리 신규 `codex/repair-r8-active-item-fx-facade-20260905`.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 **커밋** 후 보고. 완전 체크아웃 + 형제 트리 임포트 캐시 씨딩.
에디터 열린 본 트리에서 `--import` 금지.

## 관제탑이 확정한 원인 (추정 아님, 재현 명령 포함)

증상의 정체: 전용 렌더러는 커밋돼 있는데 **파사드가 호출하지 않는다**. 그래서 레거시 절차 그리기
(축지부 원형 오라 `draw_arc`, 회중시계 숫자 시계판 `STOPWATCH_FACE_NUMBERS`, 경신단 호 3주기 폴백)가 나온다.

1. 전용 렌더러 5종(`active_item_chukjibu_renderer.gd`·`active_item_yosul_pocket_watch_renderer.gd`·
   `active_item_heupinjin_renderer.gd`·`active_item_geumgang_barrier_renderer.gd`·`active_item_campfire_renderer.gd`)은
   `0078ec604`(8/27, "미추적 생산 8종 + 씰 17종 회수")에 커밋됐다. 그런데 파사드
   `godot/scripts/items/active_item_effect_renderer.gd`의 위임은 **HEAD 역사에 한 번도 없다**:
   `git log -S"_chukjibu_renderer.draw" -- godot/scripts` → 씰 커밋 `0078ec604` 하나뿐(씰이 생산보다 먼저 착지).
   HEAD 파사드에 남은 위임은 `_campfire_renderer.draw` 하나(:114).
2. 위임의 정본은 두 곳에만 있다:
   - 복구 브랜치 `codex/tower-live-feedback-r4-23cf` @ `f86896206`(8/26, 워크트리 미커밋 보존) 의 파사드.
     함수 위치: `:266 _draw_stopwatch_effect → _yosul_pocket_watch_renderer.draw(canvas, stopwatch_context)`,
     `:276 _heupinjin_renderer.draw(canvas, magnet_context, magnet_particles, shake_offset)`,
     `:285 _geumgang_barrier_renderer.draw(canvas, barrier_context, holy_barrier_particles, shake_offset)`,
     `:288~294 _draw_dash_boost_effect → _chukjibu_renderer.draw(canvas, dash_boost_context, dash_boost_particles, shake_offset)`,
     `:345 _draw_vitamin_pill_effect`, `:354 func _draw_gyeongsinhwan_feather_particle(`(바람 줄기 `draw_line`).
     헤더 `:9 const ChukjibuRenderer := preload(...)`, `:11 const YosulPocketWatchRenderer := preload(...)`, 멤버
     `_chukjibu_renderer`·`_yosul_pocket_watch_renderer`·`_heupinjin_renderer`·`_geumgang_barrier_renderer`.
   - 8/19 본 트리 WIP 백업 `D:/tmp/wip_backup_0819_1813/all_modified.patch` :45074
     `diff --git .../active_item_effect_renderer.gd` 섹션(브랜치 판과 같은 내용).
3. 본 트리의 파사드 WIP는 9/1 착지(T5 `cea5bb64e` 01:30 → +29 −16, BA `e433183ea` 13:42 → +27 −0,
   파일 mtime 09-01 13:15) 과정에서 HEAD 블롭으로 교체되며 소실됐다. 지금 본 트리 파사드 = HEAD(876줄, 더티 0).
   R5 증거표 `docs/regression_baseline_0903_evidence/r5_head_red_clusters.csv` 가 이미
   "Focused field renderers landed orphaned — facade delegation exists only on the abandoned branch" 로 지목했고,
   R5-B rev1 은 "조사만" 이었다. 즉 **오늘 착지의 회귀가 아니라 8/27 반쪽-랜딩(GRT-031) 의 미해결 debt** 가
   사용자 눈에 띈 것이다.
4. 같은 반쪽-랜딩 잔여 2건이 본 트리 **WIP 로만** 살아 있다(브랜치 판과 바이트 동일, HEAD 에는 없음):
   - `godot/scripts/resources/gameplay_item_module_catalog.gd` 렌더러 4키(`active_item_chukjibu_renderer`·
     `active_item_yosul_pocket_watch_renderer`·`active_item_heupinjin_renderer`·`active_item_geumgang_barrier_renderer`)
     + 라벨 리브랜딩. HEAD 카탈로그 grep = 0.
   - `godot/scripts/items/active_item_dash_boost_particle_payload_factory.gd` 의 `"kind": "chukjibu_afterimage"`.
   이 WIP 덕에 `active_item_dash_boost_runtime_smoke` 와 씰의 카탈로그 단언이 본 트리에서만 GREEN(클린 체크아웃 RED).
5. 씰 5종(`active_item_chukjibu_rebrand_smoke`·`active_item_yosul_pocket_watch_rebrand_smoke`·
   `active_item_gyeongsinhwan_renderer_smoke`·`active_item_heupinjin_rebrand_smoke`·
   `active_item_geumgang_barrier_renderer_smoke`)은 CI/pre-push **미등재** → 아무 게이트도 못 잡았다.
   본 트리 실행(9/5): chukjibu_rebrand RED 1·yosul RED 1·gyeongsinhwan RED 4(깃털 위임·호 폴백 잔존·바람 줄기·축지부 위임).

## 브랜치 판을 통째로 가져오면 안 되는 이유

HEAD 파사드는 기준(`a5e1c4edd`, 8/19) 이후 T5(지속시간 게이지 크롬 2단 스택)·BA(모닥불 라우트,
`FEEDBACK18_BA_REMOVE_CAMPFIRE_RENDER_ROUTE_ENV`)·홀로그램 디스크 제거를 받았다. 브랜치 파사드와의 3-way
(`git merge-file -p --diff3 HEAD base branch`) 충돌 7곳: 헤더 상수 블록(BA env 유지 + `STOPWATCH_FACE_NUMBERS` 제거),
`prewarm_assets_step` 사다리 5/6/7단(홀로그램 제거분 vs `_yosul_pocket_watch_renderer.prewarm_assets()`·
`_chukjibu_renderer.prewarm_assets()` 추가), `draw_field_effects` 2곳, `_draw_magnet_field_effect`.
**HEAD 위에 위임만 이식**하라. T5·BA 동작이 역행하면 반송.

## 지시

1. **파사드 이식** (`active_item_effect_renderer.gd`): 위 5 위임 + `_draw_gyeongsinhwan_feather_particle` 복원.
   레거시 제거: `STOPWATCH_FACE_NUMBERS`·숫자 시계판, `_draw_dash_boost_particle`·`draw_arc` 오라, 경신단 호 3주기
   폴백·`ImpactFlareTextureCache.draw_glow` 중심 글로우·`_draw_rotated_texture`·`GYEONGSINHWAN_WIND_SEAL_PATH`
   (씰 `active_item_gyeongsinhwan_renderer_smoke.gd:70~84` 가 정확한 금지/요구 목록이다). 렌더러 5종 자체는 손대지 않는다.
2. **프리웜**: 렌더러 5종 `prewarm_assets()` 를 파사드 `prewarm_assets_step` 사다리에 단계로 넣고, 부트 소유자가
   그 사다리를 실제로 완주하는지 확인(GRT-063 "호출자 없음≠누수 없음", GRT-042 전환 프레임 콜드 생성 금지).
   `active_item_runtime_prewarm_smoke`·`battle_boot_resource_prewarm_smoke` 로 단언. 첫 전투 프레임에 `load()` 0건.
3. **반쪽-랜딩 잔여 커밋**: 카탈로그 4키·payload factory `chukjibu_afterimage` 를 브랜치 판 그대로 커밋
   (본 트리 WIP 와 동일하므로 착지 시 무충돌).
4. **씰**: 5종 GREEN + `.github/workflows/godot-ci.yml`·`godot/tools/run_pre_push_checks.ps1` 동시 등재(락스텝, 차집합 0).
   역방향: 위임 1줄을 지우면 해당 씰 RED 인 것을 보이고 되돌린다. 형제 GREEN: `active_item_dash_boost_runtime_smoke`·
   `active_item_effect_renderer_cache_smoke`·`active_item_effect_update_driver_smoke`·`active_item_effect_controller_reset_smoke`·
   `active_item_campfire_smoke`·`active_item_stopwatch*_smoke`·`active_item_magnet_field*_smoke`·`active_item_holy_barrier*_smoke`.
5. **실창 캡처 5장**(Vulkan, 760x750 플레이필드, 스테이지1 전투 중): 축지부(접힌 길 + 청/금 잔상), 요술 회중시계
   (시간속박 링 + 회복 되감김 프레임), 경신단(바람 깃털 줄기), 흡인진, 금강결계. 레거시 형상(원형 오라·숫자 시계판·
   호 3주기)이 0 프레임임을 프레임 로그로 첨부.
6. 표준 게이트 전체(`.gd` 편집마다 경고 스캔 `-Paths`, headless, `git diff --check`, `git diff` 청결).

## 관제탑 추가 확인 (발행 직후 증보)

- **렌더러는 HEAD 판이 최신이다.** `active_item_chukjibu_renderer`·`yosul_pocket_watch_renderer`·`heupinjin_renderer`·
  `geumgang_barrier_renderer`·`gyeongsinhwan_particles`·`gyeongsinhwan_particle_payload_factory` 6파일 모두
  HEAD 블롭 == 복구 브랜치 블롭 == 본 트리 워킹 블롭(해시 동일). 렌더러를 고칠 필요도, 브랜치에서 가져올 것도 없다.
  캠프파이어 렌더러만 HEAD 가 브랜치보다 새롭다(BA 착지, 유지).
- **미추적 자산 2건 — 반드시 커밋에 포함.** 본 트리에만 존재하고 git 에 없다(`.import` 도 미추적):
  `godot/assets/sprites/effects/items/chukjibu_ground_seal_imagegen_v1.png`(2,624B) +`.import`,
  `godot/assets/sprites/effects/geumgang_barrier_seal_imagegen_v1.png`(3,402B) +`.import`.
  격리 워크트리에는 없으니 `D:/main/bosspong/godot/...` 같은 경로에서 **복사**해 넣고(내용 변경 금지, SHA-256 보고)
  두 PNG 와 두 `.import` 를 커밋하라. 임포트 캐시는 본 트리 `godot/.godot/imported/` 의
  `chukjibu_ground_seal_imagegen_v1.png-4a470d0fcde5d76430918fdb39081f96.{ctex,md5}`·
  `geumgang_barrier_seal_imagegen_v1.png-9b5221921c5605fd79e598a8ac015061.{ctex,md5}` 를 워크트리로 씨딩(본 트리
  `--import` 금지). 이 자산이 빠지면 축지부 바닥 인장·금강결계 인장이 클린 체크아웃/CI 에서 사라지고
  `active_item_chukjibu_rebrand_smoke` 의 `get_ground_seal_texture() != null` 이 RED 다(반쪽-랜딩 재발).
- 렌더러 5종·씰 5종이 참조하는 나머지 자산(`vitamin_pill_icon_hq_v1`·`dash_boost_icon_hq_v1`·회중시계 카탈로그
  아이콘 등)은 `git ls-files` 로 추적 확인 결과를 표로 보고하라. 미추적이 더 나오면 같은 방식으로 포함.

## 범위 밖
렌더러 미술 변경(선 둘레 금지 규칙은 이미 렌더러에 적용됨), 폭화탄/폭렬화통 반쪽-랜딩(R5-B debt, 별건),
`mythic_item_*` 리브랜딩 WIP.

## 보고
원인 재현 출력(`git log -S`·씰 RED 라인), 이식 diff 요지(충돌 7곳 해소 방식), 씰 정/역 라인, CI 등재 diff,
캡처 5장 경로, 프리웜 호출 경로, T5/BA 유지 근거(형제 씰).

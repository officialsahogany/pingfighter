# 배치 V0 rev1 — 프리웜 씰 재귀화 후보 반송 (착지 보류)

기준 후보: `19a94cc70c99e69bcdba3775b840d844b273c48d` (브랜치
`claude/vfx-v0-prewarm-seal-20260908`, 부모 `9f7bcf023`).
원 지시문: `docs/vfx_shader_audit_v0_prewarm_seal_recursion_codex_handoff.md`.
독립 검토서: `D:/codex_tmp/v0_review_20260909/REVIEW.md`.

**작업 폴더는 기존 `D:/claude_tmp/bosspong_v0_seal_9f7bcf023` 을 그대로 쓴다.**
이 폴더는 후보 브랜치 자체의 워크트리이고 status 는 clean 이다. 신규 워크트리를
만들지 말 것. 저장공간 예산 검사에 걸릴 뿐 아니라 필요도 없다.

## 작업 트리의 실측 제약 (먼저 읽을 것)

`D:/claude_tmp/bosspong_v0_seal_9f7bcf023` 은 실측 0.52GiB, `core.sparseCheckout=true`,
에셋이 LFS 포인터(샘플 131바이트, 첫 줄 `version https://git-lfs.github.com/spec/v1`),
`.godot/imported` 없음이다. 소스 편집과 정적 씰에는 충분하지만 **전체 게임
헤드리스 로드와 실창 픽셀 검사는 이 트리에서 성립하지 않는다.**

- 이 트리의 headless load RED 는 환경 결함이다. 회귀로 보고하지 말 것.
- 아래 반증 요구 4(픽셀 증거)는 검토 세션이 쓴 방식을 따른다. 후보 blob 과
  일치하는 렌더러·텍스처 캐시·셰이더만 담은 작은 외부 프로젝트를 만들어
  검사한다(`D:/codex_tmp/v0_review_20260909/material_probe/` 가 동작 예시다).
  전체 프로젝트나 임포트 캐시를 복제하지 말 것.
- 본 지시문은 후보 HEAD `19a94cc70` 에 **없다**. 본 트리 경로
  `D:/main/bosspong/docs/vfx_shader_audit_v0_prewarm_seal_recursion_rev1_codex_handoff.md`
  에서 읽는다(커밋 `946782d88`).

## 보류 사유

재귀 열거 개선은 통과다. 그러나 후보가 새로 추가한 프리웜 배선 3종 중 1종이
실제로 셰이더를 그리지 않으며, 씰이 그 배선을 전부 제거해도 GREEN 이다.
"프리웜 커버리지가 늘었다"는 후보의 핵심 주장이 현재 증거로 성립하지 않는다.

## 통과로 확정된 부분 (다시 검증하지 말 것)

- 씰 재귀 탐색 개선. 하위 디렉터리 셰이더 누락이 RED 로 잡히는 레그와
  요구 키 제거 RED 레그 모두 재현됐다.
- `starpoint_soft_halo` 는 오탐이었다는 정정. 기존 step10 `sync_drop` 이 헤일로
  슬롯 ShaderMaterial 까지 발행한다. `dash_token_boost_ring` 도 step3 커버다.
- step31 `pillar_orb_liquid` 의 전용 UPDATE_ALWAYS SubViewport 슬롯 배선.
- 후보 diff 의 `git diff --check` exit 0.
- 게이트 트리 headless load 의 PNG/WAV/MP3 오류는 LFS 포인터 환경 결함이다.
  V0 회귀가 아니다. 다만 load PASS 로도 계상하지 않는다.

## P1-A — step33 은 대상 셰이더를 드로우에 유지하지 않는다

`godot/scripts/core/battle_pso_prewarmer.gd:1878`
`_prewarm_tower_route_collision_fx_shader()` 가
`draw_pickup_events()` / `draw_arrival_flash()` 를 호출한다.

호출되는 렌더러 `godot/scripts/tower_ascent/tower_ascent_route_collision_fx_renderer.gd`:

- 161행 `var previous_material: Material = canvas.material`
- 186행 `canvas.material = _halo_material`
- 203행 `canvas.material = _piece_material`
- 278행 `canvas.material = previous_material`
- 도착 섬광도 299·300·317·351행에서 동일

`CanvasItem.material` 은 커맨드 단위 상태가 아니라 노드 속성이다. 같은 `_draw`
안에서 대입하고 되돌리면 마지막 대입만 남아 전 커맨드가 원래 머티리얼로
그려진다. 대상 셰이더는 한 번도 렌더되지 않고 PSO 도 서지 않는다.

**이 패턴은 이 저장소가 이미 봉인한 트랩이다.** `docs/godot_runtime_traps.md`
GRT-035 동반 발견 "immediate `_draw()` 안의 `canvas.material` 스왑은 no-op다"
(2026-08-02 증명). V0 의 신규 결함은 이 경로를 "실제 shader draw 를 보장하는
step33 owner" 로 승격한 것이다.

검토 측 Vulkan 반증: 픽업 렌더의 halo/piece 셰이더를 항상 자홍색을 내는
sentinel 로 교체해도 **전체 픽셀 바이트가 동일**했다(`production_nonzero_bytes=4060`
으로 그림 자체는 존재). 같은 sentinel 을 CanvasItem 에 유지한 대조군에서는
픽셀이 바뀌었다. 증거 `D:/codex_tmp/v0_review_20260909/material_probe/`.

### 수리 방향

step32 가 쓰는 전용 FX 호스트 패턴을 따른다. 대상 머티리얼을 **프레임 종료까지
유지하는** 전용 CanvasItem 또는 SubViewport 를 프리웜 소유로 두고, halo 와
piece 를 각각 별도 호스트나 별도 스텝으로 발행한다.

라이브 렌더러의 시각 동작 변경은 V0 범위 밖이다. 기존 렌더러를 전면 개조하지
말 것. 프리웜 전용 경로만 추가한다.

이 배선이 이번 rev 안에 성립하지 않으면, step33 owner 주장을 철회하고
`tower_route_collision_fx` 를 미커버로 정직하게 표기하는 편을 택한다.
허위 owner 를 남기는 것보다 낫다.

## P1-B — 신규 배선을 전부 제거해도 씰이 통과한다

`godot/tests/battle_shader_pso_coverage_seal_smoke.gd:76-95`.

- dispatch 검사 목록에 기존 6종만 있고 신규 3종이 없다.
- `declared_steps >= 31` 인데 후보는 `WARMUP_DRAW_STEPS := 34` 를 선언한다.
  34 → 31 로 낮춰 신규 3단계를 전부 실행 불가로 만들어도 통과한다.
- `_extract_dictionary_paths()` 는 키만 읽는다. `battle_pso.step33` 을
  `does_not_exist.step999` 로 바꿔도 통과한다.

검토 측 6개 변형 실측에서 신규 배선 삭제·수명 축소·허위 owner 3종이 모두
exit 0 / PASS=1 이었다. 증거 `D:/codex_tmp/v0_review_20260909/probe_results.json`.

### 수리 방향

1. 신규 dispatch 3종 이름을 `_prewarm_draw_step` 본문 검사에 추가한다.
2. 하한을 34 로 올린다. 정확한 리터럴 고정은 금지(GRT-035, 매 배치 충돌).
   하한만 올린다.
3. **owner 문자열이 실행 범위 안을 가리키는지 검사한다.** 커버리지 표의
   `battle_pso.stepNN` 에서 NN 을 파싱해 `NN <= WARMUP_DRAW_STEPS` 이고 해당
   dispatch 가 실제로 존재하는지 단언한다. 표 길이나 절대 인덱스에 의존하지
   말 것.

## 반증 요구 (이번 rev 의 착지 조건)

아래 레그가 **실제로 RED 를 내는 것**을 로그로 제출한다. 씰이 GREEN 인 것만으로
착지 판정하지 않는다.

1. 신규 dispatch 31·32·33 을 각각 하나씩 제거 → 각각 RED
2. `WARMUP_DRAW_STEPS` 34 → 31 → RED
3. step33 owner 를 존재하지 않는 문자열로 교체 → RED
4. **P1-A 기능 증거**: 대상 셰이더를 sentinel 로 교체하면 프리웜 경로의 픽셀이
   바뀐다. 교체 전후 픽셀 차이를 수치로 제출한다. 구조 GREEN 은 증거가 아니다
   (GRT-045).

각 레그는 래퍼 exit 숫자와 종단 판정 줄을 함께 남긴다.

## 성능

배선 전후 최소 100프레임 평균·최대와 첫 사용 비용이 산출물에 없다. 프리웜
3종 추가의 성능 수용은 미검증 상태다. 이번 rev 에서 측정해 제출한다. 판정은
`process.shell.delta` 정본 지표를 따른다.

## 처분 규칙

- 본 트리 편집·통합·푸시 금지. 후보 브랜치에 커밋하고 보고한다.
- V2·V3·V4·V5 워크트리와 사용자 게임/에디터를 건드리지 않는다.
- main prewarmer 의 `dash_divider_anim_progress: 0.7→1.0` WIP 는 보존한다.
- 미검증이어도 커밋 후 보고한다.

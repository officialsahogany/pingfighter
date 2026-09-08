# 배치 — 탑 경로 충돌 FX 라이브 셰이더 미적용 수리

기준 HEAD: 발행 커밋의 부모. 격리 워크트리 신규 생성 전에 저장공간 예산을
확인하고, 가능하면 종료가 확인된 기존 폴더를 재사용한다.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치 커밋 후 보고(미검증이어도 커밋).

## 확정 결함

`res://shaders/playfield/tower_route_collision_fx.gdshader` 는 현재 게임에서
**한 번도 적용되지 않는다.** 탑 경로 픽업과 도착 섬광은 텍스처만 그려지고
셰이더의 `energy_gain` / `alpha_power` / `white_core` 발광이 전부 빠진 상태로
보이고 있다.

### 경로

- 생산 호출자: `godot/scripts/tower_ascent/tower_ascent_flow_renderer.gd:8510`
  `_route_collision_fx_renderer.draw_pickup_events(canvas, event_models)`,
  같은 파일 8567행 `draw_arrival_flash(canvas, model)`. `canvas` 는 탑 화면의
  **공유 CanvasItem** 이고 즉시모드로 그린다.
- `godot/scripts/tower_ascent/tower_ascent_route_collision_fx_renderer.gd:114`
  `if canvas is CanvasItem and is_pipeline_ready():` 가 참이면 항상 `_draw_pickup_events_textured()` 로 간다.
  프리웜이 텍스처·머티리얼을 채우므로 생산에서는 이 분기가 항상 선택된다.
- 그 텍스처 경로가 결함이다.
  - 161행 `var previous_material: Material = canvas.material`
  - 186행 `canvas.material = _halo_material`
  - 203행 `canvas.material = _piece_material`
  - 278행 `canvas.material = previous_material`
  - 도착 섬광도 299·300·317·351행에서 동일

`CanvasItem.material` 은 커맨드 단위 상태가 아니라 **노드 속성**이다. 같은
`_draw` 안에서 대입하고 되돌리면 마지막 대입만 남아 전 커맨드가 원래
머티리얼로 그려진다.

### 근거 세 갈래

1. `docs/godot_runtime_traps.md` GRT-035 동반 발견 "immediate `_draw()` 안의
   `canvas.material` 스왑은 no-op다" — 2026-08-02 증명 완료.
2. 2026-09-09 독립 검토의 Vulkan 반증. 생산 렌더러를 그대로 추출한 프로젝트에서
   halo/piece 셰이더를 자홍색 sentinel 로 바꿔도 **전체 픽셀 바이트가 동일**했다
   (`production_nonzero_bytes=4060` 으로 그림 자체는 존재).
   증거 `D:/codex_tmp/v0_review_20260909/material_probe/`.
3. 위 생산 분기 정독.

## 범위

라이브 렌더 경로가 두 머티리얼을 **실제로 적용하도록** 고친다. 셰이더 파일 자체,
텍스처, 파라미터 값, 이펙트의 의도된 모양은 바꾸지 않는다. 지금 빠져 있는 빛을
되살리는 것이지 새 연출을 설계하는 배치가 아니다.

`battle_pso_prewarmer.gd` 의 step33 프리웜(V0 rev1 `7dc57c236`)은 건드리지 않는다.
그쪽은 이미 전용 SubViewport 에 머티리얼을 유지하는 방식으로 분리돼 있고,
이 배치가 라이브 소비자를 되살리면 그 프리웜이 비로소 의미를 갖는다.

## 수리 방향

공유 캔버스에 즉시모드로 그리는 한 머티리얼 스왑은 성립하지 않는다. 머티리얼
단위로 **그리는 주체를 분리**해야 한다. 후보 방향은 다음 둘이며, 선택 근거를
보고에 남긴다.

1. halo 와 piece 각각에 전용 자식 `CanvasItem` 을 두고 각 노드의 `material` 을
   고정한다. 부모는 좌표·클립·z 순서만 소유하고, 각 자식이 자기 머티리얼로
   자기 프래그먼트만 그린다.
2. 두 머티리얼을 하나로 합칠 수 있으면 합치고, 차이(`energy_gain` 1.08/1.42,
   `alpha_power` 0.72/0.88, `white_core` 0.16/0.38)를 셰이더 유니폼이 아니라
   per-instance 값으로 넘긴다. 이 경우 인스턴스 단위 전달 방법을 명시한다.

`_draw_pickup_events_fallback` / `_draw_arrival_flash_fallback` 의 비텍스처 폴백은
그대로 둔다. 파이프라인 미준비 시 경로다.

### 지키는 계약

- 좌표·클립: 게임 캔버스는 760x750 전체다. 레거시 80px 인셋을 넣지 말 것.
- 새로 만드는 호스트는 명시적 수명 정리가 필요하다. 점수·서브·리셋·취소에서
  해제한다(GRT-062, GRT-063).
- `_draw` / `_process` / 첫 전투 프레임에서 할당·이미지 스캔·동기 로드 금지.
  준비는 부트/스테이지 진입에서 한다.
- `draw_polygon` 계열을 새로 쓴다면 UV 정규화 규칙을 확인한다(GRT-033).
  4점 텍스처 쿼드는 `draw_primitive` 를 쓴다(GRT-066).

## 반증 요구 (착지 조건)

구조 GREEN 은 증거가 아니다(GRT-045). 아래를 실측으로 제출한다.

1. **sentinel 픽셀 변화**: 생산 호출 경로에서 halo 셰이더만 sentinel 로 교체 →
   픽셀 변화 바이트 > 0. piece 만 교체 → > 0. 양쪽 교체 → 두 값의 합에
   준하는 변화. 원본 복원 → 변화 0.
   현행 코드에서 같은 검사가 **0 바이트**임을 대조군으로 함께 제출한다.
   이 대조가 없으면 수리 증명이 성립하지 않는다.
2. **두 머티리얼이 각각 적용됨**: halo 만 바꾼 변화와 piece 만 바꾼 변화가
   서로 다른 영역에서 발생함을 보인다. 한쪽 머티리얼이 양쪽을 덮어쓰면 실패다.
3. **실창 육안 확인**: 탑 경로 픽업과 도착 섬광을 수용 해상도에서 캡처한다.
   수리 전후를 나란히 제출한다. 발광이 살아난 것이 보여야 한다.
4. 새 호스트의 수명 정리. 점수·서브·리셋·취소 각각에서 해제되는 것을 확인한다.

각 레그는 래퍼 exit 숫자와 종단 판정 줄을 함께 남긴다.

## 표준 게이트

- 접촉 `.gd` 에 대한 focused `run_warning_scan.ps1`
- `run_headless_load_check.ps1`
- `git diff --check`
- 관련 focused 스모크와 역레그

sparse / LFS 포인터 트리에서는 전체 로드와 실창 캡처가 성립하지 않는다. 실에셋과
임포트 캐시를 가진 환경에서 돌린다. 새 전체 복제를 만들지 말고, 나이틀리 스냅샷에
후보 블롭만 오버레이하는 방식을 쓴다. 워킹본 통째 복사는 금지다.

## 처분 규칙

- 본 트리 편집·통합·푸시 금지. 후보 브랜치에 커밋하고 보고한다.
- 다른 세션의 워크트리와 사용자 게임/에디터를 건드리지 않는다.
- 미검증이어도 커밋 후 보고한다.

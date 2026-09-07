# Tower 층 진입 제목과 구름 공개 계약

2026-09-08, FB23-C rev1 이후 정본. 원래 요구인 1층 제목 1회·2초 표시를 유지한다.
`b1f90ecce`에서 별도 ambient run-intro 시계를 공통 `floor_reveal_state`로 이관했고,
`60f54f491`은 제목 뒤 첫 노드를 자동 진입하도록 변경했다.

## 새 런 1층

1. 시작 카드·선택적 서막 뒤의 생산 진입점은 `prepare_new_run_map` →
   `begin_new_run_map`이다. 후자는 실제 첫 노드를 `MAP_TRANSITION` 대상으로
   고정하고, `_floor_reveal_state.begin_if_needed(1, 0)`으로 제목을 arm한다.
   이 호출의 `0`은 제목 창을 여는 기준이며 run-state 공개 층을 0으로 바꾸지 않는다.
2. arm 직후에는 `pending=true`, `target_floor=1`, `active=false`, `progress=0`이다.
   ambient update나 검은 전환막 아래의 프레임은 제목 시간을 소모하지 않는다.
3. 실제 fullscreen map draw의 `_mark_new_run_map_visible`이 암전 alpha 0과
   첫 지도 소유권을 확인한 뒤 `begin_visible_animation`을 호출한다.
   renderer는 `floor_reveal_visual`에서 활성 제목 모델을 받는다.
4. 공통 visible 시계는 2.0초 동안 진행한다. 왼쪽 클릭 스킵과 긴 프레임 보호는
   기존 floor-reveal state가 맡는다. 제목 완료/스킵 후 오버레이가 닫히고,
   기존 도착 소유자가 첫 노드 encounter를 한 번 전달한다. 첫 진입 ROUTE_AIM은 없다.
5. `get_run_intro_title_visual_model()`은 빈 호환 hook이다. 여기에 별도 시계를
   다시 arm하면 같은 런의 이중 제목 또는 승리 후 재생을 만들 수 있다.

## 구름과 승리 후 경로

- 첫 지도에서 실제 `revealed_floor`는 이미 1이다. 제목의 `target_floor`도 1이다.
  구름 벽은 `target_floor > revealed_floor`일 때만 공개 애니메이션을 적용하므로,
  첫 제목 동안 잠긴 상층의 구름 경계·차폐는 그대로여야 한다.
  제목 상태의 `active=true`를 곧바로 상층 구름 공개로 해석하지 않는다.
- 상층 첫 진입은 기존 `_resolve_route_target` → 공통 reveal 경로를 유지한다.
  공개 완료 상태·RNG·스킵·reset·구름 예산 계약은 바뀌지 않는다.
- `begin_vertical_slice()`는 승리 후 경로 진입이다. 첫 보스 승리 및 토큰 없는
  F5 경로에 1층 제목을 추가하지 않는다. 첫 제목/닫힘 저장 복원도 제목을 반복하지 않는다.

## 씰

- `tower_map_floor_reveal_cloud_contract_smoke`: 실제 새 런 API로 pending을 만들고,
  가시화 전 정지·암전 거부·가시화 후 72Hz 144 tick 종료·첫 노드 1회 도착·RNG 보존·
  승리 후 재생 없음과 상층 구름 경계 불변을 검사한다. 타이머와 공개 층을 직접 주입하지 않는다.
  가시화 경계의 수동 호출은 아래 실창 생산 씰과 함께 사용한다.
- `tower_floor_entry_title_production_smoke`: 실제 draw 경로의 노출, 표시 길이,
  스킵 및 자동 첫 진입을 검사한다. `tower_ascent_vertical_slice_smoke`는 시작 카드/
  서막 이후 배선, 첫 도착, 저장 복원과 승리 후 두 경로를 검사한다.
- `run_feedback23_c_rev1_validation.ps1` 기본 smoke 목록은 위 세 씰을 포함한다.
  기존 CI/pre-push의 cloud-contract 등록은 유지한다.
- 반증은 생산 `begin_if_needed(1, 0)` 호출 제거이다. 제목 arm/가시화/표시 시간이
  반드시 RED가 되어야 한다. 별도 ambient hook을 되살려 씰만 통과시키지 않는다.

지도 draw, 제목 아트·모션, 부트 `new_run_map.prepare` 범위는 이 계약 정리로 변경하지 않는다.

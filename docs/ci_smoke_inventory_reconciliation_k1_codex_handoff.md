# 지시문 배치 K1 — CI 가 참조하는데 HEAD 에 없는 스모크 8개 정리 (저장소 수명 검사 착지의 선행 조건)

발행 2026-09-08 (관제탑 Claude). 대상 Codex(새 세션, XHIGH). 계기 = 배치 J1 착지(`264ea7edc`) 뒤 저장소 수명 검사 WIP 를 착지하려는데 그 WIP 가 도입하는
focused smoke inventory 검사가 **HEAD 에서 RED** 다. 원인은 CI 목록이 참조하는 스모크 파일이 HEAD 에 없고 워크트리에 미추적으로만 있는 반쪽 랜딩이다(GRT-031 계열).

## 0. 실측 (관제탑, HEAD 기준)

`.github/workflows/godot-ci.yml` 이 참조하는 스모크 440개 중 **8개가 HEAD 에 없다.** 8개 모두 본 트리에 미추적 파일로 존재한다.

| 스모크 | 판정 | 비고 |
|---|---|---|
| `battle_fx_map_boundary_smoke.gd` | 착지 가능 | preload 24개 전부 HEAD 에 있음 |
| `character_select_live2d_touch_cursor_smoke.gd` | 착지 가능 | preload 2개 |
| `serin_chest_click_runtime_smoke.gd` | 착지 가능 | preload 6개 |
| `serin_click_runtime_smoke.gd` | 착지 가능 | preload 6개 |
| `serin_max_idle_runtime_smoke.gd` | 착지 가능 | preload 4개 |
| `battle_fx_scope_contract_smoke.gd` | 차단 | `scripts/core/battle_field_fx_host.gd` 가 HEAD 에 없음(미추적) |
| `mika_hanmiryang_fullmotion_runtime_smoke.gd` | 차단 | `character_live2d_outer_haze_draw.gd` 가 HEAD 에 없음 |
| `mika_hanmiryang_max_idle_runtime_smoke.gd` | 차단 | 동일 |

## 1. 요구

### K1-1 — 착지 가능 5개 (차단급)

다섯 스모크를 각각 표준 러너로 실행해 GREEN 을 확인하고, 실패하면 원인을 지목하라(테스트 결함인지 생산 결함인지). GREEN 인 것만 후보에 담아라.
파일은 본 트리 미추적본을 **읽기 전용으로 복사**해 후보 브랜치에 넣는다. 본 트리는 편집하지 마라.

### K1-2 — 차단 3개 (차단급)

`battle_field_fx_scope.gd`·`battle_field_fx_host.gd`(FX 스코프 작업, 미추적)와 `character_live2d_outer_haze_draw.gd`(Live2D 작업, 미추적)가 함께 착지해야 그 스모크가 산다.
각 파일의 소유 작업이 무엇인지, 그 생산 소비자가 HEAD 에 이미 있는지(즉 지금 착지해도 안전한지)를 조사해 표로 보고하라.
**임의로 착지 후보에 담지 마라.** 안전하면 후보에, 아니면 "CI 참조를 제거하고 그 작업 착지 시 다시 넣기"를 권고안으로 제시하라.
참고: `battle_field_fx_scope.gd` 는 9/7 에 관제탑이 30행 타입 표기만 고쳐 둔 상태다(그 줄을 유지할 것).

### K1-3 — 인벤토리 검사 GREEN (수용)

K1-1·K1-2 반영 후 `verify_focused_smoke_inventory.ps1`(저장소 수명 WIP 가 도입) 이 GREEN 이 되는지 확인하라. 그 검사 자체는 본 트리 미추적이므로 사본으로 실행하고 경로를 보고에 남긴다.
CI/pre-push 목록은 **줄이는 방향으로 고치지 마라** — 참조를 지우는 것은 K1-2 권고안이 승인된 항목에 한한다.

## 2. 하지 말 것

본 트리 편집·통합·푸시 금지. 다른 세션의 미추적 WIP 를 후보에 통째로 쓸어담지 마라(필요한 파일만, 목록을 보고에 명시).
레인 토큰 프로토콜 준수, 03:00~나이틀리 종료 측정 금지. 격리 브랜치 커밋, 착지는 관제탑.

## 3. 회신

8개 판정표(GREEN/RED/차단·원인), 후보에 담은 파일 목록과 사유, K1-2 조사표와 권고안, 인벤토리 검사 결과. 확정/유예/차단/미검증.

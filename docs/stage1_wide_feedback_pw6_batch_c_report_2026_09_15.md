# PW-6 배치 C — 건곤환문 HUD 로프 기준선

- 상태: `review_pending` (착지: 관제탑)
- 기준: `77bd8647e2f1785c43d8393b069387d9a1488c58`
- 트리: `C:/codex_gate_trees/mt_d_8b29f013_20260910`
- 브랜치: `codex/warp-gate-hud-anchor-20260915`
- 범위: 지시서 배치 C만. 본 트리 편집·통합·푸시 없음.
- 시작 상태: ` M godot/assets/**` 676개, 그 외 porcelain 0, index 비어 있음.
  해당 유령 더티는 수정·스테이징하지 않았다.
- 검증 중 깨끗한 LFS 포인터 38개를 같은 OID로 실체화하면서 유령 표시가
  714개로 늘었다. 자산의 실제 Git diff는 없고, 커밋에 자산은 포함하지 않는다.

## 구현과 좌표 계약

`hud_rope_context`의 기존 패들 높이별 원 단면 계산 결과를
`player_rope_left/right`로 내보낸다. 워프 상태는 이를 읽고 이동 허용 범위,
양방향 감기, 입장 섬광, 개방/재개/종료 포털, 거울 충돌/그리기 오프셋,
활주 잔상의 입장 위치를 같은 선에 맞춘다. 활성 중 공유 컨트롤러의 이동용
설정에서 로프 접촉만 제외하므로 걷기와 활주 모두 반동보다 워프를 먼저
사용한다. 원본 HUD 설정은 유지되어 비활성 프레임에 로프가 복귀한다.

지시서의 `147+55` 예시는 구슬의 최대 반지름이다. 실제 PW-4 로프는
패들 수직 구간과 구슬이 만나는 단면을 사용한다. 따라서 기본 155×50
패들, 1334 폭에서 수용 좌표는 `x_L=169.9129`, `x_R=1214.434`다.
반지름이나 여유 상수를 새로 복제하지 않았다. 높이가 달라지면 기존
로프 계산을 그대로 따른다. 760 폭은 `0/760`을 유지한다.

기존 아이템 패들 크기 동기화의 활성 워프 허용 범위는 이 내부 구간을
포함하며, 배우/공 충돌 컨텍스트는 워프 상태의 기존 facade를 소비한다.
보스, 이동 배율, 활주 거리, FX 아트는 변경하지 않았다.

## GREEN

모든 경로는 아래 트리의 `godot/`를 기준으로 한다.

| 검증 | 결과 | 로그 |
| --- | --- | --- |
| focused | PASS=7 FAIL=0, wrapper exit 0 | `.godot/pw6_c_focused_final.log` |
| headless load | graceful shutdown, wrapper exit 0 | `.godot/pw6_c_load_initial.log` |
| 변경 GDScript 7개 warning scan | 경고 0, wrapper exit 0 | `.godot/pw6_c_warnings_final.log` |
| 하네스/미러 | 64파일 미러, harness ok, exit 0 | `.godot/pw6_c_harness_final.log` |
| Vulkan 1920×1080 | wrapper exit 0, terminal/tree_quit 확인 | `.godot/pw6_c_vulkan_green.log` |
| diff 검사 | worktree / index `git diff --check` 통과 | 커밋 전 실행 |
| CI/pre-push inventory | 570개, 기존 허용 누락 5개, new/stale/errors=0 | `.godot/pw6_c_inventory.log` |

focused 씰:

- `warp_gate_hud_anchor_smoke.gd`: 폭 1334/1200/760 × 높이 50/75 ×
  좌우 × 걷기/활주 = 24조합. 실제 컨트롤러, 로프 접촉 경계, 입장 섬광,
  잔상, 거울, 라운드 재개/만료, 비활성 로프 복귀를 확인했다.
- `warp_gate_port_smoke.gd`
- `warp_gate_afterimage_smoke.gd`
- `warp_gate_fx_host_lifecycle_smoke.gd`
- `hud_rope_bounce_resolver_smoke.gd`
- `player_rope_bounce_smoke.gd`: 활주 반동 99.6758 px 유지.
- `boss_rope_bounce_smoke.gd`

Vulkan 생산 node FX의 두 포털 목 위치 오차는 0.01 framebuffer px 미만.
각 선 주변 밝아진 픽셀은 좌 10499 / 우 9615개였고 캡처를 직접 확인했다.

- 이미지: `.godot/pw2/captures/pw6_c_35764_20260915144720650_dalji_stage1_1920x1080_warp_active_hud_anchor.png`
- 엔진 로그: `.godot/pw6_c/vulkan_35764_20260915144720650/engine.log`
- 실행: `./tools/run_warp_gate_hud_anchor_vulkan_qa.ps1`
- caller/engine BelowNormal 확인. 기존 D: 편집기 유지, headless import 없음.

## 의도한 RED와 복원

- 워프 선을 0/field-width로 임시 복원: failures=192, wrapper exit 1.
  `.godot/pw6_c_reverse_wall.log`
- 로프 접촉을 다시 허용해 final wrap보다 먼저 작동: failures=88,
  wrapper exit 1. `.godot/pw6_c_reverse_rope_first.log`
- 두 패치를 모두 복원한 후 위 focused 7/7을 확인했다.

## 기준선 / 환경 / 미실행

- 기존 `warp_gate_entry_flash_smoke.gd`는 프리웜 반복 한도 24에서 실패한다.
  `77bd8647e`의 원본 presentation을 별도 fixture로 로드해 동일하게
  25번째 단계에서 RED(exit 1)를 재현했다.
  `.godot/pw6_c_baseline_prewarm.log`
- 해당 테스트의 복사본에서 반복 한도만 512로 늘린 보조 검사는 PASS=1/1,
  wrapper exit 0이다. 원본 테스트는 수정하지 않았다.
  `.godot/pw6_c_entry_flash_sliced.log`
- 첫 스모크/Vulkan의 LFS 포인터·import 캐시 누락은 hash 일치하는
  donor 자료로 격리 트리에서 보충 후 해소했다. 기존 676개 유령 더티는
  보호하고, 깨끗한 LFS 포인터만 동일 OID 데이터로 실체화했다.
  `.godot/pw6_c_hydration_1.json`, `.godot/pw6_c_hydration_2.json`
- Vulkan에 기존 지시서의 `WritheEmberMaterial` unknown preset 경고가 남는다.
  종료 시 `ObjectDB instances leaked` 경고도 남으며 원인은 미확정이다.
  wrapper의 serious-error 판정은 0이고 기능/픽셀 PASS와 별도로 기록한다.
- full warning scan, nightly 전체, 수동 자연 플레이, 16:10/4K,
  fresh-process 성능 인과 측정은 실행하지 않았다.
- CI/pre-push에는 신규 씰 한 개를 같은 위치에 추가했다. 커밋 전 index tree를
  `verify_focused_smoke_inventory.ps1 -Treeish <tree>`로 검증했다.
  최종 커밋 SHA는 완료 응답에 보고한다.

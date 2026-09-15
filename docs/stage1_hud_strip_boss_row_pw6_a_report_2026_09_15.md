# PW-6 배치 A — HUD 스트립 제거 / 보스 행 조정

상태: **review_pending**. 지정 격리 브랜치의 후보이며 착지는 관제탑 담당.

- 기준선: `77bd8647e2f1785c43d8393b069387d9a1488c58`
- 브랜치: `codex/stage1-hud-strip-boss-row-20260915`
- 트리: `C:/codex_gate_trees/d0_render_timing_20260912`
- 검증일: 2026-09-16 KST. 범위는 지시문의 A1/A2/A3.
- 본 트리 편집·통합·푸시 없음. B 이동/질주 배율과 C 워프 게이트는 변경하지 않았다.

## 구현과 생산 경로

### A1. 보유 무공 스트립

`runtime_perk_hud_strip_renderer.PERK_HUD_STRIP_ENABLED := false` 단일 제품
기본값을 선택했다. `battle_scene_drawer`는 스트립 렌더러와 6슬롯 발동 FX
호스트를 생성하지 않으며 draw/hover/tooltip/activation/rebuild 경로를 막는다.
기존 FB16 T2/T3/T4 및 FB17 T3 렌더러 씰은 명시적 `Drawer.new(true)`로 유지한다.
TAB의 `character_info_overlay_perk_presenter`와 무공 획득/보유 상태는 유지한다.

PSO의 스트립 호스트 생성·prepare·해당 셰이더 제출을 생략했다. 공용 아이콘과
무공 선택/TAB overlay 프리웜은 다른 소비자가 있어 유지한다. PSO draw step 24는
ward/reverb도 담당하므로 단계 수와 스케줄러 계약을 유지한다. 핫패스 할당을
추가하지 않았다.

### A2. 보스 카드 트레이

`stage1_pillar_hud_scene_drawer`의 스트립 높이 예약/엔트리 조회를 제거했다.
공용 통화 밴드 상수는 `stage1_pillar_ui_layout`이 소유하고, 카드 앵커는
`(24, top_limit + 4)`이며 기본 field y는 52이다. 렌더러가 발행한 카드 rect와
기존 hover/tooltip/장애물 소비 경로는 유지한다.

### A3. 보스 행

`battle_playfield_width_policy`가 풀블리드 boss y49와 orb y128을 소유한다.
760은 boss y25, 기존 orb offset70을 유지한다.

- 시작: scene config/lifecycle이 목적지 폭의 정책을 읽는다.
- 전환·라운드 reset: 이전 boss_pos에 남은 행을 목적지 정책으로 교체한다.
- 공 충돌/serve, AI 예측, 효과/스킬, draw context: 실제 owner boss_pos를 읽는다.
- 보스 공 등장 타깃: owner boss_pos.y + hitbox + ball radius.
- 허공환영: 소멸 행과 실제 공 도착 예측에 동일 boss_y를 사용한다.
- 보스 로프: `hud_rope_context`에 남아 있던 y25 충돌 띠를 실제 boss_pos로
  변경했다. 오른쪽 구슬 chord와 왼쪽 개별 카드 반동을 검증했다.
- 스프라이트/하이라이트: 생산 draw context와 실제 Vulkan 캡처 경로에서 확인했다.

호환용 BOSS_Y 별칭은 정책의 legacy 기본값을 가리킨다. bootstrap/AI의 누락
context 기본값, 스프라이트의 상대 오프셋은 실제 행을 덮어쓰는 경로가 아니다.
영물 모래 감옥도 발동 시 owner boss_pos.y를 저장함을 확인했다.

추가로 760 전장 화면 역산값 `760.000061`이 풀블리드로 오인되던 경계 문제를
발견했다. 비교 여유 0.001 field px를 적용했고, 좁은 창 카드 씰과 760 역방향
검증으로 확인했다. FB16 T2의 낡은 아이콘 inset 기대값도 기존 FB24 socket의
실제 비율 `9 * scale / (85 / 52)`에 맞췄다. 아이콘 생산 렌더러는 바꾸지 않았다.

## 기능 GREEN

증거 루트는 지정 트리의 `godot/.godot/pw6_a/`이다. 최종 focused wrapper
**exit 0, `Smoke summary: PASS=22 FAIL=0 TOTAL=22`**:

```text
perk_hud_strip_disabled_smoke
stage1_wide_boss_row_smoke
feedback16_t2_perk_hud_layout_smoke
feedback16_t3_perk_hud_activation_fx_smoke
feedback16_t4_perk_hud_hover_tooltip_smoke
feedback17_t3_activation_expansion_smoke
boss_skill_card_hud_spec_smoke
boss_skill_card_wide_anchor_smoke
stage1_playfield_full_bleed_layout_smoke
stage1_playfield_full_bleed_border_smoke
battle_playfield_width_policy_smoke
boss_rope_bounce_smoke
player_rope_bounce_smoke
hud_rope_bounce_resolver_smoke
perk_hud_strip_smoke
mystic_dice_display_projection_smoke
stage1_playfield_width_context_parity_smoke
stage1_playfield_width_stage_entry_smoke
stage1_playfield_width_highlight_smoke
boss_ai_context_builder_smoke
stage1_wide_boss_guard_rate_smoke
battle_hud_obstacle_layout_smoke
```

- `final_focused.log`: 각 테스트의 실제 terminal과 wrapper 합계.
- `warning_scoped_verified.log`: 변경 GDScript **32개**, wrapper exit 0,
  `Godot warning scan passed with no GDScript warnings.`
- `headless_verified_final.log`: wrapper exit 0, 정상 종료 마커 및
  `Godot headless load check passed.`
- `git diff --check`: 통과. CI/pre-push에 신규 씰 2개를 함께 등록했다.
- `inventory.log`: staged immutable tree 대상으로 focused inventory 검증.

### 가드율

지정 `stage1_wide_boss_guard_rate_smoke`의 동일 seed/200회 결과:

| 경우 | 방어 | 가드율 | 방향 전환 평균 | timeout |
| --- | ---: | ---: | ---: | ---: |
| 760, 보스 폭 보정 ON | 171/200 | 85.5% | 1.375 | 0 |
| 1334, 보스 폭 보정 ON | 167/200 | **83.5%** | 1.555 | 0 |
| 760, 보정 OFF | 171/200 | 85.5% | 1.375 | 0 |
| 1334, 보정 OFF | 129/200 | 64.5% | 0.885 | 0 |

지정 84% ±3 조건을 만족한다. 별도 로프 하네스는 로프 OFF 83.5%, ON 80.0%,
클램프 제거 78.5%이며 기존 5%p 이내 계약을 통과한다. 코너 추적에서 클램프 ON은
접촉/반전 0/0, OFF는 24/47이다. 두 하네스 결과를 혼동하지 않는다.

## 의도적 RED 반증

실제 제품 소스를 한 항목씩 임시 변경하고 검사한 뒤 원복했다.

1. `PERK_HUD_STRIP_ENABLED = true` → `reverse_strip_on.log`, wrapper **exit 1**,
   `PASS=0 FAIL=1`: draw/hover/tooltip/호스트/PSO 제품-off 주장들이 실패.
2. `FULL_BLEED_BOSS_LANE_OFFSET = 0` → `reverse_boss_row.log`, wrapper **exit 1**,
   `PASS=0 FAIL=1`: startup/reset/serve/충돌/AI/효과/draw/intro 행 주장이 실패.

원복 후 위 22개 최종 GREEN을 얻었다. off 검증에는 실제 보유 무공, 발동 이벤트,
오래된 hover receipt를 넣고, 독립 enabled spy draw=1로 공허한 통과를 방지했다.
760을 사이에 둔 `1334 → 760 → 1334` 실제 라운드 reset도 검사한다.

## Vulkan / 픽셀 / 기하

생산 Mobile/Vulkan 경로, 실제 framebuffer와 window 크기를 확인했다.
모든 엔진 PID의 BelowNormal을 검증했고 각 실행은 고유 log를 사용했다.
기존 사용자 editor/game을 종료하지 않았다. wrapper 전체 **exit 0**.

```powershell
./tools/stage1_full_bleed_vulkan_qa.ps1 `
  -Resolutions @('1920x1080','2560x1600','3838x2157','3840x2160') `
  -Stages @(1) -Tag pw6_a_final `
  -QaScript res://tests/stage1_wide_boss_row_vulkan_qa.gd
```

| 실제 해상도 | boss y | tray field y | boss 가림 높이 px | 카드 겹침 px² | 구슬 프레임 겹침 px² |
| --- | ---: | ---: | ---: | ---: | ---: |
| 1920×1080 | 49 | 52.000003 | 0 | 0 | 0 |
| 2560×1600 | 49 | 52.000005 | 0 | 0 | 0 |
| 3838×2157 | 49 | 52.000001 | 0 | 0 | 0 |
| 3840×2160 | 49 | 52.000003 | 0 | 0 | 0 |

구슬 기하는 production atlas의 보스 3셀에 있는 모든 nonzero-alpha 픽셀의
합집합으로 상단 장식까지 포함한다. 투명 padding을 포함한 texture quad도
별도 기록한다. QA에서만 이미지를 검사하며 런타임 핫패스에는 넣지 않았다.
top bar board, 통화 rect 및 전체 장식 regions와 비교했다.

- wrapper: `godot/.godot/pw6_a/vulkan_final_verified.log`
- 엔진: `godot/.godot/pw2/run_19920_20260915150840486/stage1_<해상도>.log`
- 기하: `godot/.godot/pw2/captures/pw6_a_final_dalji_<해상도>_geometry.json`
- 픽셀: `godot/.godot/pw2/captures/pw6_a_final_dalji_stage1_<해상도>_<상태>.png`
- 상태: `serve`, `rally`, `wall_flash`, `victory_loot`, `route_before`, `route_after`.

네 해상도 serve 이미지를 직접 확인했다. 보스 머리/구슬 장식과 상단 HUD 사이가
분리되고, 보유 무공 2개+발동 이벤트 상태에서 좌측 스트립이 없다. 실제 renderer와
activation host 부재를 `PW6_A_VULKAN`으로 확인했다. 하이라이트 GPU viewport
생성과 넓어진 오른쪽 wall FX의 실제 밝은 픽셀 증가도 기존 QA 경로가 검증한다.

## 기존/별건 RED, 환경, 미검증

배치 A focused GREEN과 아래 추가 검사 RED를 구분한다.

- **기준선 RED 확인**: `battle_shader_pso_coverage_seal_smoke`는
  `main_menu_title_reveal.gdshader`의 소유자 목록 누락 1건으로 실패한다.
  현재 PSO 소스와 `77bd8647e` 원본 소스를 읽는 별도 fixture 모두 같은 실패.
  `pso_current_baseline.log`: wrapper exit 1, PASS=0 FAIL=2.
- **별건 RED**: `battle_boot_resource_prewarm_smoke`는 socket/tray와 staged overlay
  cursor 등 기존 13 assertion에서 실패한다. 해당 test, boot resource/warmup
  controller와 plan은 기준선과 동일함을 확인했다. 전체 기준선 실행은 아니다.
- **별건 parser RED**: 기존 `smasher_void_phantom_smoke`가
  `BossAiState.VOID_PHANTOM_REVEAL_DASH_MAX_DISTANCE` 누락으로 컴파일되지 않는다.
  test와 BossAiState는 기준선과 동일하다. 이번 행 변경의 phantom expiry/intercept는
  새 boss-row 씰에서 별도로 통과했다.
- 위 별건 로그: `baseline_gates_refreshed.log`, `baseline_unchanged_sources.json`.
  초기 실행 중 잘못 지정한 테스트명은 invocation 오류이며 baseline RED 근거에서 제외한다.
- `WritheEmberMaterial` preset 경고와 QA 종료 ObjectDB leak 경고는 남는다.
  최종 Vulkan/로드 래퍼의 serious-error 판정은 통과했다.
- sparse/LFS 환경 오류를 먼저 분리했다. 기존 203개 ` M godot/assets/**`는
  건드리지 않았다. 기존 warm cache에 맞는 누락 HEAD source/import metadata만
  준비했고 cache 복사/새 트리/완전 시딩/headless import는 하지 않았다.
  source-first loader가 필요한 원본은 HEAD LFS SHA-256 일치분만 준비했다.
  `warm_metadata_receipt.json`은 기존 파일 overwrite=0, cache copy=0을 기록한다.
  모든 assets와 `.godot` 증거는 커밋에서 제외한다.
- 전체 nightly, full warning baseline scan, 온라인 실플레이, 모바일,
  무경합 fresh-process 성능 인과 실험은 **미실행**이다.

본 후보가 모든 저장소 검증을 GREEN으로 만든다는 의미는 아니다. Batch A 관련
기능·반증·로드·경고·실제 렌더 게이트와 증거를 갖춘 검토 후보이다.

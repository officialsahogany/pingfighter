# 보고 — 허실쌍투 WIP 마무리 + EI-1 배선 (본 트리 세션)

지시문 정본: `docs/spectral_twin_wip_finish_and_ei1_handoff.md` (원문 미수정)
작업 세션: 기존 허실쌍투 Claude 세션 `bd2ab877-07ef-4069-9fd5-193a59874f78` 재개.
새 Claude 세션은 만들지 않았다. 이 세션은 아래 컷인 WIP의 원작성자가 아니며,
그 원작성 세션은 아직 확인되지 않았다. push 및 이력 재작성 없음.

## 0. 인계 판정 — 전체 완결 아님 (2026-09-05 07시)

코드 기준 커밋은 `ec68300f1ddddc05f26e536b57646b9d9f8278ed`다.
원 Claude 세션은 커밋 혼입 사고를 전진 수정한 뒤 작업 중단을 회신했다.
이 절과 사고·검증 범위 정정은 조정 담당 Codex가 해당 세션 종료 후
`git show`/잔여 diff/세션의 최종 회신을 대조해 기록했다. 런타임 파일은
Codex가 추가 편집하지 않았다.

- EI-1 배선, 투척 RNG 수정, 무관 HUD WIP 분리 및 표적 QA는 아래 범위까지 진행됐다.
- `6be490cf4`에 타 WIP가 잘못 포함됐다. `ec68300f1`이 이를 커밋 내용에서
  제거했고, 실제 파일 내용은 그대로 두어 해당 WIP를 다시 미커밋 상태로 보존했다.
  사고 커밋 자체는 이력에 남아 있다. §6 참조.
- 컷인 WIP 원작성 세션 확인·미커밋 변경 마무리, 저장 데이터가 격리된 실제 전투
  전체 경로 QA, 화염 렌더러 실제 draw RNG 정/역 검증은 미완이다.
- 지정 스모크 2종의 별도 RED도 남아 있다. 전체 GREEN 또는 최종 수락으로 해석하지 않는다.

## 1. 커밋별 정확한 파일 목록

### `4840a494c` — feat(perk-fusion): 허실쌍투 상승무공 완결 + EI-1 승인 아이콘 시트 배선
22 files, +834 −34

```
.github/workflows/godot-ci.yml
godot/tools/run_pre_push_checks.ps1
godot/assets/sprites/perks/fusion_byproducts/spectral_twin_throw_orb.png
godot/assets/sprites/perks/fusion_byproducts/spectral_twin_throw_orb.png.import
godot/assets/sprites/perks/fusion_byproducts/spectral_twin_throw_orb_sheet.png
godot/assets/sprites/perks/fusion_byproducts/spectral_twin_throw_orb_sheet.png.import
godot/scripts/characters/perk_fusion_byproduct_catalog.gd
godot/scripts/characters/perk_fusion_result_builder.gd
godot/scripts/characters/perk_fusion_spectral_twin_throw_state.gd
godot/scripts/hud/character_info_overlay_tooltip_presenter.gd
godot/scripts/hud/runtime_perk_icon_renderer.gd
godot/scripts/items/active_item_boomerang_return_handler.gd
godot/scripts/items/active_item_pending_throw_recovery.gd
godot/scripts/items/active_item_throw_boomerang.gd
godot/scripts/items/active_item_throw_controller.gd
godot/scripts/items/active_item_throw_dynamite.gd
godot/scripts/items/active_item_throw_grenade_flare.gd
godot/scripts/items/active_item_throw_molotov.gd
godot/scripts/items/active_item_throw_policy.gd
godot/scripts/items/active_item_throw_soap.gd
godot/scripts/items/active_item_throw_tear_gas.gd
godot/tests/perk_fusion_spectral_twin_throw_smoke.gd
```

### `2b5365249` — fix(hud): 활주구슬 분할선 애니와 회복 플라즈마 연출 은퇴
2 files, +8 −14. 허실쌍투와 코드·데이터 접점이 없어 분리했다.

```
godot/scripts/effects/battle_feedback_state.gd
godot/scripts/hud/pillar_dash_orb_renderer.gd
```

### `f9c105a8d` — test(perk-fusion): 허실쌍투 아이콘 Vulkan 시각 QA 하니스
2 files, +78 −9

```
godot/tests/perk_fusion_byproduct_icon_visual_qa.gd
godot/tools/run_perk_fusion_byproduct_icon_visual_qa.ps1
```

### `3dce5a75b` — feat(perk-fusion): 허상 난수 격리를 생명주기·파생 payload 까지 확장
9 files

```
docs/spectral_twin_wip_finish_and_ei1_report.md
godot/scripts/items/active_item_throw_boomerang.gd
godot/scripts/items/active_item_throw_molotov.gd
godot/scripts/items/active_item_throw_policy.gd
godot/scripts/items/active_item_throw_soap.gd
godot/scripts/items/active_item_throw_tear_gas.gd
godot/tests/perk_fusion_spectral_twin_throw_smoke.gd
godot/tests/spectral_twin_throw_live_visual_qa.gd
godot/tools/run_spectral_twin_throw_live_visual_qa.ps1
```

### `6be490cf4` — 충격·폭발·표시 계층 + 정리 계약 (타 WIP 혼입 발생)

8 files, +334 −74. 이 커밋 단독을 올바른 범위의 후보로 취급하지 않는다.

```
docs/spectral_twin_wip_finish_and_ei1_report.md
godot/scripts/items/active_item_throw_banana.gd
godot/scripts/items/active_item_throw_controller.gd
godot/scripts/items/active_item_throw_dynamite.gd
godot/scripts/items/active_item_throw_molotov_renderer.gd
godot/scripts/items/active_item_throw_reset.gd
godot/scripts/items/active_item_throw_soap.gd
godot/tests/perk_fusion_spectral_twin_throw_smoke.gd
```

### `ec68300f1` — 혼입분 전진 수정, 원 WIP를 미커밋 상태로 보존

2 files, +6 −22. 이력 재작성과 워크트리 파일 덮어쓰기 없이 수정했다.

```
godot/scripts/items/active_item_throw_dynamite.gd
godot/scripts/items/active_item_throw_molotov_renderer.gd
```

### 전체 SHA

```
4840a494c3e341885390715a80c18f5615d6abda
2b536524985973db3e5ecfe36529c997aeecfba7
f9c105a8dbf8fb3e8c0fa3d97d0964d0718a9e56
3dce5a75bf781db0167ce6956d283cdb2917365b
6be490cf408795ab58c2a5f2c2f15cea1b7faf62
ec68300f1ddddc05f26e536b57646b9d9f8278ed
```

## 2. EI-1 아이콘

- 승인 후보: `docs/art_candidates/backlog_ei_missing_assets/ei1_spectral_twin_throw/candidate/spectral_twin_throw_orb_sheet_imagegen_c01_1024x128.png`
  (브랜치 `codex/backlog-ei-missing-assets-20260904`, blob `7a9e295b71f75e0e3135b192e75ce2ca9a34ca17`)
- 승격 경로: `godot/assets/sprites/perks/fusion_byproducts/spectral_twin_throw_orb_sheet.png`
- **시트 SHA256 `6ba5524aab34f0e9c7d78c54faa686e802798f2b61797913f70ac65a0054121d`** (1024×128, 244,081 B)
- 정적 오브 SHA256 `934c4e8f397813092de63a4ea1d6c93df269f531579ae71bd56d7a1ea31109f2` (64×64)
- 배선은 양쪽: `PERK_SHEET_PATHS`(runtime_perk_icon_renderer.gd:179) + `PERK_SHEET_FRAME_INTERVAL_MSEC`(:207, 250.0)
- 격자는 이미지 치수 추정이 아니라 승인 계약을 상수로 선언: `EI1_SHEET_COLS=8 / ROWS=1 / FRAMES=8 / FRAME_SIZE=128`
- 재임포트: 에디터 열린 채 파일 교체 → 포커스 재임포트 폴링(약 198초). headless `--import` 미실행.
  uid `uid://dfhogj6tvkwh8`, ctex/md5 생성 확인.

## 3. 정 / 역 씰

명령: `godot/tools/run_smoke_tests.ps1 -Tests res://tests/perk_fusion_spectral_twin_throw_smoke.gd`

| 씰 | 정방향 | 역방향 |
|---|---|---|
| 아이콘 집합차 0 | `PASS=1 FAIL=0` | 시트 등재 제거 → `every rare byproduct needs an animated sheet path (missing=["spectral_twin_throw"])`, `PASS=0 FAIL=1` |
| 스폰 권위 RNG 0드로우 | 8종 전부 `clone=0` | 부메랑 1개 사이트 전역 randf 복귀 → `clone=1`, `proc=24` RED |
| 클론 RNG 결정성 | 같은 롤·pending → 같은 시드/표본, 다른 롤 → 다른 스트림 | `clone_randf_range({}, 1.0, 1.0) == 1.0` 원본 폴백 |
| 부메랑 생명주기 | `update_boomerangs` outgoing/returning/충돌파괴 3구간 spectral=0 | 동일 구간 real=14 / 11 / 421 (반증 내장) |
| 파생 payload | tear_gas·molotov·soap spectral=0 | real=967 / 104 / 3 (반증 내장) |
| 충격·폭발 경로 | 바나나 슬립·폭렬화통 폭발·비누 파열+포말 spectral=0 | real=1 / 672 / 455 (반증 내장) |
| 경로 도달 | 슬립 타이머 무장, 폭발 1개+파티클, 파열 입자·포말 append 단언 | 미도달 시 0드로우가 공허 통과하지 못하게 함 |
| 계측기 | `randf()` 2회 → 정확히 2 | — |

실측 로그(스모크가 매 실행 출력):

```
rng draws: banana base=0 idle=1 proc=1 clone=0
rng draws: boomerang base=22 idle=23 proc=23 clone=0
rng draws: dynamite/flare/grenade/molotov/tear_gas base=3 idle=4 proc=4 clone=0
rng draws: soap base=4 idle=5 proc=5 clone=0
lifecycle: outgoing+trail spectral=0 real=14
lifecycle: returning+trail spectral=0 real=11
lifecycle: collision-break spectral=0 real=421
derived: tear_gas spectral=0 real=967
derived: molotov spectral=0 real=104
derived: soap  spectral=0 real=3
impact:  spectral=true  banana=0 dynamite=0 soap=0
impact:  spectral=false banana=1 dynamite=672 soap=455
```

충격 씰이 실제 결함 하나를 잡았다. dynamite 투사체 dict 에 클론 키를 넣지 않아
`placed → explosion` 사슬이 끊겨 있었고(672/672), 키를 이으니 0 이 됐다.

부메랑은 수정 전 `clone=22`, tear_gas 파생은 중간 단계에서 `288` 이었다.

## 4. 게이트 (작업 중 확보한 결과, 최종 수락 아님)

아래는 원 세션의 실행 기록이다. 11종·컷인 3종·10파일 경고 검사는 서로 다른
시점의 결과이며, 마지막 렌더러 변경 뒤 전 항목을 같은 스냅샷에서 재수행한
증거는 아니다. 일부 PowerShell 호출은 `LASTEXITCODE`가 비어 있어 정상 반환과
종료선으로 판독했으므로, 아래 exit 0을 모든 항목의 독립 네이티브 종료코드
실측으로 확대 해석하지 않는다. 수정 커밋 이후에는 diff/blob 보존 검사를 했고,
깨끗한 커밋 트리만의 전체 재검증은 수행하지 않았다.

| 게이트 | 종료선 | exit |
|---|---|---|
| 집중 스모크 | `All Godot smoke tests passed.` (`PASS=1 FAIL=0`) | 0 |
| 인접 스모크 11종 | `Smoke summary: PASS=11 FAIL=0 TOTAL=11` | 0 |
| 컷인 소유자 3종 | `Smoke summary: PASS=3 FAIL=0 TOTAL=3` | 0 |
| 경고 스캔(10 스크립트) | `Godot warning scan passed with no GDScript warnings.` | 0 |
| 헤드리스 로드 | `Godot headless load check passed.` | 0 |
| 하네스 검증 | `agent harness verification: ok` | 0 |
| `git diff --check` | 출력 없음(줄바꿈 경고만) | 0 |

## 5. 캡처와 검증 범위

| 캡처 | 경로 | 범위 |
|---|---|---|
| 허실쌍투 실발동 | `godot/.tmp/spectral_twin_throw_live_qa.png` | **획득→발동→2발→아이콘.** 실 `RuntimePerkState.commit_perk_fusion` 으로 미보유→보유 전이(`owned_before=false committed=true owned_after=true`), 프로덕션 `_release_pending_throw`, 프로덕션 `ActiveItemThrowRenderer.draw`, 프로덕션 아이콘 렌더러 64/24px. 4종 각 2발이 픽셀로 분리 확인. **전체 게임플레이 세션 캡처는 아니다(표적 캡처).** |
| 컷인 시트 진단 | `godot/.tmp/spectral_twin_throw_cutin_qa.png` | **자산 프리뷰에 한정.** 4096×4096 16셀이 Vulkan 에서 렌더됨을 보이는 진단이며, 프리웜·발동 경로를 타지 않는다. 컷인 발동 증명이 아니다. |
| 컷인 발동(정본) | `godot/.tmp/smasher_binghon_bigeok_cutin_v2_channel_qa.png` / `..._release_qa.png` / `..._hold_qa.png` | 기존 프로덕션 하니스 `tools/run_smasher_ghost_shot_cutin_visual_qa.ps1` (prewarm → 발동 → `is_cutin_active` → overlay.draw). `Binghon Bigeok cut-in Vulkan visual QA passed.` exit 0 |
| 아이콘 전수 | `godot/.tmp/perk_fusion_byproduct_orb_collection_qa.png` 외 2 | 22종 오브 전수 + 리빌 + 툴팁 |

환경: Vulkan 1.4.325, NVIDIA RTX 5070, `headless: false`, refresh 144Hz.
모든 캡처는 이미지로 직접 열어 확인했다.

## 6. 기존 착지분 보존 증거

- `23a978626`(활주구슬 EI-2 rev1) · `5d55a44f9`(R6 셰이크) 모두 HEAD 조상.
- 두 커밋이 `battle_feedback_state.gd` · `pillar_dash_orb_renderer.gd` 에 추가한 줄이
  현재 파일에 **전부 생존**(누락 0). 되돌림 없음.
- 작업 중 HEAD 가 `e23b152d3` → `9311c8ca1` 로 이동했으나 신규 커밋은 내 파일과 교차하지 않았다.
- `active_item_throw_grenade_flare.gd` · `active_item_throw_dynamite.gd` 는 타 세션의
  explosion-style WIP 가 섞여 있어 `hash-object` + `update-index --cacheinfo` 로
  HEAD+본 작업 헝크만 스테이징했다. 다만 마지막 커밋 단계에서 아래 사고가
  있었으므로, 모든 커밋에서 타 WIP가 제외됐다는 주장은 틀리다.

### 부분 스테이징 무효화 사고와 복구

`6be490cf4`의 `git commit --only <paths>`가 준비된 인덱스 블롭 대신 워크트리
파일 전체를 커밋했다. dynamite의 `DynamiteRenderer`, `POKRYEOL_*`,
`explosion_style`, secondary-wave/주 충격파 속도와 molotov renderer의
`render_time_seconds` 2헝크가 혼입됐다.

원 세션은 중단 요청을 받기 전에 `ec68300f1` 전진 수정 커밋을 만들었다.
조정 담당 Codex가 두 커밋의 합산 diff를 확인해 본 작업 RNG 변경은 유지되고
위 타 WIP는 커밋 내용에서 빠졌음을 확인했다. 해당 파일의 실제 내용은
삭제하지 않았으므로, 타 WIP는 다시 워크트리 diff로 남아 있다.

수정 후 HEAD의 정확한 블롭:

```
godot/scripts/items/active_item_throw_dynamite.gd
  e90f271d113842bb319afd5d2b72935739b3dfd8
godot/scripts/items/active_item_throw_molotov_renderer.gd
  46b277e53bcb774a0158ca9306b8cb28d019bc94
```

amend/rebase/reset은 하지 않았다. 원 세션의 마지막 확인과 Codex 확인 시
공유 인덱스는 비어 있었다. 이 기록은 이후 다른 세션의 상태 변경을 보증하지 않는다.

## 7. 지정 테스트 판독 (읽기 전용, 편집하지 않음)

| 테스트 | 결과 | 소유·관련성 |
|---|---|---|
| `tower_ascent_route_serve_smoke` | 자체 단언은 `ok`, 래퍼는 티어다운 RID/리소스 누수로 RED | 파일 자체가 타 세션 더티(+39 −1). 마지막 커밋 `f6c5843da` 가 "선재 RED 4종 수리 · chosik 픽스처 누수" 로 같은 누수 계열을 수리 중. 내 3커밋은 이 파일·대상 0건 접촉 |
| `lingpet_one_guardian_roster_smoke` | RED 3건(guardian 툴팁 이름, overflow choice host 프리웜, overflow 스킬 아이콘) | 파일 더티(+2 −2), lingpet 프로덕션 12+ 파일이 타 세션 더티. 실패는 lingpet 도메인 소스 씰 |

두 스모크 모두 내 변경 심볼(`spectral_twin_throw` / `ActiveItemThrowPolicy` /
`RuntimePerkIconRenderer` / `perk_fusion`) 참조가 **0건**이고, 내 커밋들은 이
파일과 그 대상 도메인을 접촉하지 않았다. 다만 참조 0건만으로 인과를 완전히
배제할 수는 없으므로 **"본 변경이 원인으로 확인되지 않은 별도 RED"** 로 분류한다.
편집하지 않았다.

## 8. 완료 범위와 남은 것

### 완료 — 투척 8종 게임플레이 계층 권위 RNG 격리

`scripts/items/active_item_throw_*.gd` 7개 모듈(grenade_flare, tear_gas, dynamite,
molotov, boomerang, banana, soap)의 **게임플레이 계층 전역 RNG 잔여 = 0**.
스폰·생명주기·파생 payload·충격/폭발까지 클론 전용 난수원으로 연결됐고,
각 구간마다 spectral=0 단언 + 실체 드로우>0 반증 + 경로 도달 단언을 갖췄다.

정리 계약도 함께 넣었다. `soap_slip_clone_rng` 는 `active_item_throw_reset.gd`
의 `reset()` 과 미끄러짐 만료 시 null 로 끊는다(리셋 스모크 2종 GREEN).

### 표시 계층 수정됨 — 실제 draw 검증은 미완

`active_item_throw_molotov_renderer.gd::_draw_molotov_flame` 의 스파크 난수를
렌더러 인스턴스가 소유한 `_spark_rng`(고정 시드 `MOLOTOV_SPARK_RNG_SEED`, draw
안에서 `new`/`randomize` 없음)로 옮겼다. 씰은 소스 계약 3건(신규 경로 존재,
전역 폴백 부재, 결정론 시드), 인스턴스 소유, 독립 표본 추출을 검사한다.
연속 표본이 다르다는 사실은 `_draw_molotov_flame`의 실제 호출이나 스파크
그리기 도달 증명이 아니다. 실제 draw 전후 전역/클론 RNG 불변 및 전역 호출
복귀 RED, 해당 화염 화면의 검증은 아직 수행하지 않았다.

### 남은 것

**전체 게임플레이 세션 캡처 미수행 — 구체적 차단 사유.** `main.tscn` 진입
템플릿을 그대로 쓰면 실제 세이브가 바뀐다.
`scripts/core/battle_scene_selection_startup_lifecycle.gd:53-75` 의
`apply_selection_state` 가 `reset_plaza_progress_if_new_game(...)` 를 부르고,
Node owner 인 경우 `:105-110` 이 `PlazaSaveStore.SAVE_PATH` 를 써서
`reset_gold_and_ap_for_new_playthrough()` 를 실행한다. 추가로
`scripts/core/battle_scene_update_callbacks.gd:165-189` 의 lingpet update 는
`should_save` 가 true 면 canonical `save_runtime` 을 호출한다.
사용자의 게임이 동시에 실행 중이라 세이브 복사·복원도 충돌을 만든다.
QA 전용 저장 경로를 주입할 수 있는 seam(선택-스타트업 owner 서브클래스의
`_default_plaza_save_path` override + `lingpet_save_store.set_save_path`)이
확인되기 전에는 실행하지 않는 것이 맞다고 판단해 **실행하지 않았다.**
§5 의 표적 캡처는 이 경로를 타지 않는다.

**컷인 WIP 소유자 미확정.** 지시문이 나열한 컷인 파일들(`skill_cutin_overlay_host.gd`
+281, `skill_cutin_standard_renderer.gd` +379 등)은 여전히 큰 더티 상태다. 본
세션이 만든 변경이 아니어서 스테이징하지 않았고, **검증만 완료(소유자 스모크
3/3 GREEN, 프로덕션 컷인 캡처 통과)했을 뿐 미커밋 WIP 가 잔존하며 소유자 확인이
필요**하다.

**컷인 프리웜과 허실쌍투는 별개 계통이다.** 컷인 증거(§5)는 기존 프로덕션
하니스 결과이며, 허실쌍투 발동이 컷인을 띄우는 것은 아니다.

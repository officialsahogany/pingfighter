# 근두운비행 NR-FX-1 구현 보고 — 잔상을 캐릭터 분신이 아니라 뭉게구름 궤적으로 (2026-09-14)

지시문: `docs/smasher_nimbus_ride_playtest1_directives_2026_09_14.md` §NR-FX-1 (커밋 `eb8def137`).
기준: 본 트리 최신 HEAD `eb8def137` 재스냅샷. 격리 브랜치 `claude/smasher-nimbus-cloud-trail-20260914`,
게이트 트리 `C:/codex_gate_trees/frame_cost_p1_20260911` 재사용(잠금 없음·status 0·LFS 실물 0 포인터,
`read-tree -m -u 5b8fedbcd eb8def137` + `symbolic-ref` 로 브랜치 전환). 본 트리 편집 없음. 착지는 관제탑.

작업 중 본 트리 HEAD 가 `249122f56` 로 전진했다(NR-2 `4dff48f48` 포함). 후보 브랜치에 그 HEAD 를 병합해
(`16807b27c`, 충돌 = 윈도우 QA 래퍼의 Rev1/Speed/Fx1 경로 공존으로 해소, fx1 캡처를 10/11 로 재번호) 병합 트리에서
게이트를 다시 돌렸다. 후보 tip 은 이 보고서를 담은 후속 커밋이다.

## 1. 바뀐 것 (보이는 것만)

| 파일 | 내용 |
| --- | --- |
| `godot/scripts/stages/stage1/stage1_player_actor_renderer.gd` | `_draw_afterimage_trail_layers`(신규 단일 진입점: 소비 연기 → `_draw_nimbus_cloud_trail` → `_draw_warp_gate_afterimages`). `_draw_warp_gate_afterimages` 는 `source == "nimbus_ride"` 샘플을 `continue` 하고, 전부 근두운이면 현재 포즈 resolve 도 건너뛴다(`_has_character_afterimage_sample`). 근두운 전용 `profile_scale`·흰 tint 분기 제거(건곤환문 식은 그대로). 프리웜 step 11 `prewarm_nimbus_cloud_texture()` 로 `SmasherWheelCloudFxHost._get_cloud_texture()` 를 정적 캐시. 지터 `compute_nimbus_trail_jitter`(정수 믹싱, RNG 미사용). 퍼프는 미리 회전한 4점 `draw_primitive`(버퍼 재사용, draw 경로 무할당). |
| `godot/scripts/characters/smasher_wheel_cloud_fx_host.gd` | `_get_cloud_texture()` load 분기 카운터 `_cloud_texture_load_count` + `get_cloud_texture_load_count_for_tests()` (씰 레그 5 관측용, 동작 무변). |
| `godot/tests/smasher_nimbus_cloud_trail_render_smoke.gd` (+`.uid`) | 신규 씰 5레그 + 실 캔버스 관통 레그. |
| `godot/tests/smasher_nimbus_ride_windowed_qa.gd`, `godot/tools/run_nimbus_ride_windowed_qa.ps1` | `--nimbus-fx1` / `-Fx1` 레그: 실창 2장 + 부트 캐시·비행 중 load 0 값 확인. |
| `.github/workflows/godot-ci.yml`, `godot/tools/run_pre_push_checks.ps1` | `smasher_nimbus_cloud_trail_render_smoke.gd` 락스텝 등재(`smasher_nimbus_ride_smoke.gd` 다음 줄). |

무변: `smasher_warp_gate_afterimage_state.gd`, `smasher_nimbus_ride_state.gd`, 발밑 구름 host
`smasher_nimbus_cloud_host.gd`, 소비 연기 `_draw_afterimage_smoke`, 판정·샘플링·소비·기력.

### 퍼프 수식

- 샘플당 3장: 중앙(폭 = `paddle_size.x × width_scale(0.6) × 0.75` ≈ 69.75px), 좌우 ±`paddle_w × 0.18` 에 중앙 폭 × 0.58.
  높이는 텍스처 종횡비 유지.
- 구동값 = 샘플 `alpha`(state 가 0.56 → 0 으로 감쇠, pow 1.35·window_fade 포함): `fade = 1 - alpha/0.56`.
  폭 × `lerp(1.0, 0.86, fade)`, 상승 `lerp(4, 8, u) × fade` px, 퍼프 알파 `min(alpha × 1.3, 0.75)`.
- tint `Color(0.90, 0.96, 1.0)`, MIX(캔버스 material 무변, ADD 없음), 선 없음, `player_sprite_modulate` 미적용.
- 지터: `(id, puff, salt)` 정수 믹싱으로 ±3px·±8° 결정적. 전역/게임플레이 RNG 무전진.
- 지시문 시그니처의 `visual_msec` 는 `_draw_nimbus_cloud_trail` 에서 받지 않는다(페이드·수축·상승 모두 샘플
  alpha 로 구동해 state 시계와 어긋나지 않게 함). 레이어 진입점 `_draw_afterimage_trail_layers` 가 소비 연기용으로 받는다.

### 설계 메모 — canvas 파라미터 타입

`_draw_warp_gate_afterimages`·`_draw_warp_gate_afterimage_region`·`_draw_nimbus_cloud_trail`·`_draw_nimbus_cloud_puff`
의 `canvas` 는 `CanvasItem` 이 아니라 `Object` 로 받는다. GDScript 는 타입이 `CanvasItem` 인 변수의
`draw_*` 호출을 네이티브 MethodBind 로 직접 묶어 기록형 fake 의 스크립트 오버라이드가 호출되지 않는다
(첫 실행에서 "Drawing is only allowed inside _draw" 로 실증). `tower_ascent_map_overlay_renderer` 가
같은 이유로 `canvas: Object` 를 쓰며 그 씰이 이를 텍스트로 봉인하고 있다. 실 CanvasItem 은 동적 디스패치로
그대로 네이티브를 탄다(씰 레그 6 이 `_draw` 안에서 실 캔버스 관통, 엔진 ERROR 0).

## 2. 씰 `tests/smasher_nimbus_cloud_trail_render_smoke.gd`

| 레그 | 관측 |
| --- | --- |
| 00 | 렌더러 `prewarm_runtime_assets()`(step 11 포함) 뒤 정적 캐시 non-null·호스트와 동일 인스턴스·load 카운터 +1 |
| 01 | 근두운 샘플 4 → 구름 `draw_primitive` 12(=4×3), 캐릭터 region blit 0, `resolve_current_sprite` 0회, 선/transform/circle 0, material null, tint (0.90,0.96,1.0) — `player_sprite_modulate` 빨강 주입에도 불변, UV 전면 |
| 02 | 같은 샘플 `source="warp_gate"` → 캐릭터 region blit 4, 구름 0, resolve 1회. 혼합(근두운 2 + 건곤환문 2) → 구름 6·캐릭터 2 |
| 03 | alpha 0.56→0.05 스윕(같은 id): 중앙 폭 강단조 감소(0.56 에서 69.75), 알파 강단조 감소(0.56 에서 0.728), 상한 0.75(alpha 0.9 → 정확히 0.75), 중심 y 단조 상승·총 상승 3.5~8px, 좌우 퍼프 더 작고 ±27.9px(±3 지터) |
| 04 | `seed()` 차분: 두 번 그려도 `randi()` 동일, 같은 id 두 패스 기하·색 동일, id/puff 별 상이, id 0..299 × 3 범위 ±3px·±8°·rise 0..1, 캔버스 중심·회전 == 정적 헬퍼 값 |
| 05 | 60 프레임 드로우 동안 load 카운터 불변·캐시 인스턴스 동일·60번째도 12 blit; `reset_textures_for_test` 뒤 cold load 로 카운터 +1(살아있음); 캐시 비운 채 draw → load 0·blit 0(드로우 경로 load 금지) |
| 06 | 트리 안 Node2D `_draw` 에서 실 CanvasItem 관통(혼합 샘플 + 소비 연기 puff) — 러너의 ERROR 승격 0 |

반증(격리 트리, 래퍼 실행·바이트 복원 해시 일치):

| 토글 | 결과 |
| --- | --- |
| (a) 캐릭터 잔상 루프의 근두운 필터 제거(조기 return + `continue`) | RED failures=5 — `NR-FX1-01 ... must not blit the character sprite (got 4)` 외 |
| (a2) `continue` 만 제거(조기 return 유지) | RED failures=1 — `NR-FX1-02 mixed trail keeps each source on its own drawer` |
| (b) 지터 x 를 `randf()` 로 | RED failures=15 — `must not advance the global RNG`, 동일 id 기하 불일치 12, 헬퍼 순수성, 캔버스-헬퍼 일치 |

## 3. 게이트 (격리 트리, 표준 래퍼, `-AllowDuringPlay`, BelowNormal, 고유 로그)

원본 로그 `D:/tmp/nimbus_fx1_20260914/`(1차)·`.../merged/`(2차). 발췌·해시는 `docs/qa/smasher_nimbus_ride_20260914/fx1_evidence.md`.
1차 GREEN 로그 4개는 내 잘못된 재실행 스크립트에 덮여 원본이 사라졌다(증거 문서의 보존 고지 참조) — 착지 판정용
GREEN 증거는 2차(병합 트리) 로그다. RED 반증 로그 3개는 1차 원본 그대로다.

| 게이트 | 결과 |
| --- | --- |
| `run_smoke_tests.ps1 -Tests`(신규 씰·`smasher_nimbus_ride_smoke`·`warp_gate_afterimage_smoke`) | 1차·2차(병합) 모두 `Smoke summary: PASS=3 FAIL=0 TOTAL=3`, `All Godot smoke tests passed.` |
| 접촉 파일 warning scan `-Paths`(렌더러·구름 host·신규 씰·윈도우 QA) | `Godot warning scan passed with no GDScript warnings.` |
| `run_headless_load_check.ps1` | 1차·2차 모두 `Godot headless load check passed.` (graceful shutdown, exit 0) |
| `run_nimbus_ride_windowed_qa.ps1 -Fx1`(Vulkan 760x750, content_scale DISABLED) | 1차·2차 모두 `NR-QA wrapper passed: exit=0 marker='smasher_nimbus_ride_windowed_qa: ok captures=2 fx1'`; 2차 값: `boot cloud_texture_cached=true load_count=1`, 비행 40틱(+80% 속도, 왼쪽 벽 도달)·반사 뒤 `load_count_before=1 after=1`, 반사 `source=nimbus_ride vy=-12.88 samples=0 smoke=5` |
| `git diff --cached --check` | 통과(첫 후보·병합·후속 커밋 모두 출력 0) |
| `verify_focused_smoke_inventory.ps1 -Treeish HEAD` | `Focused smoke inventory: ok tests=531 missing=5 allowed=5 new=0 stale=0`(프로브 커밋 83225fb08, 기존 allowed 5건은 본건과 무관) |

`warp_gate_afterimage_visual_qa` 는 저장소에 없다(지시문 "있으면").

## 4. 실창 캡처

`docs/qa/smasher_nimbus_ride_20260914/10_fx1_cloud_trail_moving.png`, `11_fx1_reflection_smoke.png`(2차, +80% 속도 포함).
10: 좌향 비행으로 왼쪽 벽에 닿은 직후 오른쪽으로 구름 퍼프 4샘플 꼬리, 뒤로 갈수록 옅고 작음, 캐릭터 실루엣·발밑 구름 분신 0.
11: 반사 직후 궤적 소비(샘플 0), 흰 소비 연기 5퍼프만 남음. 눈으로 확인: 궤적에 캐릭터 실루엣 없음.

## 5. 착지 주의

- 본 트리 `stage1_player_actor_renderer.gd` 는 미커밋 WIP(+321/-64, 젖음 호스트 등)로 더티하고
  `.github/workflows/godot-ci.yml`·`run_pre_push_checks.ps1` 도 더티다. 후보는 HEAD `eb8def137` 블롭 기준이므로
  관제탑 3-way 는 그 WIP 와 별개로 처리해야 한다(후보 헝크: 상수 블록·프리웜 step 11·`draw()` 의 3줄 → 1줄
  치환·`_draw_warp_gate_afterimages` 필터·말미 신규 함수군).
- NR-2(`4dff48f48`)는 본 트리에 이미 착지됐고 후보 브랜치에 병합돼 있다. 겹친 파일은 윈도우 QA 스크립트·래퍼뿐이며
  병합 커밋 `16807b27c` 에서 Speed/Fx1 경로가 공존하도록 해소했다.
- 게이트 트리 임포트 캐시는 mi_e 트리(NR-1 실창 QA 통과)의 파일 목록 3,590개를 본 트리 캐시에서 골라 복사해
  씨딩했다(6.1GB, 영수증 `godot/.godot/nimbus_fx1_cache_seed_receipt.json`, 미추적). 정션은 분류기 차단.

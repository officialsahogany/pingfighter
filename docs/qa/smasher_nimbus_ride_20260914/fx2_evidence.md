# NR-FX-2 rev1 실행 증거 (도약 연출, 2026-09-14)

원본은 `D:/tmp/nimbus_fx2_20260914/final/`(최종 체인), `.../gates/`·`.../gates2/`(중간), `.../baseline/`(기준선 RED 증명)
에 보존했다. 게이트 트리 `C:/codex_gate_trees/frame_cost_p1_20260911`(브랜치
`claude/smasher-nimbus-launch-fx-20260914`, 기준 `cf6275740`), 표준 래퍼, `-AllowDuringPlay`, BelowNormal, 고유 로그.
`final/tree_state.txt`: `HEAD=cf6275740… status_lines=24`(후보 워킹 변경만). 아래는 원본 SHA-256 과 값/terminal 발췌.

## GREEN 씰 6종

`final/green_seals.log`, wrapper exit 0, SHA-256 `100d7cdc4186497c5a628c37808f92826ca2dd8459f4a8bf8e654326aa254234`.

```text
smasher_nimbus_launch_fx_smoke: ok
smasher_nimbus_ride_smoke: ok failures=0
smasher_nimbus_cloud_trail_render_smoke: ok
smasher_wheel_cloud_fx_smoke: ok
loading_i_budget_tripwire_smoke: ok failures=0
warp_gate_afterimage_smoke: ok
Smoke summary: PASS=6 FAIL=0 TOTAL=6
All Godot smoke tests passed.
```

`loading_i_budget_tripwire_smoke` 실측: `LOADING_I_BUDGET scripts=358 audio=225 textures=61 synthetic_frames=4`
(상한 358 / 225 / 61). `smasher_wheel_cloud_fx_smoke.gd` 는 본 트리 미추적 원본(SHA-256
`dc78dbddc3f645ebf0ffc64a009e594309a3876e68b02389f35799bcfef7b7c3`)을 그대로 복사해 실행했고 커밋하지 않았다.

## 부트/PSO 프리웜 씰 3종 — 기준선 RED (별건)

후보: `final/boot_pso_seals_baseline_red.log`, SHA-256 `238b750e91bee7d2809198058c7978786573855b994243340cc72061f47c0d99`.
기준선(후보 4 핵심 파일 `battle_boot_resource_prewarm_controller.gd`·`battle_boot_warmup_plan.gd`·
`gameplay_actor_module_catalog.gd`·`stage1_player_actor_renderer.gd` 를 HEAD 블롭으로 바꾸고 실행, 뒤에 해시로 복원):
`baseline/baseline_seals.log`, SHA-256 `1d3d353f8c1dc79d54bcf304f418b30641438229dc61360a2637f14d49069dc9`
(`baseline/hashes_before.txt`·`hashes_after.txt` 4 파일 해시 동일).

두 실행의 오류 집합이 같다(8건, 후보 고유 0):

```text
==> res://tests/battle_boot_resource_prewarm_smoke.gd
ERROR: runtime perk overlay prewarm must expose the approved current-owned stamp stage
ERROR: runtime perk overlay prewarm must expose the shared six-state button stage
ERROR: shared button staged prewarm must hold the parent cursor while its child yields
ERROR: shared button staged prewarm must advance exactly once without using monolithic prewarm
ERROR: runtime perk overlay prewarm must expose its constantized completion boundary
ERROR: runtime perk overlay prewarm should complete after its final staged step
ERROR: runtime perk overlay prewarm should retain completion after resetting its cursor
ERROR: a later parent-stage yield must not restart the runtime perk overlay
==> res://tests/battle_pso_prewarmer_smoke.gd
ERROR: every res://shaders/*.gdshader file must declare its real prewarm owner in SHADER_PSO_COVERAGE
==> res://tests/battle_shader_pso_coverage_seal_smoke.gd
ERROR: every res://shaders/**/*.gdshader file must declare its real prewarm owner (unowned=["res://shaders/main_menu_title_reveal.gdshader"] ...
Smoke summary: PASS=0 FAIL=3 TOTAL=3
```

1차 체인(`gates/green_seals.log`, SHA-256 `ba2b6c67521987e53dffb302eef088368f25307787e1d664951da1d4867059d1`)에서는
후보 고유 오류 1건 `boot warmup step 17 should not hold the loading screen indefinitely` 가 더 있었다: step 17
(스테이지 런타임 프리웜)이 가짜 레지스트리에서 계획 모듈당 1프레임을 쓰는데 NR-3 뒤 정확히 80(상한 80)이었고 계획
모듈 +1 로 81 이 됐다(프로브 실측 `max_same_frames_by_step={… 17: 81} total_frames=208`). 상한을 88 로 올린 뒤
(`gates2/boot_pso_seals.log`, SHA-256 `8cd3b6557b2903c9db733c2783b1a07b2ac1c7d8e0093fecacd8cd161d64e881`) 오류 집합이
기준선과 동일해졌다.

## RED (a) 버스트 시리얼 가드 제거

`final/red_a_serial_guard_removed.log`, wrapper exit 1, SHA-256 `bf3867fbd225aa31270e6225fb71eab32fb8fee84b1140073420fc82b3295d3a`.

```text
ERROR: NR-FX2-02 re-syncing a fired LAUNCH frame must not restart the burst again
ERROR: NR-FX2-02 exactly one burst restart per LAUNCH (got 41)
ERROR: NR-FX2-02 the whole LAUNCH incl. its settle frames keeps the single burst
ERROR: NR-FX2-02 a new LAUNCH bursts exactly once more
ERROR: NR-FX2-03 the LAUNCH after force_land bursts again exactly once
smasher_nimbus_launch_fx_smoke: FAIL failures=5
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

## RED (b) 흡입 앵커의 바닥 되돌림(`+ offset_y`) 제거

`final/red_b_floor_rebase_removed.log`, wrapper exit 1, SHA-256 `bb6e7729784c99b921fdd8721ee4d253dfc6c2f5c8bdb9e4d4d977051aa6ca15`.

```text
ERROR: NR-FX2-01 intake anchor stays floor-based (t=0.042 y=720.82 expected 740.00)
ERROR: NR-FX2-01 anchor is the floor before 0.25 (t=0.042)
… (0.25 전 모든 프레임 × 2, 합류 구간 포함)
smasher_nimbus_launch_fx_smoke: FAIL failures=67
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

## RED (c) `set_active(false)` 의 emitting 정지 제거

`final/red_c_force_land_stop_removed.log`, wrapper exit 1, SHA-256 `1a7fba920f8c7979572ee6105fd441669f8ffe077a5d2431ddd4d8f61d92322a`.

```text
ERROR: NR-FX2-03 force_land stops the intake emitter
ERROR: NR-FX2-03 force_land during the burst stops the burst and hides the host
ERROR: NR-FX2-03 boundary teardown hides, disables and stops the host
ERROR: NR-FX2-03 renderer clear_transient_canvas_items tears the launch FX down
smasher_nimbus_launch_fx_smoke: FAIL failures=4
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

반증 뒤 바이트 복원: `final/restore_hash.txt`(SHA-256 `d6adb62669105339ee123a49e84c615f2632f8975221b484c71a4f0827b48224`)
— `host=FEE65D12…5DC4F backup=FEE65D12…5DC4F` 동일.

## 접촉 파일 warning scan

`final/warning_scan.log`, exit 0, SHA-256 `328b23fdc28a8443e0fb00de82e1155073393c111b254a274489e933769086cc`.
`-Paths` 11 파일(host·presentation·렌더러·카탈로그·부트 계획·프리웜 컨트롤러·신규 씰·nimbus_ride 씰·예산 씰·
윈도우 QA·boot prewarm 씰).

```text
Godot warning scan passed with no GDScript warnings.
```

## headless load

`final/headless_load.log`, exit 0, SHA-256 `017c9b56a7883b47d50bb27864ebd779910085608570b600d665d5df448096a4`.

```text
Godot headless load check passed.
```

## 실창 fx2 (Vulkan, 760x750, content_scale DISABLED)

`final/windowed_fx2.log` SHA-256 `dbf8023bb75f46038b564bbaad27c22449a47841868b43d6ebc1a96169e2d5d5`,
엔진 로그 `final/windowed_fx2_engine.log` SHA-256 `052b6fa7c5fe3b5830fca4d8012a23579ad5a6bd5dc11d3ed929f678119591a4`.

```text
NR-FX2 boot host=SmasherNimbusLaunchFxHost built=true clip_ok=true interp_off=true intake=16 burst=28 material_build_count=2 visible=false
NR-FX2 14_fx2_intake_0150ms ticks=9 real_since_launch=125ms real_since_burst=-1ms launch_t=0.208 offset=80.6 host_visible=true intake_emitting=true burst_emitting=false burst_restarts=0 anchor_y=750.0 intake_anchor=(177.5, 740.0) burst_anchor=(0.0, 0.0)
NR-FX2 delta 14_fx2_intake_0150ms strong_on=908 strong_off=673 delta=235 min=120
NR-FX2 15_fx2_burst_0350ms ticks=22 real_since_launch=425ms real_since_burst=139ms launch_t=0.479 offset=137.4 host_visible=true intake_emitting=false burst_emitting=true burst_restarts=1 anchor_y=624.1 intake_anchor=(177.5, 740.0) burst_anchor=(177.5, 740.0)
NR-FX2 delta 15_fx2_burst_0350ms strong_on=1635 strong_off=0 delta=1635 min=700
NR-FX2 16_fx2_residue_0700ms ticks=36 real_since_launch=738ms real_since_burst=452ms launch_t=0.771 offset=158.1 host_visible=true intake_emitting=false burst_emitting=false burst_restarts=1 anchor_y=591.9 intake_anchor=(177.5, 740.0) burst_anchor=(177.5, 740.0)
NR-FX2 delta 16_fx2_residue_0700ms strong_on=1142 strong_off=0 delta=1142 min=500
NR-FX2 sync_cost launch_ticks=47 cold_first=9us max=13us avg=6.8us material_build_delta=0
smasher_nimbus_ride_windowed_qa: ok captures=3 fx2 root=760x750 content_scale=DISABLED
NR-QA wrapper passed: exit=0 marker='smasher_nimbus_ride_windowed_qa: ok captures=3 fx2' Vulkan 760x750
```

강한 임계 = 휘도 ≥ 0.62, ROI = 앵커 ±120 × (바닥−130 … 바닥+2) 게임 px 를 host 의 game_offset/render_scale 로
스크린에 사상. OFF 판은 같은 프레임 상태에서 host `modulate.a = 0` 으로 다시 그린 캡처(`*_off.png`, 미커밋).
델타 3회 안정 실측(최종 튜닝 뒤): 235 / 1620~1657 / 1116~1129.

프레임 비용: LAUNCH 47틱 동안 host `sync_state` 실측 콜드 9us, 이후 최대 13us·평균 6.8us(상한 100us = 0.10ms).
파티클 자체는 GPU 시뮬레이션이라 CPU 프레임 비용에 들어가지 않는다(28+16 입자).

캡처: `14_fx2_intake_0150ms.png` — 캐릭터 80px 상승, 바닥 발치에 구름 알갱이가 모임. `15_fx2_burst_0350ms.png` —
바닥에서 구름 덩이가 위로 터짐. `16_fx2_residue_0700ms.png` — 조각이 처져 바닥선에 흩어짐. 캐릭터·시트 구름은
무변(픽셀 시트).

## 락스텝 등재

`verify_focused_smoke_inventory.ps1 -Treeish 8a67d357a`(등재 파일 + 신규 씰만 얹은 프로브 커밋):

```text
Focused smoke inventory: ok tree=e31040d38c3e27170a1c665933b414ca3aadb285 tests=532 missing=5 allowed=5 new=0 stale=0
```

## 2차 — 본 트리 HEAD `4667a1a04` 병합 뒤 재실행 (`merged/`, 후보 tip 이 담은 캡처)

후보 브랜치에 본 HEAD `4667a1a04`(RS-4·로딩 도움말·NR-4 지시문·NPC 크롬 v2)를 병합(`4a4bcef3e`, 충돌 0 — 겹친 파일은
CI/pre-push 목록의 인접 삽입뿐). NPC 크롬 v2 png 5장의 임포트 산출물을 본 트리 캐시에서 복사한 뒤 재실행.
`merged/tree_state.txt`: `HEAD=4a4bcef3e… status_lines=1`(게이트용 미추적 wheel cloud 씰 사본).

| 로그 | SHA-256 | 결과 |
| --- | --- | --- |
| `merged/green_seals.log` | `c41532ddaf7114dc73f069b8019b44419e93ec44d4154a0579e28bf0c85293e9` | `Smoke summary: PASS=6 FAIL=0 TOTAL=6`, `LOADING_I_BUDGET scripts=358 audio=225 textures=61` |
| `merged/warning_scan.log` | `e0f5eb73705f8a6e0b3c743b914f7f078abdb4eb35676940436da8b38c59918e` | `Godot warning scan passed with no GDScript warnings.` |
| `merged/headless_load.log` | `c5183c4025bd1903d560a583cdde33c368e05ed17be90af1ecb62809ae2d0e84` | `Godot headless load check passed.` |
| `merged/windowed_fx2.log` | `587442913cc77cd62a9e96c7009415ba80690cbe440ddf6b28ad05438dae4dc7` | `NR-QA wrapper passed: exit=0 marker='smasher_nimbus_ride_windowed_qa: ok captures=3 fx2'` |
| `merged/windowed_fx2_engine.log` | `03a9bdc0d0ca14a9fdc6abd96999dad41dcbd58c107080851a775d22a065bf4f` | 델타 235 / 1643 / 1371, sync 콜드 9us·max 16us·avg 8.1us, 머티리얼 생성 0 |

커밋된 캡처 3장은 이 2차 실행의 것이다(1차 최종 체인 캡처와 같은 프레임·같은 값 계열).

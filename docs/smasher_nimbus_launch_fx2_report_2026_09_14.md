# 근두운비행 NR-FX-2 rev1 구현 보고 — 도약 연출(흡입·버스트·잔여)만, 발밑 구름 셰이더 A 폐기 (2026-09-14)

지시문: `docs/smasher_nimbus_ride_playtest2_directives_2026_09_14.md` §NR-FX-2 rev1 (fc286c685) +
원안 `docs/smasher_nimbus_ride_fx2_claude_handoff_2026_09_14.md` §2.B·§2.C·§5. 기준: NR-3 착지 `cf6275740`
(본 트리 최신 HEAD 재스냅샷, 발밑 host 삭제·컨텍스트 7키). 격리 브랜치 `claude/smasher-nimbus-launch-fx-20260914`,
게이트 트리 `C:/codex_gate_trees/frame_cost_p1_20260911` 재사용(잠금 없음·status 0·LFS 실물, `read-tree -m -u
48ad43dfa cf6275740` + `symbolic-ref`; 임포트 캐시는 기존 3,590 + 반탄 검기 v2 아이콘 2장 ctex/md5 본 트리 복사).
본 트리 편집 없음. 착지는 관제탑. §2.A(발밑 구름 셰이더·언더글로우·낙하 알갱이)는 구현하지 않았다.

작업 중 본 트리 HEAD 가 `4667a1a04` 로 전진해(RS-4·로딩 도움말·NR-4 지시문·NPC 크롬 v2) 후보 브랜치에 병합했다
(`4a4bcef3e`, 충돌 0). 병합 트리에서 씰·경고 스캔·headless load·실창 fx2 를 다시 돌렸고(증거 문서 2차 절) 후보 tip 은
그 캡처와 증거를 담은 후속 커밋이다.

## 1. 바뀐 것

| 파일 | 내용 |
| --- | --- |
| `godot/scripts/characters/smasher_nimbus_launch_fx_host.gd` (+`.uid`, 신규) | `battle_field_fx_host` 상속 host. `launch_t` 단일 시계 3막: 흡입 GPUParticles2D(amount 16, lifetime 0.25, 링 반경 54→안쪽 radial 가속, 0~0.25 만 emitting, 앵커 = `cloud_anchor.y + offset_y` 바닥 − 발치 10px), 0.25 첫 통과 프레임 버스트 1회(amount 28, 풍운천선무 `_build_burst_particle_material().duplicate()`, `_burst_fired` 가드), 앵커 0.25~0.5 lerp 합류·0.5 뒤 패들 하단. 클립 Control 760x750(GRT-045), `visibility_rect` 하단 = 바닥선, 전 노드 physics_interpolation OFF(GRT-039), `attach_to_canvas` 공용 부착(GRT-062 경계 정리 대상), `use_fixed_seed` + launch 시리얼 파생 시드(전역 RNG 무전진), `tear_down/set_active(false)` 에서 흡입·버스트 즉시 정지·가드 리셋. 드로우 경로 new/load 0. |
| `godot/scripts/characters/smasher_nimbus_launch_fx_presentation.gd` (+`.uid`, 신규) | host 의 부트 소유자(RefCounted 카탈로그 모듈). `prewarm_assets_step` 이 구름 텍스처·흡입/버스트 머티리얼(각 1회)을 굽고 `prewarm_runtime_nodes(owner)` 가 host 를 배틀 캔버스에 1개 부착(중복 0). 카탈로그의 Node 형 host 를 RefCounted presentation 이 만드는 기존 계약(skill_cutin_overlay_host, stage_ball_spawn_intro)과 같다 — 레지스트리가 Node 를 직접 캐시하면 미부착 경로에서 고아 노드가 종료 누수로 남는다. |
| `godot/scripts/stages/stage1/stage1_player_actor_renderer.gd` | `_sync_nimbus_launch_fx`: 공중(airborne)일 때만 `BattleFxRegistry.find_host` 로 host 를 조회해 캔버스 id 와 함께 캐시, LAUNCH 이면 7키 값 + `game_offset`/`render_scale`/`paddle_width`/shake 를 밀어 넣고 아니면 host 를 내린다. perf 라벨 `actors.stage1.player.nimbus_launch_fx`. `clear_transient_canvas_items` 가 host `tear_down(false)`. 드로우 경로 new/load 0(없으면 건너뜀). |
| `godot/scripts/resources/gameplay_actor_module_catalog.gd` | 두 스크립트 카탈로그 등재. |
| `godot/scripts/core/battle_boot_warmup_plan.gd`, `battle_boot_resource_prewarm_controller.gd` | 스매셔 selected-character 계획(+legacy 목록)에 `smasher_nimbus_launch_fx_presentation` 등록 → 부트가 host 를 만든다(같은 씬 스테이지 전환·F5 직접 진입·이어하기 모두 이 공통 단계를 지난다). |
| `godot/tests/loading_i_budget_tripwire_smoke.gd` | scripts 상한 356 → **358** (실측: presentation + host 2 스크립트). |
| `godot/tests/smasher_nimbus_ride_smoke.gd` | NR-3 계획 씰의 scripts 356 → 358, 두 스크립트 요청 확인 레그 추가. |
| `godot/tests/battle_boot_resource_prewarm_smoke.gd` | step 17 프레임 상한 80 → **88**(딱 붙은 상한: NR-3 뒤 정확히 80, 계획 모듈 +1 로 81 실측; ~8% 여유). |
| `godot/tests/smasher_nimbus_launch_fx_smoke.gd` (+`.uid`, 신규) | 씰 6레그 + 부트 소유자 레그. CI/pre-push 락스텝 등재. |
| `godot/tests/smasher_nimbus_ride_windowed_qa.gd`, `godot/tools/run_nimbus_ride_windowed_qa.ps1` | `--nimbus-fx2` / `-Fx2`: 실창 3장 + ON/OFF 강한 임계 픽셀 델타 + LAUNCH host sync 비용 실측. |
| `.github/workflows/godot-ci.yml`, `godot/tools/run_pre_push_checks.ps1` | 신규 씰 락스텝 등재. |
| `docs/godot_module_ownership_ledger.md`, `docs/godot_port_architecture.md` | 소유자 기록. |

무변: `smasher_nimbus_ride_state.gd`(7키 그대로), 판정·샘플링·소비·기력·오디오·카메라·히트스톱, 발밑 구름(시트),
NR-FX-1 궤적·소비 연기, `smasher_wheel_cloud_fx_host.gd`.

### 설계 결정·지시문과 다른 점

- **버스트 방향**: 앵커가 바닥선(750 = 클립 하단) 위라 "아래쪽 반구"로 쏘면 조각 전부가 클립돼 캡처 델타를 단언할 수
  없다. 위로(-y, 스프레드 ±85°, 120~280px/s) 터져 양의 중력(520)으로 처지는 분수형으로 해석했다 — 조각의 잔여는
  아래로 내려와 바닥선에 흩어진다(0.7초 캡처). 조각 lifetime 0.6초(0.2초 발화 → LAUNCH 끝 0.8초에 소멸).
- **발치 10px 리프트**: 흡입 링과 버스트 원점을 바닥선에서 10px 띄웠다(0 이면 링 절반·시작점이 잘린다). 씰은 이
  값(`FLOOR_LIFT_PX`)을 기준으로 바닥 기준을 판정한다.
- **고정 시드**: `GPUParticles2D.restart()` 는 `use_fixed_seed` 가 아니면 전역 `Math::rand` 로 시드를 새로 뽑아
  전역 RNG 를 전진시킨다(씰 레그 5 에서 실측 RED 로 발견). 고정 시드 + launch 시리얼 파생값으로 결정적이면서 무전진.
- **파일 2개**: 지시문은 host 1파일을 명시했으나 부트 등록은 카탈로그 모듈이 필요하고, Node 를 레지스트리 모듈로
  직접 캐시하면 미부착 경로에서 고아 누수가 되므로 기존 계약대로 RefCounted presentation 을 분리했다(scripts +2).
- 원안의 시그니처 `visual_msec` 는 받지 않는다(모든 막이 `launch_t` 로만 구동). 퍼프 크기·색은 이 레인의 결정
  (흡입 0.07~0.13, 버스트 0.08~0.17 × 256px 텍스처, tint (0.90,0.96,1.0), MIX).

## 2. 씰 `tests/smasher_nimbus_launch_fx_smoke.gd`

실 상태(`smasher_nimbus_ride_state`)로 S 더블탭 LAUNCH 를 일으키고 실 렌더러 `_sync_nimbus_launch_fx` 를 관통한다.

| 레그 | 관측 |
| --- | --- |
| 00 부트 소유자 | `prewarm_assets_step` 1회 완료·머티리얼 생성 정확히 2·`prewarm_runtime_nodes(canvas)` 뒤 host 부착(레지스트리 등록, 스코프 안)·클립 760x750·두 emitter 클립 자식·보간 OFF·amount 16/28·숨김. 재호출 = 같은 host, 생성 0 |
| 1 흡입·앵커 | 48틱 LAUNCH 전 프레임: host 표시·position=game_offset·scale=render_scale, `intake_emitting == (launch_t < 0.25)`, 흡입 앵커 y == 바닥 − 10 항상, 앵커 y: <0.25 바닥(패들은 이미 5px+ 상승) / 0.25~0.5 바닥~패들 사이(0.27~0.48 은 엄격히 사이) / ≥0.5 패들 하단. FLY 첫 프레임에 host 숨김·흡입 정지 |
| 2 버스트 1회 | 첫 발화 프레임의 launch_t ≥ 0.25 이고 직전 < 0.25, 발화 프레임 emitting, 같은 프레임 컨텍스트 5회 재동기화에 restart +0, LAUNCH 전체 restart 정확히 1, 새 LAUNCH 에서 정확히 +1 |
| 3 force_land·경계 | 흡입 중 force_land → 숨김·흡입/버스트 정지·가드 리셋; 버스트 중 force_land → 정지·숨김; 그 다음 LAUNCH 정확히 1회 재발화; `tear_down_from_canvas(canvas,false)` → 숨김·PROCESS_MODE_DISABLED·정지, 다음 LAUNCH 프레임에 visible/INHERIT 복원; 렌더러 `clear_transient_canvas_items` → 내림 |
| 4 7키 | 전후 `get_actor_draw_context().keys()` == [state, offset_y, launch_t, trail_samples, smoke_puffs, cloud_anchor, airborne] |
| 5 RNG | `seed()` 차분: 도약+비행 100프레임 뒤 `randi()` 동일 |
| 6 머티리얼 | 100프레임 동안 intake/burst `process_material` 인스턴스 id 불변, 생성 횟수 부트 뒤 +0 |

반증(격리 트리, 래퍼 실행, 바이트 복원 해시 일치):

| 토글 | 결과 |
| --- | --- |
| (a) `_burst_fired` 시리얼 가드 제거 | RED failures=5 — `exactly one burst restart per LAUNCH (got 41)` 외 |
| (b) 흡입 앵커 `+ offset_y` 바닥 되돌림 제거 | RED failures=67 — `intake anchor stays floor-based (t=0.042 y=720.82 expected 740.00)` 외 |
| (c) `set_active(false)` 의 emitting=false 제거 | RED failures=4 — `force_land stops the intake emitter`, `boundary teardown hides, disables and stops the host` 외 |

## 3. 게이트 (격리 트리, 표준 래퍼, `-AllowDuringPlay`, BelowNormal, 고유 로그)

원본 로그 `D:/tmp/nimbus_fx2_20260914/final/`(최종), `.../gates/`·`.../gates2/`·`.../baseline/`(중간·기준선).
발췌·해시는 `docs/qa/smasher_nimbus_ride_20260914/fx2_evidence.md`.

| 게이트 | 결과 |
| --- | --- |
| `run_smoke_tests.ps1 -Tests`(신규 씰·`smasher_nimbus_ride_smoke`·`smasher_nimbus_cloud_trail_render_smoke`·`smasher_wheel_cloud_fx_smoke`·`loading_i_budget_tripwire_smoke`·`warp_gate_afterimage_smoke`) | `Smoke summary: PASS=6 FAIL=0 TOTAL=6`, `All Godot smoke tests passed.`(scripts 실측 358 / 225 / 61) |
| 부트/PSO 프리웜 씰(`battle_boot_resource_prewarm_smoke`·`battle_pso_prewarmer_smoke`·`battle_shader_pso_coverage_seal_smoke`) | **기준선 RED(별건)** — 후보 4 핵심 파일을 HEAD 블롭으로 바꾼 기준선 실행과 오류 집합 동일(8건: runtime perk overlay 프리웜 스테이지 7건 + `main_menu_title_reveal.gdshader` PSO 미등재 2씰). 후보 고유 오류 0 |
| 접촉 파일 warning scan `-Paths`(11 파일) | `Godot warning scan passed with no GDScript warnings.` |
| `run_headless_load_check.ps1` | `Godot headless load check passed.`(graceful shutdown, exit 0) |
| `run_nimbus_ride_windowed_qa.ps1 -Fx2`(Vulkan 760x750, content_scale DISABLED) | `NR-QA wrapper passed: exit=0 marker='smasher_nimbus_ride_windowed_qa: ok captures=3 fx2'`; 부트 host built/clip/interp_off/materials 2/hidden, 델타 235 / 1635 / 1142(하한 120 / 700 / 500), 버스트 restart 1, LAUNCH 뒤 host 숨김 |
| LAUNCH 중 host sync 비용(콜드 1프레임 제외) | 콜드 9us, 이후 max 13us · avg 6.8us (≤ 100us = 0.10ms), 비행 중 머티리얼 생성 0 |
| `git diff --cached --check` | 통과(스테이징 뒤 출력 0) |
| `verify_focused_smoke_inventory.ps1 -Treeish HEAD` | `Focused smoke inventory: ok tests=532 missing=5 allowed=5 new=0 stale=0`(프로브 커밋 8a67d357a; 기존 allowed 5건은 본건과 무관) |

`smasher_wheel_cloud_fx_smoke.gd` 는 본 트리 미추적 파일(SHA-256 dc78dbdd…7b7c3)을 게이트용으로 복사해 실행했고
커밋하지 않았다.

## 4. 실창 캡처 (`docs/qa/smasher_nimbus_ride_20260914/`)

- `14_fx2_intake_0150ms.png` — 도약 0.125초(9틱): 캐릭터는 80px 상승, 바닥 발치에 작은 구름 알갱이가 모인다.
- `15_fx2_burst_0350ms.png` — 발화 0.14초 뒤: 바닥에서 구름 덩이가 위로 터진다(캐릭터 135px 상승 중).
- `16_fx2_residue_0700ms.png` — 발화 0.45초 뒤(도약 0.72초): 조각이 처져 바닥선에 흩어진다.

QA 는 상태(틱)와 파티클(실시간)의 두 시계를 프레임 페이싱과 무관하게 맞추려고 캡처 시점을 **틱 상한 + 실시간
하한**으로 잡는다(1차 게이트 체인에서 틱만으로 잡자 잔여 캡처가 프레임 페이싱에 따라 0~497 로 흔들려 RED, GRT-002).
ROI 는 앵커 ±120×130px(서브 표시 글로우가 들어오지 않게 x=100 에서 도약). 강한 임계 = 휘도 ≥ 0.62, ON/OFF 델타
하한 120/700/500(3회 실측 235 / 1620~1657 / 1116~1129 의 약 절반).

## 5. 착지 주의

- 본 트리 `stage1_player_actor_renderer.gd` 는 타 WIP 로 더티(젖음 호스트 등), ci.yml·pre-push 도 더티. 후보 헝크:
  preload 2줄 + 캐시 var 2줄, `draw()` 의 possession_back 뒤 sync 블록, `clear_transient_canvas_items` 3줄, 말미
  `_sync_nimbus_launch_fx`/`_resolve_nimbus_launch_fx_host`.
- `battle_boot_resource_prewarm_smoke.gd` 는 기준선 RED(runtime perk overlay 스테이지 7건)이며 후보는 step 17 상한만
  바꿨다. 총 프레임 상한 220 대비 실측 208(94.5%)도 딱 붙어 있다 — 다음 계획 모듈 추가 시 같은 종류 RED 예상, 별건.
- NR-ART-1(픽셀 시트 v2)과 파일 교집합 없음.

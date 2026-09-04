# 배치 CE rev1 — 건곤환문 입장 섬광 플레이필드 클립 보고서

기준 브랜치 `claude/fb22-ce-20260904`, 기준 HEAD `67cf83faf5606ecacc9775e7e062a62a41f4a1ec`.
새 완전 체크아웃 `D:/codex_tmp/bosspong_feedback22_ce_rev1_67cf83faf`에서 작업했다.
본 트리 편집·통합·push 및 사용자 Godot 편집기 종료는 하지 않았다.

## 실전투 판정: 수리 필요

초기 재현은 production presentation + painted pillar 검사 장면에서 수행했고, 별도로
실제 `res://scenes/main.tscn`의 Stage 1 전투 렌더 경로에서 좌우 통과를 확인했다.
클립을 끈 실제 전투 캡처에서 포탈·입장 섬광이 페인티드 필러 크롬 위로 드러났으며,
수리 후 좌우 캡처에서는 플레이필드 경계에서 잘렸다. 관제탑의 약 115px 관측을 독립적으로
재측정한 것은 아니며, 실전투 크롬 위 노출 여부를 확인한 판정이다.

실제 전투 캡처는 production `SmasherWarpGateState.wrap_player_position()`을 좌우로 호출한다.
메인 씬의 보드·보스·플레이어·공·필러 HUD를 렌더하되, QA에서 Stage 1 리소스를 미리 준비하고
진입 상태와 통과 시점을 고정했다. 자연스러운 전체 부팅/실전 플레이스루의 인증은 아니다.

생산 경로:
`main → battle_playfield_effects_drawer.draw_warp_gate_effects → SmasherWarpGateState.draw
→ SmasherWarpGatePresentation → SmasherWarpGatePlayfieldClip → SmasherWarpGateFxHost`.

실전투 실행이 출력한 실제 노드 경로:

```text
/root/main/SmasherWarpGatePlayfieldClip/SmasherWarpGateFxHost
```

## 수리와 씰

- presentation이 760x750 전체 플레이필드 크기의 Control clipping host를 소유한다(GRT-045).
  `game_offset`과 `render_scale`을 따르고, 자식 FX의 반대 오프셋으로 기존 포탈 좌표를 보존한다.
- 즉시모드 MIX, 공용 ADD 파티클, 포탈 core shader 모두 framebuffer-pixel fragment clip을 적용한다.
  `viewport.get_final_transform() * get_canvas_transform()`으로 단위를 변환한다(GRT-046).
  feather는 0이며 경계는 `[min, max)`다.
- deferred host 부착을 기다리는 첫 프레임에는 unclipped 즉시모드 포탈/섬광 폴백을 그리지 않는다.
  node-FX layout이 없는 기존 폴백 경로는 유지한다.
- 픽셀 QA는 실제 `BattleViewLayout` 및 `Stage1PillarBackground`를 사용한다.
  실제 필러 한 프레임을 고정한 뒤 다시 기준 이미지를 읽어, 필러 자체 애니메이션과 readback
  재합성 차이를 제거한다. QA의 시간·파티클 진행만 고정하고 production 렌더 알고리즘을 실행한다.
- 요청한 캔버스 x<0 / x>760 영역에서 RGB 차이가 조금이라도 있으면 변경 픽셀로 센다.
  허용 오차는 없다(`rgb_delta > 0.0`). 좌우 섬광뿐 아니라 상시 포탈과 최초 부착 프레임도 검사한다.
  기존 통과문 밝기 1.25배 이상, 반대문 1.06배 이하 및 200ms 감쇠 단언은 유지했다.

## 정방향 / 역방향 증거

최종 복구 상태, 실제 production layout, 2020x1246 실창 Vulkan, wrapper exit 0:

```text
production_node_tree=WarpGateProductionBattleCanvas>SmasherWarpGatePlayfieldClip>SmasherWarpGateFxHost
crossed_left=1.344 opposite_right=1.000 decay_left=1.023 crossed_right=1.469 opposite_left=1.000
outside_changed_left=0 outside_changed_right=0 outside_steady=0 outside_initial=0
warp_gate_entry_flash_visual_qa: ok
Warp gate entry flash Vulkan visual QA passed
```

같은 layout/노드 경로에서 Control clip과 fragment clip의 활성값만 잠시 끈 역방향, wrapper exit 1.
기존 밝기·방향·감쇠 단언은 모두 통과했고 아래 외부 픽셀 단언 3개만 RED였다. 이후 즉시 복구했다.

```text
crossed_left=1.345 opposite_right=1.000 decay_left=1.023 crossed_right=1.467 opposite_left=1.000
outside_changed_left=25946 outside_changed_right=25401 outside_steady=72385 outside_initial=0
ERROR: left entry flash changed 25946 pixels outside the 760x750 playfield (expected 0)
ERROR: right entry flash changed 25401 pixels outside the 760x750 playfield (expected 0)
ERROR: steady portals changed 72385 pixels outside the 760x750 playfield (expected 0)
```

최초 부착 폴백 억제만 제거한 별도 역검증에서도 `outside_initial=32374`로 해당 단언만 RED,
좌우 섬광·상시 포탈은 0이었다. 이 검사는 production layout 적용 전 full-height 검사 배치에서
수행했으며, 최종 production layout 정방향의 최초 프레임은 0으로 재확인했다.

## 실창 캡처와 재현

다음 경로는 체크아웃의 `godot/` 기준이다. 캡처/cache는 ignored 검증 산출물이며 커밋하지 않는다.

- 실제 전투 clip-off 좌우: `.godot/codex_artifacts/warp_gate_entry_flash/live_reverse_clip_off_20260905_r5/live_battle_{left,right}_peak_2020x1246.png`
- 최종 실제 전투 왼쪽: `.godot/codex_artifacts/warp_gate_entry_flash/live_final_20260905/live_battle_left_peak_2020x1246.png`
- 최종 실제 전투 오른쪽: `.godot/codex_artifacts/warp_gate_entry_flash/live_final_20260905/live_battle_right_peak_2020x1246.png`
- 최종 픽셀 비교 5장: `.godot/codex_artifacts/warp_gate_entry_flash/exact_restored_production_layout_20260905/`
- 최종 clip-off 비교 5장: `.godot/codex_artifacts/warp_gate_entry_flash/exact_reverse_production_layout_20260905/`
- clip-off RED 로그: `.godot/codex_logs/warp_gate_entry_flash_visual_qa_39984_20260904203851680.log`

`godot/`에서 저장소 wrapper로 실행한다. `-LiveBattle`은 실제 전투 캡처 모드이며,
정확한 픽셀 단언은 기본 모드에서 실행한다. 두 모드의 증거를 서로 대체하지 않는다.

```powershell
./tools/run_warp_gate_entry_flash_visual_qa.ps1 -GodotExe $godotExe -OutputDir $pixelOutputDir
./tools/run_warp_gate_entry_flash_visual_qa.ps1 -GodotExe $godotExe -OutputDir $battleOutputDir -LiveBattle
```

## 게이트 결과와 범위

- focused production smokes: `warp_gate_entry_flash_smoke`, `warp_gate_fx_host_lifecycle_smoke`,
  `warp_gate_port_smoke`: wrapper exit 0, 각각 terminal ok, `PASS=3 FAIL=0 TOTAL=3`.
- touched-path warning scan: 변경한 GDScript 3개, warning 0, wrapper exit 0.
- headless load: wrapper exit 0, `graceful headless shutdown complete`,
  `Godot headless load check passed`. 초기 font/main-menu 캐시 누락 RED는 호환 캐시 씨딩 후 해소했다.
- 2020x1246 Vulkan: 실제 전투 좌우 캡처 wrapper exit 0 및 원본 크기 육안 확인,
  정확한 외부 픽셀 씰 GREEN, clip-off 역방향은 외부 단언만 RED.
- CI / pre-push smoke 목록: 각 370개, 집합 차이 0, CE smoke는 각각 정확히 1회 등록.
- `git diff --check`: PASS.
- 실제 전투 캡처에는 기존 모듈 키 `baekrin_mount_skill_pillar_renderer` 및
  `smasher_void_phantom_writhe` preset 경고가 남았다. 일부 QA 종료 시 ObjectDB leak 경고도 있다.
  이를 touched-path GDScript warning 0과 혼동하지 않는다.
- 전체 nightly/full warning scan, 자연스러운 전체 게임 플레이스루, 무경합 cold-entry 성능은 인증하지 않았다.

## 완전 체크아웃과 import 캐시 씨딩

새 체크아웃 직후 Git LFS는 포인터가 아닌 파일 366개를 경고했지만 index와 작업 트리는 깨끗했다.
초기 형제 snapshot cache 동기화는 import 2,362개 중 601개를 호환 판정하고 artifact 54개를 복사했다.
추가 필러 4개와 font/menu 4개, source 및 `.import` SHA-256 일치 검사를 거친 누락 artifact
2,535개, 과거 동일 자산을 보유한 형제 트리의 artifact 16개를 순차 씨딩했다.
변경된 소스/설정은 건너뛰었고 대상에 이미 존재하는 캐시는 무효화하지 않았다.

마지막 cutin sheet 캐시 2개는 일치하는 형제 캐시가 없어, ignored task-local 최소 프로젝트에
정확히 같은 source와 `.import`를 복사하고 별도 GUI editor import(Vulkan)를 실행했다.
source/import SHA-256 재일치를 확인한 뒤 생성된 ASTC/BPTC artifact만 후보 캐시에 복사했다.
해당 소유 프로세스는 BelowNormal로 실행되어 exit 0으로 종료했다.
사용자 편집기와 그 프로젝트의 캐시에는 importer를 실행하지 않았다.

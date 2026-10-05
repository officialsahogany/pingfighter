# 층 전환 로딩 화면 정지: 3층 봉인 석상·바닥 원화 동기 로드, 2층 원숭이 예열 (Codex 인계)

2026-10-05: 실플레이 BattlePerf에서 층 전환 로딩 화면이 0.6~1초 멈추는 것을 확인했다. 플레이 중 끊김이 아니라
`stage_transition_loading` 중 예열 호출 하나가 로딩 화면 프레임을 붙잡는다. 사용자가 관제탑 추천(Codex 인계)을 골랐다.
비트맵 로더·예열 경로라 CLAUDE.md 분담상 Codex 몫이다.

## 0. 기준

- 기준선: 이 문서를 들인 커밋 이후의 최신 HEAD. 격리 브랜치에서 작업하고 커밋 SHA를 보고한다.
- 본 트리(`D:/main/bosspong`) 편집, 통합, 푸시 금지. 착지는 관제탑이 한다.
- 실측은 본 트리(HEAD + 다른 세션 미커밋 WIP)에서 나왔다. 아래 "WIP 전용" 표시는 HEAD에 없는 코드다.

## 1. 근거

### 1.1 실플레이 (10/05, 스매셔 새 런, Vulkan, 본 트리)

| 진입 | 라벨 (`process.frame.stage_runtime_prewarm.step.14.` 뒤) | 한 프레임 | 재현 |
|---|---|---:|---|
| 3층 | `stage3_playfield` | 587.8ms (13:12:37), 616.0ms (08:27:09) | 두 판 모두. 뒤이은 창에도 73~90ms 프레임 |
| 2층 | `stage2_pillar_scene.monkey_projectiles` | 1035.1ms (13:05:06, n1) | 간헐. 같은 날 다른 두 번(08:22:02, 13:25:22)은 최대 73~77ms |
| 2층 | `stage2_pillar_scene.monkey_cards.texture.monkeyring_banana_slice_skillcard_imagegen_v1.cached` | 446.6ms (13:05:06) | 같은 판 1회 |

`stage3_playfield` 아래에는 하위 라벨이 없어 실창 로그만으로는 하위 렌더러를 가를 수 없다.

### 1.2 헤드리스 분해 프로브 (관제탑, 본 트리, 다른 작업과 경합, GPU 업로드 없음)

헤드리스는 텍스처를 GPU에 올리지 않으므로 실창보다 작게 나온다. 순위와 위치를 보는 용도다.
프로브 원본: 본 트리 `godot/.godot/claude_landing_check/stage_transition_prewarm_probe.gd`,
`stage3_floor_split_probe.gd`(무시 폴더라 격리 트리에는 없다. 필요하면 복사해 쓴다).

`stage3_actor_renderer.prewarm_assets_step()`을 한 프레임에 한 번씩 부른 결과:

| 하위 렌더러 | 호출 수 | 합계 | 최대 한 호출 |
|---|---:|---:|---:|
| playfield_renderer | 7 | 209.2ms | **180.7ms** (첫 호출) |
| player_renderer | 13 | 131.6ms | 39.4ms |
| boss_renderer | 13 | 564.7ms | 48.3ms |
| variant_boss_renderer | 31 | 1162.1ms | 86.8ms |
| alice_mirror_presentation | 13 | 139.7ms | 59.6ms |
| skill_effect_renderer | 4 | 55.7ms | 32.6ms |
| commando_firearm_renderer | 20 | 236.2ms | 62.4ms |
| psychoball_cutin_renderer (WIP 전용) | 35 | 162.3ms | 38.0ms |
| oktoseonja_mirror_cutin_renderer (WIP 전용) | 28 | 127.8ms | 36.0ms |

playfield 첫 호출 분해: 절차 첫 단계 123.1ms(체커 굽기 2·3번째 단계는 1.4~1.7ms, 나머지 0.2~6.7ms) + 바닥 원화 로드 41.1ms.

- **봉인 석상 리그 (HEAD, `8f3ec08ac` 9/20):** `scripts/stages/stage3/stage3_center_seal_rig.gd` `prewarm_step()`이
  `_load_attempted` 한 번에 `load_imported_texture` 4장을 동기로 읽는다(1024² BPTC+밉맵 3장, 128² 1장).
  playfield `prewarm_assets_step()`이 매 호출 이걸 먼저 부른다. 첫 단계 123ms의 대부분이 이 4장이라고 **추정**한다.
  체커 굽기 이후 단계가 1~2ms라서다. 분리 실측은 할 일 1이다.
- **바닥 원화 (WIP 전용, 9/20):** 본 트리 `stage3_playfield_renderer.gd`가 `prewarm_assets_step()` 첫 줄에서
  `load_imported_texture(FLOOR_ART_PATH)`로 `stage3_sealed_shrine_watercolor_imagegen_v2.png`(1672x941, BPTC+밉맵, 미추적)를 동기로 읽는다.
- **2층:** 헤드리스로는 재현되지 않았다(카드 최대 21.7ms, 투사체 모든 호출 8ms 미만).
  단서 하나: `.cached`는 `loading_prewarm_cursor.gd` `texture_step()`이 캐시 적중으로 바로 돌아가는 경로라, 446ms는 그 호출의 다른 일이다.
  같은 호출 첫 줄 `Tray.prewarm_step()`(`scripts/stages/common/boss_skill_card_tray_drawer.gd`)은
  `prewarm_texture_threaded_step`을 기본 `max_msec` 1800, `max_polls` 240, 동기 폴백 허용으로 부른다. **가설**이다. 확정하지 않았다.
  1035ms는 `stage2_monkey_banana_event.gd`(HEAD) / 미추적 `stage2_monkey_banana_render_owner.gd`(WIP)의
  `prewarm_projectile_assets_step()` 안이다(커서 바나나 텍스처, `ImpactFlareTextureCache.prewarm_step()`). 공유 USB 디스크 경합일 수도 있다.

## 2. 할 일

1. **하위 라벨.** `stage3_actor_renderer` 예열이 지금 하위 렌더러 이름과 그 렌더러의 `get_prewarm_debug_label()`을 내보내게 한다.
   2층 `stage2_pillar_scene_drawer.gd`의 `_prewarm_detail` 방식을 따른다. 봉인 리그 4장과 체커 첫 굽기는 따로 잰다.
2. **봉인 리그 4장 분할.** 한 호출에 한 장씩 워커로 읽는다. `scripts/resources/loading_prewarm_cursor.gd`
   `texture_step()` / `texture()`가 이미 그 일을 한다(2층 `_texture_cursor_step` 선례).
   `L1_DISABLE_PREWARM_SLICING=1` 역방향 경로의 동기 동작, `is_ready()`와 null 폴백 계약은 그대로 둔다. draw 경로에서 로드하지 않는다(GRT-003).
3. **바닥 원화 (WIP 전용).** HEAD에 코드가 없다. 격리 브랜치에서는 HEAD 파일만 고치고, 본 트리 WIP에 얹을 같은 모양의 커서 수정을
   패치 파일(헝크)로 보고서에 첨부한다. 관제탑이 통합 때 적용한다. 본 트리 WIP 파일은 건드리지 않는다.
4. **2층.** 하위 라벨로 `Tray.prewarm_step()`, 카드 커서, 투사체 커서, `ImpactFlareTextureCache`를 갈라 보인다.
   가설이 맞으면 트레이를 막지 않는 읽기(폴링 0, 동기 폴백 없음)로 바꾼다. 간헐이라 재현하지 못하면 라벨만 남기고 그렇게 보고한다.
5. **3층 50ms 초과 하위 단계.** variant_boss 86.8, commando 62.4, alice 59.6(헤드리스)도 같은 방식으로 쪼갤 수 있으면 쪼개고, 못 하면 이유와 함께 목록으로 보고한다.

## 3. 수용 기준

- 층 전환 예열 호출 하나가 50ms를 넘지 않는다. 헤드리스 프로브와 실창 Vulkan 1920x1080 3층 진입 BattlePerf 로 함께 보인다.
- 전투 첫 프레임 그림이 바뀌지 않는다. 봉인 리그 4장(본 트리에서는 바닥 원화 포함)이 로딩이 끝나기 전에 모두 들어와 있고,
  null 폴백 그림으로 전투를 시작하지 않는다.
- 진입 경로 작업이므로 `godot/tools/run_entry_loading_budget.ps1 -Legs 3`의 `read_mib`·`quiet_cpu_seconds` 변화를 보고한다(상한 2036MiB, 올리려면 사용자 승인).

## 4. 씰과 반증

- 생산 경로 관통: `battle_boot_resource_prewarm_controller.prewarm_stage3_playfield_resources_step` → `stage3_actor_renderer`
  → `stage3_playfield_renderer` → `stage3_center_seal_rig`. 단언: 한 호출당 새 동기 로드 0장, 여러 프레임에 걸쳐 완료, 완료 뒤 4장 모두 non-null.
- 반증: 옛 한 번에 4장 동기 경로로 되돌리면 RED. 공허 GREEN 금지(GRT-040: 필수 종단선, `SCRIPT ERROR` 0건).
- GRT-005: 다른 소유자의 대기 요청을 드레인하지 않는다. 캐시 정리 때 미완 요청은 detach 한다.
- 새 씰은 CI·pre-push 목록에 같은 커밋으로 올린다. 기존 3층 스모크 묶음, `run_warning_scan.ps1 -AllowDuringPlay -Paths`,
  `run_headless_load_check.ps1 -AllowDuringPlay`, `git diff --check`.

## 5. 보고

브랜치와 SHA, 하위 렌더러별 전후 수치표(헤드리스·실창), 반증 RED 출력, 진입 예산 수치, WIP 패치 파일 경로,
재현하지 못한 항목과 그 이유.

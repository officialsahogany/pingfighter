# 지시문 R5-A3 — 패배-계속 화면 분해 + 환격전 옥/귀문 자산 착지 (9대상)

- 발행: 관제탑 2026-09-04. 기준 HEAD `b706e3db4` 이후 최신 HEAD. HEAD 락스텝 352/352.
- 격리 워크트리: `D:\codex_tmp\bosspong_r5a3_<HEAD7>` (브랜치 `codex/r5a3-defeat-continue-20260904`).
- 금지: 본 트리 편집·통합·**푸시**. 사용자 실창·에디터 종료 금지.
- **격리 브랜치에는 커밋하라.**

## 확정 진단

오너 7종과 `battle_defeat_flow_resolver.gd` 는 전부 tracked·HEAD 에 있다.
그런데 **소비자 둘이 없다.**

- `defeat_chance_gems_continue_screen.gd` 는 HEAD 에서 여전히 1,483줄 모놀리스다
  (워크트리 516줄, `+195 / -1162`).
- `battle_scene_match_flow_driver.gd` 는 `BattleDefeatFlowResolver` 를 조립하지 않고
  `_show_defeat_continue_screen` / `_get_chance_gems_count` 를 인라인으로 갖고 있다.

## ★선행 시도가 5/7 에서 멈춘 이유 — 자산 경로 정본이 빠져 있었다

잔여 2건은 "Hwangyeokjeon faceted-jade 경로 불일치", "gwimun backdrop 경로 불일치" 였다.
관제탑이 추적한 결과 **렌더러에는 그 경로가 아예 없다.** 정본은 다른 파일이다.

```gdscript
# defeat_continue_gem_renderer_owner_smoke.gd:52-56
var full_path := BattleCoreTexturePaths.CHANCE_GEM_FULL_TEXTURE_PATH
_expect(full_path.ends_with("chance_gem_hwangyeokjeon_jade_full_imagegen_v2.png"), ...)
_expect(FileAccess.file_exists(full_path), ...)     # ★파일 실재까지 본다

# defeat_continue_scene_renderer_owner_smoke.gd:42,49
var texture_paths_source := FileAccess.get_file_as_string("res://scripts/resources/battle_core_texture_paths.gd")
_expect(texture_paths_source.contains("defeat_continue_backdrop_hwangyeokjeon_imagegen_v1.png"), ...)
```

정본은 `godot/scripts/resources/battle_core_texture_paths.gd` 이고 **더티**다.
그리고 그 경로가 가리키는 PNG 3장은 **미추적**이다. 상수만 착지하면 GRT-004
(예약됐지만 없는 자산이 매 프레임 재-stat) 가 된다. 자산과 상수는 한 커밋이어야 한다.

## 착지 범위

### (1) 소비자 3종

```
godot/scripts/core/defeat_chance_gems_continue_screen.gd    (+195 / -1162)
godot/scripts/core/battle_scene_match_flow_driver.gd        (+59  / -117)
godot/scripts/core/defeat_continue_visual_projection.gd     (+4   / -4)
```

`defeat_continue_visual_projection.gd` 를 빼지 마라. 씰 2종이 단언하는
**스테이지2 4x4 포털 격자와 528px 젬 행**을 이 파일이 들고 있다.

### (2) 경로 정본 — ★헝크 분리 필수

`godot/scripts/resources/battle_core_texture_paths.gd` 는 상수 4개를 바꾸는데
**두 레인이 섞여 있다.**

| 상수 | 처리 | 사유 |
|---|---|---|
| `CHANCE_GEM_FULL_TEXTURE_PATH` | **채택** | 젬 씰이 요구, 자산 동반 착지 |
| `CHANCE_GEM_BROKEN_TEXTURE_PATH` | **채택** | 같음 |
| `DEFEAT_CONTINUE_BACKDROP_TEXTURE_PATH` | **채택** | 씬 씰이 요구, 자산 동반 착지 |
| `STAGE1_CENTER_BACKGROUND_PATH` | **제외** | 별개 레인(araul flat v2). 그 PNG 는 **미추적**이라 채택하면 GRT-004 가 된다 |

### (3) 자산 3장 + `.import` — 미추적, LFS 대상

```
godot/assets/sprites/hud/chance_gem_hwangyeokjeon_jade_full_imagegen_v2.png    (431KB)
godot/assets/sprites/hud/chance_gem_hwangyeokjeon_jade_broken_imagegen_v2.png  (465KB)
godot/assets/sprites/hud/defeat_continue_backdrop_hwangyeokjeon_imagegen_v1.png (2.17MB)
```

`.import` 짝을 반드시 함께 넣어라. `godot/assets/**/*.png` 는 LFS 대상이므로
인덱스에서 포인터인지 확인하고 첫 64바이트를 보고하라.

### (4) 형제 씰 2종

```
godot/tests/defeat_chance_gems_continue_screen_smoke.gd
godot/tests/defeat_settlement_screen_smoke.gd
```

`2f89fc017` 이 패배 화면 입력 처리기를 `battle_scene_input_controller.gd` 에서
`battle_terminal_screen_input_router.gd` 로 옮겼는데 두 씰이 아직 옛 파일을 단언한다.
갱신본은 워크트리에만 있다. **단독 착지는 불가하다** — 갱신본이 분해된 계속 화면과
조립된 resolver 도 함께 단언하므로 (1)과 같은 커밋이어야 한다.

## 선행 시도가 만든 신규 형제 RED 2건 — 이번에 판정하라

이전 후보에서 새로 빨개진 둘이다. 원인을 지목하고, 이 배치 범위인지 판정하라.

| 신규 RED | 관제탑이 찾은 단서 |
|---|---|
| `reset_for_continue` 뒤 revival beat 미시작 | `godot/scripts/core/defeat_continue_revival_beat_state.gd` 가 **더티**다. 이 배치의 짝인지 확인하라 |
| 스테이지2 승리 시트 8x8 기대와 후보 projection 불일치 | 짝을 관제탑이 찾지 못했다. **무엇이 더 필요한지 보고하라** |

범위를 임의로 넓히지 마라. 필요한 것만 지목해 보고하면 관제탑이 판정한다.

## 요구

1. 격리 트리를 만들고 위 범위를 구성하라. 전수 SHA-256 대조표(본 트리본 기준).
2. **대상 9종 전/후 표**(오너 씰 7 + 형제 씰 2). 잔여는 첫 오류 원문과 소관 레인 명시.
3. 경로 정본 헝크 분리 **적용 후 diff 를 그대로 실어라.** `STAGE1_CENTER_BACKGROUND_PATH` 가
   정말 제외됐는지 관제탑이 눈으로 본다.
4. **자산 실재 반증.** 자산 3장을 빼고 상수만 넣으면 젬 씰의 `FileAccess.file_exists` 가
   RED 가 되는지 확인하고 원복하라.
5. **형제 회귀.** `defeat_*`·`battle_scene_match_flow_*`·`battle_terminal_*` 접두 전수.
   신규 RED 0 을 표로. 위 2건이 남으면 원인과 필요한 짝을 지목하라.
6. **실렌더 캡처 1장.** 패배-계속 화면은 보이는 작업이다. 새 옥 젬과 귀문 배경이
   실제로 그려지는지 기존 윈도우 QA 래퍼로 캡처하라(`-AllowDuringPlay`, BelowNormal, 고유 로그).
   UI-009 로 판정한다.
7. 표준 게이트: 변경 파일 워닝 스캔, 헤드리스 로드, `git diff --check`, 락스텝 352 불변.
8. **격리 브랜치에 커밋하고 tip 을 보고하라.**

## 수용 기준

- 대상 9종 전/후 표, 형제 신규 RED 0(또는 원인·필요 짝 지목).
- 경로 정본 적용 후 diff, `STAGE1_CENTER_BACKGROUND_PATH` 제외 확인.
- 자산 부재 반증 RED→GREEN.
- PNG 3장 LFS 포인터 확인 + 첫 64바이트.
- 실렌더 캡처 1장.

## 보고 형식

범위 대조표 / 9종 전후 표 / 경로 정본 diff / 자산 반증 / 형제 회귀 표 / 캡처 / LFS 보고 / 후보 tip.

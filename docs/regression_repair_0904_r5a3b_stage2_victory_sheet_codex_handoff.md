# 지시문 R5-A3b — 스테이지2 청린귀 v10 4x2 이관 (커밋된 씰 모순 해소)

- 발행: 관제탑 2026-09-04. 기준 HEAD `241e54901` 이후 최신 HEAD.
- 락스텝: **커밋본 352/352**. (359 는 미커밋 메인 WIP 의 목록 파일에만 존재한다. 흡수하지 마라.)
- 격리 워크트리: `D:\codex_tmp\bosspong_r5a3b_<HEAD7>` (브랜치 `codex/r5a3b-stage2-victory-4x2-20260904`).
- 금지: 본 트리 편집·통합·**푸시**. **격리 브랜치에는 커밋하라.**

## ★트리 위생 (9/4 신설 — 발행 후 추가)

- 트리는 **`GIT_LFS_SKIP_SMUDGE=1`** 로 만들어라. 두 씰은 `PlaceholderTexture2D` 와 격자 산술만 쓴다.
- 실렌더 캡처(요구 6)에 필요한 자산만 골라 받아라:
  `git lfs pull --include="godot/assets/sprites/stage2/cheongringwi/stage2_cheongringwi_victory_8f_autosprite_v10_4x2.png"`
  와 그 장면이 실제로 로드하는 나머지(로그의 포인터 오류로 식별). 전체 물질화 금지.
- `.godot` 임포트 캐시를 다른 트리에서 복사하지 마라. 캡처에 필요한 것만 생성되게 두라.
- 트리를 `worktree lock` 하지 마라. 착지 후 관제탑이 삭제한다. 보고에 **트리 크기(GB)** 를 적어라.

## 왜 이 배치인가

R5-A3 착지 후에도 **커밋된 씰 두 개가 같은 함수에 대해 서로 다른 격자를 요구한다.**

| 씰 | stage 2 기대 | 현재 |
|---|---|---|
| `defeat_continue_visual_projection_smoke.gd` | 8x8 | GREEN |
| `defeat_continue_scene_renderer_owner_smoke.gd` | 4x4 | RED |

둘 다 낡았다. **정본은 4x2 다.** 근거는 본 트리 WIP 의
`battle_resources_boss_victory_result_specs_smoke.gd` 가 스테이지 2·3·6 을 한 계약으로 묶는다는 것이다.

```gdscript
2: ".../stage2_cheongringwi_victory_8f_autosprite_v10_4x2.png",
3: ".../stage3_yeonmyo_victory_8f_autosprite_v1_4x2.png",
6: ".../stage6_tetriser_boss_victory_4x2.png",
...
"Stage %d boss victory portal sheet should keep the 4x2 1536x768 handoff size"
"Stage %d continue portal slicer should read the non-square sheet as a 4x2 grid"
```

즉 **모든 보스 승리 시트가 4x2** 이고 continue 포털 슬라이서가 그것을 4x2 로 읽어야 한다.

## ★수정은 분기 삭제다

`defeat_continue_visual_projection.gd` 의 기본값이 **이미 `columns := 4, rows := 2`** 다.
따라서 stage 2 특례를 **지우면** 정본이 된다. 상수를 바꾸는 것이 아니다.

```gdscript
	var columns := 4
	var rows := 2
-	if stage_id == 2:
-		columns = 8
-		rows = 8
-	elif stage_id >= 4 and texture_size.x <= texture_size.y * 1.05:
+	if stage_id >= 4 and texture_size.x <= texture_size.y * 1.05:
		columns = 1
		rows = 1
```

`elif` 를 `if` 로 되돌리는 것을 잊지 마라.

### 관제탑이 계산한 기대값 — 검산하고 쓰라

4x2, `frame_count = 8`, `frame = frame_index % 8`, `row = frame / 4`, `col = frame % 4`.

| 씰 | 호출 | 4x2 결과 |
|---|---|---|
| `defeat_continue_visual_projection_smoke` | `(Vector2(2048,1024), 2, 9)` | **`Rect2(512, 0, 512, 512)`** |
| `defeat_continue_scene_renderer_owner_smoke` | `(standard 400x200, 2, 9)` | **`Rect2(100, 0, 100, 100)`** |

후자는 같은 씰의 stage 1 기대(`(standard, 1, 5)` → `Rect2(100,100,100,100)`)와 같은 격자가 된다.
즉 stage 1 과 stage 2 가 동일 경로가 되는 것이 옳다. 문구도 "4x2" 로 고쳐라.

## 착지 범위

```
M  godot/scripts/resources/battle_boss_sprite_paths.gd        [★헝크 분리]
M  godot/scripts/core/defeat_continue_visual_projection.gd    [분기 삭제]
M  godot/tests/defeat_continue_visual_projection_smoke.gd     [기대값 4x2]
   godot/tests/defeat_continue_scene_renderer_owner_smoke.gd  [클린 — 직접 수정]
M  godot/tests/stage2_boss_idle_sprite_smoke.gd               [상수 이관의 짝]
```

### ★헝크 분리 — `battle_boss_sprite_paths.gd`

이 파일의 WIP 는 **두 스테이지의 보스 시트 세대 이관**을 함께 담고 있다.

- **채택**: `STAGE2_BOSS_*` 8종 → `assets/sprites/stage2/cheongringwi/..._v10_4x2.png`.
  관제탑이 8종 전부 **HEAD 에 커밋돼 있음을 확인했다.** 자산 착지가 필요 없다.
- **제외**: `STAGE3_MENHERA_BOSS_*` 5종. 그 연묘 자산은 **전부 미추적**이다.
  채택하면 GRT-004 가 된다. 별도 배치 A3c 로 분리한다.

`stage2_cheongringwi_frame_metadata.gd` 와 `stage2_cheongringwi_production_manifest.json` 은
이미 커밋·클린이므로 손대지 마라.

## 이번에 GREEN 이 되지 않는 것 — 미리 못 박는다

`battle_resources_boss_victory_result_specs_smoke.gd` 는 스테이지 2·3·6 을 한 계약으로 묶으므로
**스테이지 3 연묘가 착지하기 전에는 GREEN 이 될 수 없다.** 이 배치에 넣지 말고,
RED 로 남는 것을 보고서에 사유와 함께 기록하라. 이것으로 반려하지 않는다.

## 요구

1. 격리 트리를 만들고 위 5파일을 구성하라. 전수 SHA-256 대조표(본 트리본 기준, 직접 수정분은 명시).
2. **전/후 표.** 최소 대상은 다음 네 종이다.
   - `defeat_continue_visual_projection_smoke` — GREEN 유지(기대값 갱신 후)
   - `defeat_continue_scene_renderer_owner_smoke` — RED → **GREEN**
   - `stage2_boss_idle_sprite_smoke` — RED → GREEN 여부
   - `battle_resources_boss_victory_result_specs_smoke` — RED 유지(사유 기록)
3. **반증 레그.** 분기 삭제를 되돌리면 `scene_renderer_owner` 가 다시 RED 가 되는지 확인하고 원복하라.
4. **헝크 분리 적용 후 diff 를 그대로 실어라.** `STAGE3_MENHERA_BOSS_*` 5종이 정말 빠졌는지 관제탑이 눈으로 본다.
5. **형제 회귀.** `stage2_*` 전수 + `defeat_*` 전수 + 보스 스프라이트/시트 계약 씰. 신규 RED 0 을 표로.
   R5-A1 이 남긴 stage2 잔여 RED 8종 중 몇 개가 이 배치로 닫히는지 표에 포함하라.
6. **실렌더 캡처 1장.** 스테이지2 승리/패배 화면이 v10 청린귀 시트로 정상 재생되는지
   기존 윈도우 QA 래퍼로 확인하라(`-AllowDuringPlay`, BelowNormal, 고유 로그).
   프레임이 잘리거나 어긋나면 좌표까지 지명하라.
7. 표준 게이트: 변경 파일 워닝 스캔, 헤드리스 로드, `git diff --check`, 락스텝 **352** 불변.
8. **격리 브랜치에 커밋하고 tip 을 보고하라.**

## 수용 기준

- `scene_renderer_owner` RED → GREEN, `visual_projection_smoke` GREEN 유지.
- 분기 삭제 반증 RED→GREEN.
- 헝크 분리 적용 후 diff, STAGE3 5종 부재 확인.
- 형제 신규 RED 0, A1 잔여 8종의 변화 표.
- 실렌더 캡처 1장.

## 보고 형식

범위 대조표 / 전후 표 / 반증 / 헝크 diff / 형제 회귀 표 / 캡처 / 후보 tip.

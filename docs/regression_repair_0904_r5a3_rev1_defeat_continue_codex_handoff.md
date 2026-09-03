# 지시문 R5-A3 수정1 — 격자 헝크 제외. 스테이지2 승리 시트는 3세대 표류다

- 발행: 관제탑 2026-09-04. 기준 HEAD 는 R5-A1·R5-A2 착지 이후 최신.
- **선행 후보 위에서 이어가라.** 브랜치 `codex/r5a3-defeat-continue-20260904`, tip `1066acd7a`.
- 금지: 본 트리 편집·통합·**푸시**. **격리 브랜치에는 커밋하라.**
- 정정: CI 집중 목록은 **359/359** 다. 이전 지시문의 352 는 낡은 값이다.

## 후보는 대부분 옳다. 한 헝크만 문제다

9/9 GREEN, 자산 부재 반증, `STAGE1_CENTER_BACKGROUND_PATH` 제외, LFS 포인터,
Vulkan 4상태 캡처까지 요구를 모두 채웠다. 착지를 막는 것은 **한 곳**이다.

`defeat_continue_visual_projection.gd` 의 `stage_id == 2` 격자 변경
(`columns = 8, rows = 8` → `4, 4`)이 **커밋된 씰 하나를 GREEN 에서 RED 로 만든다.**

```
기준선 r2_full1623 438행: defeat_continue_visual_projection_smoke = PASS
그 씰(HEAD 판) 50행: get_boss_victory_source_rect(Vector2(4096,4096), 2, 9)
                       == Rect2(512,512,512,512)   "8x8 grid"
```

## ★관제탑이 찾은 진짜 문제 — 커밋된 씰 둘이 서로 모순이다

같은 함수에 대해 **커밋된 씰 두 개가 다른 격자를 요구한다.**

| 씰 | 상태 | stage 2 기대 |
|---|---|---|
| `defeat_continue_visual_projection_smoke.gd:50` | HEAD 판 | **8x8** (4096²) |
| `defeat_continue_scene_renderer_owner_smoke.gd:27` | 클린·커밋됨 | **4x4** ("4x4 Cheongringwi frame projection") |

HEAD 에서는 전자가 GREEN, 후자가 RED 다. 후보는 그걸 뒤집을 뿐 모순을 풀지 않는다.

### 그리고 두 씰 다 낡았다 — 정본은 4x2 다

본 트리 WIP 가 이미 세 번째 세대로 갔다.

| 세대 | 자산 | 치수 | 격자 | 상태 |
|---|---|---|---|---|
| 구 | `stage2_boss_victory_hop_autosprite_v1_64f.png` | 4096² | 8x8 | HEAD 경로 상수가 가리킴 |
| 중간(폐기) | `stage2_cheongringwi_victory_autosprite_v4_smooth_cel_16f.png` | 2048² | 4x4 | **후보가 집은 세대** |
| **정본** | `stage2_cheongringwi_victory_8f_autosprite_v10_4x2.png` | **2048x1024** | **4x2** | 이미 tracked·clean |

`battle_boss_sprite_paths.gd` 의 `STAGE2_BOSS_VICTORY_PATH` 는 본 트리 WIP 에서
이미 v10 4x2 를 가리킨다. 즉 **후보의 4x4 는 폐기 세대다.**

## 요구

1. **격자 헝크를 제외하라.** `defeat_continue_visual_projection.gd` 에서 `columns = 8 / rows = 8`
   두 줄은 **HEAD 그대로 둔다.**
2. **나머지 두 헝크는 채택하라.**
   - 4행 주석 갱신.
   - 162행 젬 행 `540.0 → 528.0`. 이것은 `defeat_continue_gem_renderer_owner_smoke.gd:29-31`
     이 `Vector2(518.4, 528.0)` 등으로 단언하므로 **반드시 필요하다.**
3. **전/후 표를 다시 내라.** 예상 결과는 다음이다. 다르면 그대로 보고하라.
   - 목표 9종 중 **8종 GREEN**.
   - `defeat_continue_scene_renderer_owner_smoke` 는 **RED 로 남는다**(4x4 를 요구하는데 HEAD 는 8x8).
     이것은 기준선에서도 RED 였으므로 **신규 회귀가 아니다.** 그대로 두고 보고만 하라.
   - `defeat_continue_visual_projection_smoke` 는 **GREEN 유지**.
4. **인접 회귀 재확인.** `defeat_*`·`battle_terminal_*`·match-flow 소비자 전수.
   신규 RED 0 을 표로. R5-A2 착지 이후이므로 terminal overlay 2종은 이미 GREEN 일 것이다.
5. `defeat_continue_revival_beat_state_smoke` 는 **이 배치 범위 밖**이다.
   테스트가 옛 screen 내부 API 를 기대하는 것이 맞는지, 아니면 production 이 옳은지
   **판정만 하고 고치지 마라.** 근거와 함께 보고하라.
6. 표준 게이트: 변경 파일 워닝 스캔, 헤드리스 로드, `git diff --check`, 락스텝 **359** 불변.
7. **격리 브랜치에 커밋하고 tip 을 보고하라.**

## 후속 배치 예고 (이번엔 하지 말 것)

스테이지2 승리 시트 v10 4x2 이관을 **A3b 로 별도 발주한다.** 구성은 다음이 될 것이다.
이 배치에서 미리 손대지 마라.

```
godot/scripts/resources/battle_boss_sprite_paths.gd        STAGE2_BOSS_VICTORY_PATH -> v10 4x2 (더티)
godot/scripts/core/defeat_continue_visual_projection.gd    stage_id == 2 -> columns 4 / rows 2
godot/tests/defeat_continue_visual_projection_smoke.gd     기대값 -> 4x2 (더티)
godot/tests/defeat_continue_scene_renderer_owner_smoke.gd  기대값 -> 4x2 (현재 클린)
```

v10 자산은 이미 tracked·clean 이므로 자산 착지는 불필요하다.

## 수용 기준

- 격자 두 줄이 HEAD 그대로인지 **적용 후 diff 로 확인.**
- 목표 9종 전/후 표(8 GREEN + scene_renderer 잔여 RED 사유).
- `defeat_continue_visual_projection_smoke` GREEN 유지 확인.
- 인접 전수 신규 RED 0.
- revival beat 판정(수정 금지, 근거만).

## 보고 형식

적용 후 diff / 9종 전후 표 / projection 씰 GREEN 확인 / 인접 회귀 표 / revival beat 판정 / 후보 tip.

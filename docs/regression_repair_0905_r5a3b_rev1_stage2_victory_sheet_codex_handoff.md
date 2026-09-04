# 지시문 R5-A3b 수정1 — 결과 연출 프레임 상수 4줄 동반 (5파일 → 6파일)

> **★관제탑 정정(2026-09-05, 발행 직후):** 이 지시문의 핵심 요구(4줄 동반)는 **틀렸다.** 세션의 실렌더 캡처가
> 반증했다. 결과 포즈는 `stage2_boss_actor_renderer` 가 **자체 하드코딩한 64f 시트**(`:14,476`)를
> `battle_draw_actor_result_context` 의 프레임 수로 돌리므로, 상수를 8 로 줄이면 64칸 중 **첫 8칸만 반복**한다.
> continue 화면은 `defeat_continue_scene_renderer.gd:138` 의 `elapsed_sec / 0.12` 로 독립 타이밍이라 그 상수를 쓰지 않는다.
> 따라서 **원래 5파일 후보 `7fc75d1c1` 이 옳았고 그것을 착지했다.** 4줄 커밋 `f5401ece2` 는 브랜치에 남겨
> 전투 렌더러 v10 전환(A3c-battle: `stage2_boss_actor_renderer` +179/-161 WIP 와 짝)에서 쓴다.
> 아래 본문은 기록으로만 남긴다. 이 문서를 근거로 4줄을 착지하지 말 것.

- 발행: 관제탑 2026-09-05. 기준 HEAD 는 발행 시점 최신. 락스텝은 **커밋본 기준 불변**(숫자 명시 안 함).
- **선행 후보 위에서 이어가라.** 브랜치 `codex/r5a3b-stage2-victory-4x2-20260904`, tip `7fc75d1c1`.
- 금지: 본 트리 편집·통합·**푸시**. **격리 브랜치에는 커밋하라.** 트리 위생 규칙(skip-smudge·캐시 복사 금지·lock 금지) 유지.

## 수용 보류가 옳았다 — 관제탑이 그 표를 따라가 원자를 확정했다

보고서의 "범위 밖 파일" 표가 정확했다. 관제탑이 소비자 사슬을 끝까지 따라간 결과:

| 확인 | 결과 |
|---|---|
| `stage2_boss_actor_renderer.gd` (전투 중) | **자체 하드코딩 경로**(`_64f.png`, 14~15행)라 `BattleBossSpritePaths` 상수를 읽지 않는다. 이번 경로 교체에 **무영향**. v10 전환은 별도 배치(A3c-battle) |
| `battle_resources.gd:208-209, 618-619` | `STAGE2_BOSS_VICTORY/DEFEAT_PATH` 를 결과 화면 `boss_victory_specs` 에 넘긴다. **이것이 실제 소비자** |
| `victory_loot_phase_state.gd:118-119` | HEAD 에 **이미 `BOSS_STAGE2_DEFEAT_FRAME_SPEED := 0.100 / COUNT := 8`** — v10 8f 계약이 커밋돼 있다 |
| `battle_draw_actor_result_context.gd:13-16` | **아직 64f / 0.040·0.025** — 위 오너와 어긋난다. 8f 시트를 8바퀴 빨리 돌린다 |

즉 후보 5파일은 옳고, **`battle_draw_actor_result_context.gd` 의 stage2 상수 4줄**이 빠진 것뿐이다.
씰은 전후 모두 RED 라 이 불일치를 못 잡는다. 그래서 캡처가 필요하다.

## 추가할 헝크 — 정확히 이 4줄만

본 트리 WIP(+8/-5)에는 헝크가 둘이다. **첫 번째만** 채택한다.

```gdscript
-const BOSS_STAGE2_VICTORY_FRAME_SPEED := 0.040
-const BOSS_STAGE2_VICTORY_FRAME_COUNT := 64
-const BOSS_STAGE2_DEFEAT_FRAME_SPEED := 0.025
-const BOSS_STAGE2_DEFEAT_FRAME_COUNT := 64
+const BOSS_STAGE2_VICTORY_FRAME_SPEED := 0.160
+const BOSS_STAGE2_VICTORY_FRAME_COUNT := 8
+const BOSS_STAGE2_DEFEAT_FRAME_SPEED := 0.100
+const BOSS_STAGE2_DEFEAT_FRAME_COUNT := 8
```

**제외**: 같은 파일의 두 번째 헝크(`SCOREBOARD_TOTAL_DURATION` → `SCOREBOARD_FINAL_VICTORY_TOTAL_DURATION` +
`get_total_duration()`). 스코어보드 지속시간 레인이다. 의존 상수는 HEAD 에 있어 파스는 안 깨지지만 이 배치가 아니다.

수치 근거: 8f × 0.160s = 1.28s(승리), 8f × 0.100s = 0.80s(패배) — `victory_loot_phase_state.gd` 의 커밋된 값과 동일 계열.

## 요구

1. 위 4줄 헝크를 별도 커밋으로 얹어라. `git diff --name-only <base>..<tip>` 이 정확히 6파일임을 보여라.
2. **씰 재확인**: continue 2종 GREEN 유지 + `victory_loot_phase_state_smoke` 전/후(기준선 RED — 신규 회귀 아님, 변화만 기록).
   `BOSS_STAGE2_*` 를 수치로 단언하는 씰은 관제탑이 찾지 못했다. 발견하면 보고하라.
3. **실렌더 캡처 — 이번 배치의 핵심 증거.** 스테이지2 **승리 결과 화면**(전투 종료 직후 보스 승리 연출)을 실창에서
   캡처하라. 8프레임이 **한 바퀴 1.28초**로 재생되는지(64f 상수였다면 8바퀴·2.56초) 프레임 시각 표로 보여라.
   `defeat_continue_scene_render_capture_smoke` 기반 도구를 재사용해도 된다. `-AllowDuringPlay`, BelowNormal, 고유 로그.
4. `stage2_boss_actor_renderer` 는 **건드리지 마라.** 자체 64f 시트로 자기완결이다. v10 전환은 A3c-battle 로 분리한다.
5. 표준 게이트(변경 파일 워닝 스캔, `git diff --check`). 헤드리스 로드 포인터 오류는 환경 분리.
6. **격리 브랜치에 커밋하고 tip 을 보고하라.** 트리 크기(GB)도.

## 수용 기준

- 6파일 정확, 4줄 헝크만 추가(스코어보드 헝크 부재 확인).
- continue 2종 GREEN 유지, 신규 RED 0.
- 승리 결과 화면 캡처 + 8프레임 1바퀴 타이밍 표.

## 보고 형식

6파일 diff 목록 / 4줄 헝크 diff / 씰 전후 / 캡처·타이밍 표 / 트리 크기 / 후보 tip.

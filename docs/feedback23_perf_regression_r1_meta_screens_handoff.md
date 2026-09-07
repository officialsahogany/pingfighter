# 지시문 FB23 성능 회귀 R1 — 지도·보상·승리 연출 화면의 프레임 비용 회귀 (9/5 실판 0.4ms → 9/7 실판 75ms)

발행 2026-09-07 (관제탑 Claude, 배치 F 레인). 대상 = FB23-C(Codex)·FB23-D(Codex imagegen 크롬)·FB23-E(Claude 절차 FX) 착지분 소유 세션.
증거 = 사용자 실판 로그 `D:\tmp\stutter_audit_0902\live_play_20260907_1019\godot.log`(에디터 F5, 실제 로드아웃, LOG+SAMPLES ON, HEAD b667ec4ef 이후),
대조 = `D:\tmp\stutter_audit_0902\live_play_20260905_1237\godot.log`(9/5 실판).

## 0. 관측 (2초 창 최대값, ms)

| 라벨 | 9/5 실판 | 9/7 실판 | 화면 |
|---|---:|---:|---|
| `draw.scene.tower_fullscreen_map` | 0.4 | **75.4** | 전체화면 성곽 지도(층 제목 리빌 포함) |
| `draw.scene.tower_reward_pick` | 0.1 | **139.7** | 보상 카드 선택 |
| `draw.scene.reward_external_modal` | 없음 | 46.5 | 보상 외부 모달 |
| `physics.scoreboard_result.victory_presentation` (`prepare_tower` 67.4) | 없음 | 67.5 | 승리 연출 진입 |
| `process.frame.defeat_chance_gems_continue` | 46.1 | 32.4 | 패배 구슬 계속 |
| 부트 `17…12_tower_ascent_runtime.new_run_map.prepare` | 없음 | 125.2 | 새 런 첫 지도 준비(FB23-C) |

전투 랠리 창은 S1~4 더블링 7.0 / 8.6 / 6.9 / 6.1% 로 수용 기준 안이며, 더블링 창의 대부분이 위 메타 화면과 디버그 오버레이(`draw.overlay.perk_debug` 6~16ms,
디버그 피커 첫 호출 74ms)였다. 지도 화면 75ms = 약 13fps, 보상 화면 140ms = 약 7fps 로 사용자가 직접 보는 화면이다.
9/5 이후 이 화면의 드로우 오너를 만진 커밋: `d00438a62`(FB23-E 층 제목 등장 모션 먹 번짐·금박 원호), `d7f427670`(FB23-D 초식 교체 두루마리 크롬·층 제목
명판/인장/구름), `b1f90ecce`(FB23-C 새 런 첫 지도 진입), `f782c17ff`(UI-007 노드 모달 버튼 크롬). 어느 커밋이 얼마인지는 미확정 — 하위 라벨이 없다.

## 1. 요구

1. **하위 라벨 먼저.** `draw.scene.tower_fullscreen_map`·`draw.scene.tower_reward_pick`·`reward_external_modal` 안에 오너별 하위 라벨(크롬 blit·명판·인장·구름·
   먹 번짐·금박 원호·카드 바탕/테두리·버튼 크롬·텍스트)을 넣고, 실판 로그 또는 지도/보상 하네스(기존 `tower_ascent_map_overlay_render_smoke:568` 예산·
   `stutter_f_reward_perf_probe`)로 각 ms 를 표로. 커밋 단위 역픽스처(각 착지분 OFF)로 어느 착지가 몇 ms 인지 분리.
2. **수리.** 매 프레임 재생성/재삼각분할/재래핑을 정적 캐시·베이크로(GRT-043 상시-가시성 × 프리미엄 드로우, GRT-066 draw_colored_polygon 호출당 삼각분할,
   GRT-057 크롬 뒤 평면 rect). 픽셀 동일(RGBA 0) 또는 승인된 차이 명시. 지도 화면 프레임 ≤ 8ms, 보상 화면 ≤ 8ms(카드 3장), 승리 연출 진입 ≤ 8ms,
   부트 `new_run_map.prepare` 는 24ms 협력식으로 분할.
3. **씰.** 지도·보상 예산 스모크 락스텝 갱신 + 역픽스처 RED + 실창 캡처 전·후 동일.
4. `defeat_chance_gems_continue` 32ms 는 9/5 에도 있던 기존 비용 — 주인 지목만(수리는 별건).

## 2. 하지 말 것

그림을 줄여 기준을 맞추지 말 것(사용자 승인 없는 시각 변경 금지). 배치 F 측정 레인 프로토콜 준수(플래그 있으면 대기). 본 트리 편집 금지, 격리 브랜치 커밋, 착지는 관제탑.

## 3. 회신

전·후 표(라벨별 ms, 커밋별 기여), 캡처 쌍, 게이트 최종 라인. 확정/유예/차단/미검증.

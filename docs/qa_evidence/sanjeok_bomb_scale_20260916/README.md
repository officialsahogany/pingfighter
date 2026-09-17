# SB-1 산적 화약탄 FX 호스트 균일 배율 — Vulkan 캡처 증거 (2026-09-16)

지시문: `docs/sanjeok_bomb_fx_host_scale_directive_2026_09_16.md`. 실행:
`godot/tools/run_sanjeok_bomb_scale_vulkan_qa.ps1 -Resolutions @('1334x750','2020x1246') -Tag sb1`
(격리 트리 `C:/codex_gate_trees/fb25_e3_fx_20260913`, 텍스처는 `--source-dir` 본 트리 원본 PNG 주입, sha256 은 receipt).

production 진입점 그대로: `tower_sanjeok_bomb_state.update` 로 실제 투척·착탄·폭발, `tower_sanjeok_bomb_renderer.draw`
→ `tower_sanjeok_bomb_fx_host.sync`. 1334×750 전장, 픽스처 플레이어 중심 = 착탄점 (380, 375).
판정 = 호스트 유/무 캡처 차분의 bbox.

| 뷰 | render_scale | 폭발 원 bbox | 지름비 w/h | 신관 링 비 | 투사체 비 (아이콘 알파 bbox 비 0.817) | 옛 scale 강제 반증 비 |
|---|---|---|---|---|---|---|
| 1334x750 | 1.000 | (234,228) 293×294 | **0.997** | 1.000 | 0.816 | **1.748** (scale (1.755, 1.0)) |
| 2020x1246 | 1.514 | (354,401) 444×444 | **1.000** | 0.998 | 0.807 | **1.755** (scale (2.658, 1.514)) |

- `sb1_flight_*.png`: 비행 중(t=0.5, 회전 360°) 42px 폭탄 아이콘 + 착탄점 신관 링. 링은 원, 아이콘은 원본 비율.
- `sb1_explosion_*.png`: 폭발 elapsed 2프레임(화염 링 = 반지름 133 만원). 원.
- `sb1_explosion_legacy_scale_1334x750.png`: 같은 실행 안에서 옛 `game_size / (760, 750)` scale 을 강제한 반증.
  폭발이 가로 1.755배 타원으로 늘어나고 착탄점(파란 픽스처 패들)에서 오른쪽으로 밀려난다 = 실플레이 10차 증상
  ("아이콘 찌그러짐" + "표시 범위 ≠ 적용 범위") 재현. 지표가 공허하지 않음을 같은 캡처 경로로 증명.
- 씰: `godot/tests/tower_sanjeok_bomb_scale_smoke.gd` (82 assertions). 반증 `SANJEOK_BOMB_SCALE_REVERSE=nonuniform` 16 RED,
  `=clip760` 9 RED, 스냅샷 sync() 본문 임시 복귀 20 RED.

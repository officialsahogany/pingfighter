# 피드백25 배치 A rev1 — 후보 `8f7dfeab4` 판정: A1 통과 · A2 아이콘 실루엣 측정의 프리웜 비용 반송 (Codex)

발행: 관제탑 2026-09-13. 후보 `codex/fb25-a-swap-socket-20260913` tip `8f7dfeab4`(기준 `d3a6ea523`), 보고 `docs/feedback25_a_implementation_report.md`.
같은 브랜치·같은 워크트리(`E:/codex_tmp/bosspong_dc1_d29d8843f_20260913`)에 **후속 커밋**으로 수리하고 SHA 보고. 본 트리 편집·통합·푸시 금지. 착지는 관제탑.

## 판정

- **A1 통과**: 4K 캡처(`a1_3840x2160_n7_select1/hover/cancel_zoom`) 육안 확인 — D2 두루마리·소켓 카드 7장 1행, 융합 이름 2줄, 선택/호버 = 알파 스프레드,
  통일 버튼 35% 걸침. 코드: 모델 동일성 캐시(`tower_reward_pick_state._build_mugong_replace_modal_model`)와 드로어 `prepare` 재사용, `two_line_layout` 의 `lines[0]`
  경로, `_draw_tower_reward_modal_button` 7인자(시그니처 9) 확인. 오버레이 접촉 +14/−1(헝크 3, 각 ≤10줄) 규칙 준수.
- **A2 시각 통과**: `a2_3840x2160_before/after` — 한지 원판이 창을 채우고 4종 편차 0. 소켓 창 실측 `[55,837)×[36,794)` 수용.
- **A2 반송 1건 — 프리웜 비용(GRT-003/042)**: 관제탑이 후보 트리에서 실측(`_build_prewarm_asset_jobs()` 의 `source` 잡 394개 중 텍스처 있는 180개에
  `_measure_icon_content` 호출): **총 2,835ms, 평균 15.8ms, 최대 131.9ms(`soldier_unlock_suicide_drone`, 1254² 소스 18장)**. 크기 분포 256² 114·128² 27·1254² 18·512² 7·64² 13·32² 1.
  `prewarm_assets_step` 의 스텝 예산은 `PREWARM_ASSET_TIME_BUDGET_USEC 4000`(4ms) 인데 잡 하나가 그 30배를 먹어 로딩 중 프레임 스톨(132ms = 60fps 8프레임)이
  생기고, 부트 프리웜 총량이 +2.8s 늘어난다. 원인 = GDScript 픽셀 루프(`for pixel in range(w*h)` + `%`·`PackedByteArray` 인덱싱, 1254² = 157만 회).
  보고서는 "draw 는 캐시 조회만" 이라 했고 그건 맞지만 프리웜 측 비용을 재지 않았다.

## R1 — 측정을 C++ 경로로 (필수)

1. `_measure_icon_content` 의 픽셀 루프를 제거하고 둘 중 하나로: (a) `Image.get_used_rect()`(엔진 C++, alpha>0 bbox) — 소프트 매트 프린지(alpha 1~24)가
   포함돼 비율이 최대 1~2px/256 만큼 커질 수 있으나 채움 0.97 목표에 무의미; (b) 임계 24 의미를 지키려면 `image.resize(64, 64, INTERPOLATE_BILINEAR)` 뒤 4,096픽셀만
   루프(≈1ms). 관제탑 권고 = (a) + region 크롭은 `get_region` 그대로. 압축 텍스처 `decompress()` 는 유지(프리웜 전용).
2. 1254² 급 소스는 측정 전에 `resize` 로 256 이하로 줄여도 된다(bbox 비율만 필요). `get_image()` 자체가 GPU 리드백일 수 있으니 텍스처 종류별 비용을 보고에 적어라
   (CompressedTexture2D 는 CPU 이미지 보유 → 리드백 없음).
3. **예산 씰**(`fb25_a_owned_socket_icon_fill_smoke` 확장): 실제 `_build_prewarm_asset_jobs()` 의 source 잡 전수를 측정해 **아이콘당 ≤ 2ms(최대), 총 ≤ 250ms** 단언
   + 측정 횟수 == 텍스처 있는 source 잡 수(중복 0). 헤드리스 수치는 실창보다 느릴 수 있으니 상한은 헤드리스 기준으로 잡되 실창 수치도 보고. 역방향: 루프 구현 사본에서 RED
   (1254² 1장만으로도 2ms 초과).
4. 스텝 예산 계약: 측정이 들어간 뒤에도 `prewarm_assets_step(4000)` 이 잡 1개당 4ms 를 넘기지 않는지(최대 잡 시간) 같은 씰에서 단언.

## R2 — 확인만 (수정 없이 보고)

- `prepare_fusion_pair_icon` 안의 측정이 드로우 핫패스에서 호출되는 경로가 0 인지(합성은 엔트리 빌드/씬 구성 소유) 호출자 목록으로 확인.
- 보상 소켓(`icon_rect`)에도 정규화가 들어갔다 — `a2_reward_before/after` 승인. 유지.

## 보고
R1 diff 요지, 측정 방식 (a)/(b), 씰 정/역 라인(예산 수치 표: 헤드리스·실창), 후속 커밋 SHA. 캡처 재촬영 불필요(픽셀 불변이면 `a2_*` 해시 동일 확인 1줄).

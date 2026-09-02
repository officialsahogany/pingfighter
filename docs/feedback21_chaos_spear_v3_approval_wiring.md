# 피드백21 혼천흑창 3장 승인 + 배선 지시 (진법 v3 · 수묵 파열 v3 · 흑철 장창 v2)

승인: 2026-09-02 관제탑. 후보 tip `b1a6b0fc3`(브랜치 `codex/feedback20-dc-serin-chosik-20260902`).
검토판 `feedback21_chaos_spear_v3_dark_preview.png` · `_v3_v1_overlay_compare.png` ·
`_v3_impact_in_engine_add_preview.png`.

## 판정

| 조각 | 파일 | 판정 |
| --- | --- | --- |
| 진법 원반 | `viper_chaos_glyph_imagegen_v3.png` | **승인**. 중심 투명 이중 링, 자색 붓획 띠, 고동빛 가는 호, 팔방 점. 동양 진법으로 읽힘 |
| 수묵 파열 | `viper_chaos_impact_burst_imagegen_v3.png` | **승인**. 무채색 0, 어두운 자색 먹 + 마젠타 코어. ADD 합성 프리뷰에서도 형태 유지 |
| 흑철 장창 | `viper_chaos_spear_silhouette_imagegen_v2.png` | 1차에서 승인(재생성 없음) |

세 장 모두 v1 오버레이에서 앵커·지름·창끝 x 일치. `trail`·`cracks`·블랙홀은 그대로.

## 배선 (같은 브랜치 후속 커밋)

1. 승격: 세 파일을 `godot/assets/sprites/characters/viper/chaos_spear/` 에 후보 파일명 그대로
   (`_imagegen_v3` 둘, `_imagegen_v2` 하나) 두고 `.import` 는 형제 v1 정책 복제. 실바이트로 커밋(LFS
   규칙에 걸리면 형제 v1 과 동일 취급인지 README 에 명시). v1 파일은 삭제하지 말고 남긴다(롤백 비용 0).
2. `viper_chaos_spear_fx_host.gd` const 3건만 교체: `GLYPH_TEXTURE_PATH`·`IMPACT_BURST_TEXTURE_PATH`·
   `SPEAR_TEXTURE_PATH`. 정적 캐시·프리웜·`_make_texture_layer_material()` 등 로더/합성 구조는 무변경.
3. 씰(기존 `feedback20_dc2_dc3_art_wiring_smoke` 확장 또는 형제 신설 후 CI/pre-push 락스텝 등재):
   SHA-256 핀 3건(manifest_v3 값) + 형상 1024² + const 경로 일치 + `draw_chaos_startup` /
   `draw_chaos_impact` / `draw_chaos_spear` 픽셀 씰(lit > 0, 역방향 RED) + **블랙홀 불변 씰 유지**
   (`feedback21_blackhole_invariance_smoke` GREEN 그대로).
4. Vulkan 실창 캡처 3장: 발동(진법+창), 비행(창+트레일), 꽂힘(파열+진법). 캡처는
   `docs/art_candidates/feedback21_chaos_spear/qa/` 에 두고 README 에 판정 메모.
5. 표준 게이트 전체(집중 스모크+역방향 RED, touched 경고 스캔 0, headless load 는 기준선 RED 사유
   그대로 기록, `git diff --check`). 후속 커밋 tip 회신. 착지는 관제탑이 한다.

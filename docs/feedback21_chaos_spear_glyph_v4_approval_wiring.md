# 피드백21 진법 v4 승인 + 배선 지시 (혼천흑창 진법 v3 → v4)

승인: 2026-09-03 관제탑. 후보 `docs/art_candidates/feedback21_chaos_spear/viper_chaos_glyph_imagegen_v4.png`(DC 워크트리
미커밋분을 관제탑이 회수 커밋). 검토판 `feedback21_chaos_spear_glyph_v1_v3_v4_compare.png`·`_100px.png`.
대상: 새 격리 세션 `codex/feedback21-glyph-v4-wiring-20260903`(기준 = 현재 HEAD, 후보 착지 후).

## 판정

v1 을 겹 단위로 치환한 요구가 그대로 구현됐다. 바깥 고동금 전서·부적 획 띠, 중간 자색 뇌문·운문 띠, 안쪽 팔방위 인장 8개 +
방사 붓획, 중앙 8각 먹 붓획 성문 + 마젠타 코어 + 태극 암시, 먹 튐 필라멘트. 100px 축소에서 v1 과 같은 복잡도로 읽힌다(v3 는
띠 두 줄). 점유 박스 920×902 vs v1 908×908(±1.3%) 계약 충족. **승인.** v3 "원형 띠" 반려 사유 해소.

## 배선

1. `godot/assets/sprites/characters/viper/chaos_spear/viper_chaos_glyph_imagegen_v4.png` 로 승격(형제 v3 `.import` 정책 복제,
   LFS 규칙 형제와 동일). v1·v3 파일은 보존.
2. `viper_chaos_spear_fx_host.gd` 의 `GLYPH_TEXTURE_PATH` 만 v4 로. 로더·프리웜·합성 구조 무변경.
3. `feedback21_chaos_spear_approved_art_wiring_smoke` 의 glyph SHA-256 핀을 manifest_v4 값으로, lit 기대값 재측정. 파열 v3·창 v2
   핀 불변. 블랙홀 불변 씰 GREEN 유지. 역방향 RED = v3 경로 사본.
4. Vulkan 실창 캡처 2장(발동: 진법+창 / 꽂힘: 파열+진법) `docs/art_candidates/feedback21_chaos_spear/qa/` 에 v4 접미로.
5. 표준 게이트 후 tip 회신.

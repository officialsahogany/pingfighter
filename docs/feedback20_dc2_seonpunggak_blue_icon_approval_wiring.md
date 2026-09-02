# 선풍각 청색 아이콘 v1 승인 + 배선 지시

승인: 2026-09-02 관제탑. 후보 커밋 `b1b1dea35`(브랜치 `codex/feedback20-dc-serin-chosik-20260902`),
`docs/art_candidates/feedback20_serin_chosik_icons/seonpunggak_skill_orb_imagegen_v1_candidate_256.png`.

## 판정

파랑·시안 회오리 + 세린 발차기 실루엣. 32px×4 비교판에서 무영발(자색)·자하공인(자색)과 즉시 구분된다. 보라 0·
마젠타 0 계약 충족. 오브 프레임·실루엣 크기는 현행 3종과 동일 계열. **승인.**

## 배선 (같은 브랜치 후속 커밋)

1. `godot/assets/sprites/skills/viper_shadow_step_skill_orb.png` 를 후보 256² 정리본으로 교체(LFS 규칙 형제와 동일,
   작업트리 실바이트·인덱스 포인터). 파일명·런타임 경로 불변.
2. `feedback20_dc2_dc3_art_wiring_smoke` 의 shadow_step SHA-256 핀을 manifest_seonpunggak_v1 값으로 갱신, 무영발·
   자하공인 핀은 불변. 팔레트 씰 1개 추가: 선풍각 아이콘의 자색/마젠타 우세 픽셀 0, 청색 우세 픽셀 ≥ 30%(역방향 RED =
   무영발 아이콘을 넣은 사본).
3. 실창 캡처 1장: 캐릭터 선택 툴팁 또는 비급에서 선풍각·무영발·자하공인 세 아이콘이 나란히 보이는 화면.
4. 표준 게이트 후 tip 회신(진법 v4 미커밋 작업과 섞지 말 것).

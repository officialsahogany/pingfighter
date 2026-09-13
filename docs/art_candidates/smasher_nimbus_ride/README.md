# 근두운비행 오브 후보

imagegen 원본 후보 v1은 NR-1 rev1(`7af2aa238`)에서 승인되었습니다. 원본은 보존하고 아래 정규화본을 런타임에 적용했습니다.

- 파일: `smasher_nimbus_ride_skill_orb_candidate_v1.png`
- 생성: Codex 내장 imagegen, 2026-09-14.
- 참조: `godot/assets/sprites/skills/smasher_wheel_skill_orb.png`의 금색 원형 프레임과 밝은 하늘색 계열.
- 요청: 소용돌이 흰 구름 한 덩이와 위로 튀는 두 줄기 바람. 사람 실루엣, 글자, 숫자 없이 투명 배경의 오브.
- 원본: RGBA 1254×1254, alpha 0–255. SHA-256 `22871ac6a9d8d4e8c86ccb8f5733b851848ccf1ecfa8c604afe6422370c49fc7`.
- 런타임: `res://assets/sprites/skills/smasher_nimbus_ride_skill_orb.png`, RGBA 512×512.
- 풍운천선무의 `skill_orb_texture_normalizer.gd`와 같은 crop zoom 1.22, inner fill 0.95, 중심 원형 alpha 마스크를 512px에서 오프라인 적용했습니다. LANCZOS 625px 확대 → 중앙 512px 크롭 → 486px 축소 → 512px 중앙 배치 → 반지름 255px 바깥 alpha 0. 새 그림 생성이나 재도색은 없습니다.
- 결과 alpha bbox `(13, 13, 499, 499)`, 모서리 alpha 0. SHA-256 `342a03e6ca13f648e03dd8238f67b50548b8a7e1feb7447bd84445c633565cfa`.
- 격리 Godot 에디터의 재임포트로 `.import`와 ctex를 물질화했습니다. HUD 오브·런타임 mini·`unlock_nimbus_ride`가 승인 PNG를 소비합니다.

생성 프롬프트 요지: Korean fantasy game skill orb matching the supplied circular gold frame; one compact swirling white cloud, exactly two upward wind streaks, brighter pale sky blue and white palette, no human, no text, transparent outside the orb, readable at HUD size.

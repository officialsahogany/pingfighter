# 피드백20 DC-2 세린 기본 초식 아이콘 후보

상태: `approval_pending`. 이름은 확정됐지만 아이콘 아트는 아직 런타임에 배선하지 않았다.

## 확정 이름과 후보

- `shadow_step`: 잔영회신보
- `marshal_kick`: 등벽비룡각
- `blade_rush`: 자하공인

각 후보는 built-in ImageGen 원본과 256x256 RGBA 정리본을 함께 보존한다. 출력 원본이 요청과 달리 `rgb24` 검정 바깥 배경으로 저장되어, 정리본은 원형 프레임 바깥만 위치 고정 알파 마스크로 제거했다. 내부 모티프와 프레임은 다시 그리지 않았다.

## QA

- `serin_chosik_icons_imagegen_v1_qa_reference_strip.png`: 왼쪽부터 화랑비천각 참조, 혼천흑창 참조, 잔영회신보, 등벽비룡각, 자하공인이다.
- `serin_chosik_icons_imagegen_v1_qa_32px_4x_strip.png`: 실제 32px 축소 결과를 최근접 4배로 표시한 암색 HUD 배경 비교다.
- 세 후보는 같은 원형 구슬 프레임과 자흑·자홍·청백 팔레트 계열을 유지한다.
- 확정 이름이나 코드 ID를 이미지 안에 넣지 않았다.

승인 전에는 기존 `viper_shadow_step_skill_orb.png`, `viper_marshal_kick_skill_orb.png`, `viper_blade_rush_skill_orb.png`를 교체하지 않는다. `.import`, loader, prewarm, 캐시, 절차형 fallback 우선순위도 바꾸지 않는다.

정확한 생성 프롬프트와 출력 ID는 `prompts.md`, 해시와 규격은 `manifest.json`에 있다.

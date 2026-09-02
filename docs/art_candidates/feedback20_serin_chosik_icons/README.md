# 피드백20 DC-2 세린 기본 초식 아이콘 후보

상태: 선풍각 청·시안 v1을 포함한 3종 모두 `approved_wired`. 관제탑 승인에 따라 선풍각 후보를 기존 안정 경로에 승격했다.

## 확정 이름과 후보

- `shadow_step`: 선풍각
- `marshal_kick`: 무영발
- `blade_rush`: 자하공인

기존 v1 파일명의 로마자 표기는 생성 당시 이력 보존용이며 런타임 ID나 현재 표시명이 아니다. 각 후보는 built-in ImageGen 원본과 256x256 RGBA 정리본을 함께 보존한다. 출력 원본이 `rgb24` 검정 바깥 배경으로 저장되어, 정리본은 원형 프레임 바깥만 위치 고정 알파 마스크로 제거했다. 내부 모티프와 프레임은 다시 그리지 않았다.

승인된 선풍각 원본은 `seonpunggak_skill_orb_imagegen_v1_raw.png`, 256px 정리본은 `seonpunggak_skill_orb_imagegen_v1_candidate_256.png`이다. 청·시안 바람 고리와 회전 발차기 실루엣을 사용하고, 정리본에서 보라·마젠타·적색 우세 픽셀을 0건으로 봉인했다. 승인 뒤 정리본 바이트를 경로 변경 없이 `viper_shadow_step_skill_orb.png`에 승격했다.

## QA

- `serin_chosik_icons_imagegen_v1_qa_reference_strip.png`: 왼쪽부터 화랑비천각 참조, 혼천흑창 참조, 잔영회신보, 등벽비룡각, 자하공인이다.
- `serin_chosik_icons_imagegen_v1_qa_32px_4x_strip.png`: 실제 32px 축소 결과를 최근접 4배로 표시한 암색 HUD 배경 비교다.
- `seonpunggak_skill_orb_imagegen_v1_qa_32px_4x_strip.png`: 왼쪽부터 새 선풍각 후보, 현행 무영발, 현행 자하공인을 각각 32px로 축소한 뒤 최근접 4배로 표시한다.
- 세 후보는 같은 원형 구슬 프레임과 자흑·자홍·청백 팔레트 계열을 유지한다.
- 확정 이름이나 코드 ID를 이미지 안에 넣지 않았다.

승인본은 기존 안정 경로 `viper_shadow_step_skill_orb.png`, `viper_marshal_kick_skill_orb.png`, `viper_blade_rush_skill_orb.png`의 바이트만 교체했다. `.import`, loader, prewarm, 캐시, 절차형 fallback 우선순위는 바꾸지 않았다.

세 런타임 PNG는 저장소의 형제 아이콘 정책대로 Git LFS 대상이다. Git 객체에는 각각 131바이트 포인터가 기록되고 정상 smudge checkout에서는 256×256 RGBA PNG 바이트가 물질화된다. 포인터 자체를 PNG로 읽는 fresh-worktree baseline 오류와 승인본의 디코드/배선 판정은 구분한다.

`feedback20_dc2_dc3_art_wiring_smoke.gd`는 승인 SHA, 디코드, lossless import, 전투/캐릭터 선택/HUD·TAB 경로와 프리웜을 고정한다. 같은 이름의 실창 QA 래퍼는 아이콘 3종만 캡처하며 블랙홀 단언·캡처는 포함하지 않는다.

기존 v1의 정확한 생성 프롬프트와 출력 ID는 `prompts.md`, 해시와 규격은 `manifest.json`에 있다. 새 선풍각 후보는 `prompts_seonpunggak_v1.md`와 `manifest_seonpunggak_v1.json`에 별도로 기록한다.

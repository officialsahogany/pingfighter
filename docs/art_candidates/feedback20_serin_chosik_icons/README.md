# 피드백20 DC-2 세린 기본 초식 아이콘 후보

상태: 리디자인 v1 3종과 후속 선풍각 청·시안 v1은 사용자 반려 후보로 보관한다. 사용자는 구 아이콘을 선호했으며, 런타임 안정 경로 3종은 기준 커밋 `f1a28ebe5`의 리디자인 전 PNG로 복원했다.

## 확정 이름과 후보

- `shadow_step`: 선풍각
- `marshal_kick`: 무영발
- `blade_rush`: 월영참 (`Moon Shadow Slash`)

기존 v1 파일명의 로마자 표기와 프롬프트·manifest의 생성 당시 이름은 이력 보존용이며 런타임 ID나 현재 표시명이 아니다. 런타임 표기는 7로케일 모두 월영참 계열로 변경했고 `blade_rush` 식별자와 자산 파일명은 유지한다. 각 후보는 built-in ImageGen 원본과 256x256 RGBA 정리본을 함께 보존한다. 출력 원본이 `rgb24` 검정 바깥 배경으로 저장되어, 정리본은 원형 프레임 바깥만 위치 고정 알파 마스크로 제거했다. 내부 모티프와 프레임은 다시 그리지 않았다.

반려된 선풍각 원본은 `seonpunggak_skill_orb_imagegen_v1_raw.png`, 256px 정리본은 `seonpunggak_skill_orb_imagegen_v1_candidate_256.png`이다. 청·시안 바람 고리와 회전 발차기 실루엣을 사용하고, 정리본에서 보라·마젠타·적색 우세 픽셀을 0건으로 봉인했다. 이 정리본의 이전 안정 경로 승격은 사용자 결정에 따라 되돌렸고 후보 바이트만 보관한다.

## QA

- `serin_chosik_icons_imagegen_v1_qa_reference_strip.png`: 왼쪽부터 화랑비천각 참조, 혼천흑창 참조, 잔영회신보, 등벽비룡각, 월영참의 구 이름으로 생성된 리디자인 후보이다.
- `serin_chosik_icons_imagegen_v1_qa_32px_4x_strip.png`: 실제 32px 축소 결과를 최근접 4배로 표시한 암색 HUD 배경 비교다.
- `seonpunggak_skill_orb_imagegen_v1_qa_32px_4x_strip.png`: 왼쪽부터 새 선풍각 후보, 현행 무영발, 월영참의 구 이름으로 생성된 현행 후보를 각각 32px로 축소한 뒤 최근접 4배로 표시한다.
- 세 후보는 같은 원형 구슬 프레임과 자흑·자홍·청백 팔레트 계열을 유지한다.
- 확정 이름이나 코드 ID를 이미지 안에 넣지 않았다.

복원본은 기존 안정 경로 `viper_shadow_step_skill_orb.png`, `viper_marshal_kick_skill_orb.png`, `viper_blade_rush_skill_orb.png`의 바이트만 `f1a28ebe5` 원본으로 되돌렸다. `.import`, loader, prewarm, 캐시, 절차형 fallback 우선순위는 바꾸지 않았다.

세 런타임 PNG는 저장소의 형제 아이콘 정책대로 Git LFS 대상이다. Git 객체에는 각각 131바이트 포인터가 기록되고 정상 smudge checkout에서는 256×256 RGBA PNG 바이트가 물질화된다. 포인터 자체를 PNG로 읽는 fresh-worktree baseline 오류와 복원본의 디코드/배선 판정은 구분한다.

`feedback20_dc2_dc3_art_wiring_smoke.gd`는 복원 SHA, 실측 팔레트 계열, 디코드, lossless import, 전투/캐릭터 선택/HUD·TAB 경로와 프리웜을 고정한다. 같은 이름의 실창 QA 래퍼는 아이콘 3종만 캡처하며 블랙홀 단언·캡처는 포함하지 않는다. `FEEDBACK20_DC2_REDESIGN_ICON_RED=1`은 보관한 리디자인 v1 3종을 넣은 사본으로 팔레트 씰을 역검증한다.

기존 v1의 정확한 생성 프롬프트와 출력 ID는 `prompts.md`, 해시와 규격은 `manifest.json`에 있다. 새 선풍각 후보는 `prompts_seonpunggak_v1.md`와 `manifest_seonpunggak_v1.json`에 별도로 기록한다.

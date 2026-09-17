# 피드백28 후속 — 근두운활주 전용 초식 구슬 아이콘 (코덱스 비트맵 지시)

발행: 2026-09-17 관제탑. 피드백28 C8(`0d2043967`)로 한미량 근두운비행 발동 중 초식 구슬 3번째 칸에 '근두운활주'
(비행 중 좌우 더블탭 활주, 활주 칸 1 소모·쿨 5초)가 생겼는데, 전용 그림이 없어 근두운비행 구슬
(`smasher_nimbus_ride_skill_orb.png`)을 임시 공유 중이다. 피드백28 비트맵 1차(`417aeb2d6`, 착지 `6fc1c9664`)에는
이 그림이 빠졌다. 이번 지시는 **이 아이콘 1종만** 만든다.

## 무엇을 그리나

- 대상: 근두운활주 = 구름(근두운)에 올라탄 채 **옆으로 미끄러지듯 급가속하는 활주**. 비행(소용돌이 구름)과
  구분되어야 한다: 소용돌이가 아니라 **수평 방향성**. 왼쪽에서 오른쪽으로 길게 늘어진 구름 꼬리, 바람 갈래,
  속도선, 앞머리가 뾰족하게 눌린 작은 구름 덩어리. 구름 위 인물은 그리지 않는다(초식 구슬은 현상만).
- 계열·팔레트: 형제 3종(`smasher_nimbus_ride_skill_orb.png` 비행, `smasher_nimbus_solar_bolt_skill_orb.png`
  천뢰반격, `smasher_nimbus_thunder_orb_skill_orb.png` 뇌령주)과 같은 구슬 문법 — 512×512 RGBA, 원형 구슬,
  얇은 금색 테 + 4방위 마름모 장식, 안쪽은 회화풍. 활주는 비행과 같은 **하늘색·흰 구름 팔레트**를 쓰되,
  가속 느낌으로 꼬리 쪽에 옅은 하늘빛 발광(빛으로, 선 둘레 금지)을 더한다. 번개(뇌령주·천뢰반격 계열 노랑/보라)는
  쓰지 않는다.
- 소형 가독성: HUD 초식 구슬은 약 40~56px 로 보인다. 32px 축소판에서 "옆으로 길게 흐르는 구름"이 한눈에
  읽혀야 하고, 비행 구슬과 나란히 두면 다른 초식으로 구분되어야 한다.

## 계약

- 생산 크기 512×512 RGBA, 투명 코너, 알파>0 외곽 접촉 0픽셀. 형제 구슬의 원 지름·금테 두께·마름모 위치와
  동일(참고 3종을 픽셀로 재서 맞출 것). 형제와 같은 lossless import(`compress/mode=0`, mipmaps 없음).
- 파일명·경로: `godot/assets/sprites/skills/accepted/feedback28/smasher_nimbus_glide_dash_skill_orb.png` (+ `.png.import`).
- 산출 폴더: `docs/art_candidates/feedback28_bitmap/` 아래 이어서(`candidates/`·`source/`·`qa/`·README 갱신).
  검토판: 원본 + 비행 구슬과 **나란히** + 24/32/64px 어두운·밝은 배경.
- 생성기: Codex 내장 imagegen. 프롬프트 전체 기록. 그림 재작성 없이 크기·여백 정규화만.
- 검증: 격리 트리 task-local editor import → imported load → Vulkan 실창 표시 캡처 1장 → 집중 warning scan.
  자산 전용 검증이며 게임 화면 배선 검증을 대신하지 않는다.
- **런타임 배선은 하지 않는다**(`battle_skill_icon_paths.gd` `nimbus_glide_dash`, `smasher_nimbus_skill_runtime.gd`
  `CARD_ICON_PATHS[GLIDE_DASH]` 교체와 씰·프리웜은 관제탑이 착지 뒤 배선).

## 프롬프트 뼈대(imagegen)

"circular skill orb icon, thin antique gold ring with four small diamond studs at compass points, inside a painted
sky-blue scene: a small dense white cloud (Eastern nimbus cloud, 筋斗雲 style) speeding sideways from left to right,
its body flattened forward and a long streaming cloud tail trailing behind, wind streaks and speed lines, faint
sky-blue glow along the tail, no rider, no lightning, no text; game UI icon, crisp, readable at 32px, transparent
background outside the ring".

## 보고

`docs/art_candidates/feedback28_bitmap/README.md` 에 이번 항목을 덧붙이고, 브랜치·base·커밋 SHA·검토판 경로를
보고한다. 착지·본 트리 편집·푸시는 하지 않는다.

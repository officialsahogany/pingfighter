# 배치 D rev1 — 버튼 맞춤 및 승인 소켓 배선

2026-09-11. `codex/fb24-d-ui-chrome-20260911`, 부모
`cb45a9e687edfd14bb5a7bdff3d032c6cd05d30f`에서 이어 작업했다.
본 트리 편집·리베이스·통합·푸시·헤드리스 import 없음.
이번 지시문이 승인한 두 소켓은 런타임에 배선 완료했다.

## R1

두 대화상자 × 7로케일 모두 버튼 폭 **417px**, 높이 **78~85px**.
글꼴별 높이 때문에 64px 하한보다 커지며 두 버튼의 폭은 항상 같다.
원본 400×108 StyleBoxTexture의 슬라이스 64/28에 맞춰 기존 manifest의
200×54용 label inset 34/7을 **68/14px**로 환산했다.
지원 언어의 네 버튼 문구 전체에서 최장 폭을 측정하고 양쪽에
68px + 6px 안전 여백 + 3px outline을 더했다. outline은 6 → 3.
템플릿의 PanelContainer가 복제본도 같은 규칙으로 맞춘다.

실행 씰: 실제 Button의 글자 rect(외곽선 포함)가 안쪽 창의 추가 6px 여백 안에
포함됨을 28개 버튼에서 검사했다. 중심 편차 최댓값 0.5px.
120×48 사본은 모든 로케일에서 RED. 기존 상단 정렬 역검사도 RED.
게임패드 방향 입력은 실제 run-controls 경로로 포커스를 이동했다.

R1 캡처 5장:

- [새 여정 ko](d2_NewJourneyConfirmOverlay_ko.png)
- [종료 ko](d2_QuitConfirmOverlay_ko.png)
- [러시아어](d2_new_journey_ru.png)
- [게임패드 포커스](d2_gamepad_focus.png)
- [버튼 2배 픽셀 확대](rev1_buttons_2x.png)

## R2

- `runtime_perk_hud_strip_renderer.draw`: 사각 배경·외곽선 3겹을 승인
  owned 소켓과 내부 hover 채움으로 교체. 아이콘은 승인 85px 검토본의
  inset 비율을 적용했다. 실제 2020×1246의 셀은 86.39px이며 기존 히트
  rect와 진입/숨김 조건, 활성 FX 이벤트·호스트는 그대로다.
- `fb24_socket_drawer.gd`: 두 PNG의 공유 캐시·프리웜, 셀 내부 contain,
  링 중앙 아이콘, 선택 시 링 밝기 상승과 내부 채움. draw에서 로드 없음.
- `stage1_pillar_hud_scene_drawer.prewarm_assets_step` 및 overlay의
  전체/단계별/전통 보상 prewarm이 소켓 준비를 소유한다.
- `runtime_perk_overlay_renderer._draw_status_panel`: 6칸 소켓, 빈 받침,
  링 중앙 아이콘. 획득/hover/신화 강조의 사각 외곽선을 제거했다.
  등급 문구는 같은 PNG의 하단 명판 `[229,735,347,105]`를 재사용해
  셀 폭 90%, 높이 최대 24px로 그린다. 글자는 최대 14px, 폭 맞춤.
  작은 원본 명판 밖으로 글자가 삐져나가는 문제를 막았으며 빈 칸은
  명판 복제 없이 승인 소켓 받침만 그린다.
- current-highlight의 사각 선을 아이콘 영역 채움으로 바꾸고 기존
  소유 도장 위치 계산을 유지했다. landing/material preview도 각각
  청록/적색의 링 밝기와 내부 채움으로 바꿨다.
- `_get_status_slot_rect`, `_get_status_counter_rect`, 상위 제목 맞춤,
  히트 rect·승인 모달·화살표·체크 위치 소유 함수는 수정하지 않았다.

실행 씰: 실제 6칸 `96×119.04`, 피치 130px. socket rect가 panel 내부에
포함되며 아이콘 크기 계산은 기존과 같다. 실제 texture draw 호출,
캐시 비운 뒤 보상 prewarm 진입, pillar prewarm 배선을 확인했다.
두 텍스처 경로를 각각 오타로 만든 사본은 draw route가 false인 RED.
스트립 및 current/landing/material 강조 함수에서 사각 draw_rect 부재 검사.

R2 캡처 6장:

- [보상 2/6](d3_after_2_of_6.png)
- [보상 0/6](d3_after_0_of_6.png)
- [보상 선택 강조](rev1_reward_selected.png)
- [필러 무공 0칸 + 트레이 3장](rev1_pillar_0_owned.png)
- [필러 무공 1칸 + 트레이 3장](rev1_pillar_1_owned.png)
- [필러 무공 2칸 + 트레이 3장](rev1_pillar_2_owned.png)

활성 FX 추가 3장: [정상](rev1_pillar_activation_lod_0.png),
[정적 LOD](rev1_pillar_activation_lod_1.png),
[고주사 LOD](rev1_pillar_activation_lod_2.png).
실제 retained host에 활성 이벤트를 전달해 세 모드 모두 active_count=1을
확인했다. 링·아이콘·FX 중심은 정렬되고 아래 트레이와 겹치지 않는다.

## 검증과 범위

최종 Vulkan `FB24_D_CHROME PASS=251 FAIL=0`, wrapper/engine exit 0.
접촉 .gd 6경로 경고 검사 및 추가 테스트 1경로·마지막 수정 재검사 exit 0.
rev1/스트립/활성 FX 스모크 3개 PASS; 마지막 rev1만 재실행도 PASS.
headless load exit 0. PNG 엄격 검사 PASS=5 FAIL=0.
소켓 PNG 바이트는 부모 커밋과 같고, 5개 원본 MD5와 ctex 캐시가 일치한다.
새 PNG 생성이나 소켓 재생성은 하지 않았다. 신규 이미지는 렌더 캡처뿐이다.
CI/pre-push에 이미 등록된 동일 smoke를 확장했다.
최종 index 경로·LFS 포인터 검증은 `verification.json`에 기록한다.

네이티브 에디터 확인 실행은 두 번 모두 -1073741819로 종료했다(wrapper exit 1).
원인은 확정하지 못했으며 네이티브 확인을 PASS로 분류하지 않는다.
이번 PNG 바이트 변경은 없고 기존 import 실체는 일치한다.
추가 보상 회귀검사는 기존 사각 출력 전용 씰을 승인된 링 텍스처·채움 검사로
갱신했다. 0페이드에서 출력·카운터 증가가 없는 기존 역방향 조건은 유지했다.
최종 회귀검사 결과는 `verification.json`을 참조한다.
헤드리스 import로 우회하지 않았다. 경고 로그의 일부 수호령 texture prewarm
지연 및 종료 시 ObjectDB 경고는 별도 보존했으며 성능 증거로 쓰지 않는다.
전체 nightly, 통합 뒤 렌더, 수동 gameplay 전구간은 이번 검증 범위가 아니다.

캡처는 실제 renderer/control/RewardState를 사용하는 2020×1246 Vulkan fixture다.
필러는 장식 배경·게임 플레이필드 대신 단색 배경을 사용한다. 메뉴도 실제
템플릿/복제 입력 소유자만 띄운다. 전체 보상은 실제 RewardState draw 경로다.
세부 좌표는 `wiring_geometry_vulkan.json`, import 해시는
`import_materialization.json`, 실행 로그는 `D:/codex_tmp/fb24_d_rev1_evidence/`.

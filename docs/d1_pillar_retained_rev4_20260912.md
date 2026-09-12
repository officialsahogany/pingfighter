# D1 rev4 — 전면 화면의 retained HUD 겹침 수정

- 브랜치: `codex/d1-pillar-retained-rev3-20260912`
- 기반: `6361287eb9b05617a695c40587e6ed8c3b156630` (rev3)
- 격리 트리: `E:/codex_tmp/bosspong_d1_pillar_20260912`
- 증거: `E:/codex_tmp/d1_rev4_evidence_20260912`
- 작업 시작: 2026-09-12 09:27 KST

## 원인과 수정

보상 선택은 `battle_scene_drawer._draw_tower_reward_pick`에서 셸의 HUD 뒤에
그려지지만 retained 자식 CanvasItem은 그보다 나중에 합성됐다.
`battle_scene_overlay_frame_controller.has_blocking_activity`는 자기
`process_idle` 소유 모달만 확인했으므로, 다른 소유자가 갱신하는 보상·지도·결과
화면을 놓쳤다. 또한 retained 정책을 `_process` 시작에서 결정하면 이후 입력·
물리·프로세스에서 연 화면의 첫 렌더까지 이전 판정이 남을 수 있었다.

공통 modal gate에 전면 화면 판정을 추가하고 `has_blocking_activity`가 이를
포함하도록 했다. 보상 픽/외부 모달, TAB 정보창, 라운드 점수판/서브 대기,
승리 결과/패배 정산/이어하기, 무공 융합/해금 모달, 등정 정산 대시보드와
지도/노드/경로/엔딩 전환을 포함한다. 지도 닫기와 읽기 전용 미리보기 역시
실제 표시 상태로 판정한다. 기존 idle 갱신이나 physics gate는 변경하지 않는다.
일시적인 perk feedback은 계속 컷인을 막지 않는다.

`RetainedHud.begin_scene_frame`은 `_process`에서 실제 `_draw` 진입으로 옮겼다.
그 렌더의 전면 화면이 활성 상태면 기존 retained 명령을 숨기고 HUD를 원래
즉시 경로로 그린 뒤 오버레이를 합성한다. 화면을 닫으면 retention이 복귀한다.
오버레이 컨트롤러가 아직 캐시되지 않은 경우에도 같은 수동 조회가 동작한다.

## 실창 픽셀 씰

Godot 4.6.2, Vulkan Forward Mobile, RTX 5070, 2020x1246 실창의 viewport를
RGBA 이미지로 읽었다. 실제 공통 필러/Stage3 보스 카드/액티브 트레이/미니판 위에
production 보상·강화·정보창·지도·점수판 렌더러를 실행했다. 각 쌍에서 먼저
`PILLAR_HUD_RETAINED_REVERSE=1`을 설정하고 호스트의 즉시 경로를 선택했다.
다시 전투 상태로 닫아 retained 명령을 채운 뒤, 이전 렌더 다음에 오버레이를
열고 **첫 렌더 한 프레임**을 대조했다. 전체 프레임 비교이며 마스크·허용 오차는 없다.
각 상태를 닫은 뒤 retained 복귀도 확인한다.

보상 카드의 시계 기반 반짝임은 기존 renderer 테스트 시각 API로 13250ms에
고정했다. 점수판/정보창/지도 상태도 양쪽이 같다. 보상 아이콘 준비 범위는
실제로 제시한 무공 3종이며, 수호령 카드가 없는 fixture에 다른 수호령 초상은
주입하지 않았다. 준비 실패와 실제 inline 미선택은 별도 실패로 처리한다.

| 화면 | 첫 프레임 변경 픽셀 | 최종 증거 |
|---|---:|---|
| 승리 보상 카드/현재무공 강화 패널 | 0 | foreground05/reward_{inline,retained}.png |
| 무공 강화 상세 | 0 | foreground05/reward_upgrade_{inline,retained}.png |
| TAB 캐릭터 정보창 | 0 | foreground05/info_{inline,retained}.png |
| 전체화면 지도 | 0 | foreground05/map_{inline,retained}.png |
| 라운드 점수판 | 0 | foreground05/scoreboard_{inline,retained}.png |

`foreground05_wrapper.txt`: `pillar_hud_retained_visual_qa: ok failures=0`,
`D1_VULKAN_ENGINE_EXIT=0`, `D1_VULKAN_SEAL_OK`, 실제 wrapper exit 0.
실제 엔진 PID 61416의 BelowNormal 우선순위를 캡처 전 확인하고 실행 중 감시했다.
전체 프레임과 패널을 직접 열어 확인했다.

`-ForegroundOverlays -ReverseOverlayOrder`는 fixture에서만 draw 진입 판정을
생략해, 오버레이를 열기 전의 retained 자식이 그대로 남는 이전 순서를 재현한다.
production 파일을 임시로 바꾸거나 오류 분류를 완화하지 않는다.
`foreground_reverse02_wrapper.txt`의 engine/wrapper exit는 모두 1이며,
`FAILED failures=5`는 아래 픽셀 검사 다섯 건뿐이다. 리소스/스크립트 오류는 없다.

| 역방향 화면 | 변경 픽셀 |
|---|---:|
| 보상 | 374380 |
| 무공 강화 | 375203 |
| 정보창 | 372931 |
| 지도 | 374263 |
| 점수판 | 361702 |

역방향 캡처에서는 보스 카드와 게이지/대시 오브가 강화 카드와 버튼 위에
그려지는 사용자 보고의 회귀가 직접 보인다. 이전 fixture의 역방향 결과도
`foreground_reverse`에 보존했다. 기본 실행에는 역방향 옵션이 켜지지 않는다.

## 검증과 범위

- `smoke01.txt`: retained/overlay-frame 2종 PASS 2 / FAIL 0, wrapper exit 0.
- `smoke02.txt`: modal gate, perk-feedback 컷인, skill/drive 컷인 소유자,
  boss gauge-cover 5종 PASS 5 / FAIL 0, wrapper exit 0.
- `smoke03.txt`: 지도 닫기/읽기 전용/컨트롤러 미캐시까지 확장한 retained 씰
  PASS 1 / FAIL 0, `N=120 reverse_frames=12`, wrapper exit 0.
- `warning03.txt`: 변경 GDScript 7개, 경고 0, wrapper exit 0.
- `warning04.txt`: 점수판 fixture 보완 후 해당 GDScript 경고 0, wrapper exit 0.
- `load01.txt`: graceful headless shutdown, wrapper exit 0.

첫 세 Vulkan 실행과 두 warning 실패도 원본 로그·PNG로 보존했다. 첫 실행의
격리 import 누락은 소스/.import/원본 MD5가 일치하는 파생 캐시만 보충했다.
불일치 자산은 복사하지 않았다. 두 번째 실행의 보상 반짝임 차이는 고정 시각
없이 비교한 fixture 오류였다. 세 번째는 픽셀 0이었으나 리소스 오류가 있어
wrapper RED로 유지했다. `foreground04`는 오류 없이 통과했으나 실물 확인 중
점수판 숫자 텍스처 주입이 빠진 것을 발견했다. 기존 점수판 캡처의 실제 숫자
아틀라스를 넣고 4:3 표시까지 확인한 `foreground05`가 최종 정상 실행이다.

본 트리와 기존 4건의 baseline RED/미추적 WIP는 편집하지 않았다. 기존 HUD
스모크 목록을 바꾸지 않았으며 43종 전체 재검증·실판 성능 판정은 이 hotfix의
집중 씰과 별개다. 이 보고서는 실판 CPU 목표 달성을 주장하지 않는다.

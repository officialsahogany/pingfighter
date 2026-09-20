# 최종 승리 진달래 축하 연출

상태: review_pending. 본 트리 편집·통합·푸시 없이 격리 후보로 제작했다.
기준선: `9464954b4437f9c823b455d93554da5c7d1f6c75`.
현재 원형 복원/흔들림 수정은 보상 연동 후보 `e09aa43fb`의 후속 변경이다.
브랜치: `codex/victory-azalea-fan-20260920`.
작업 폴더: `D:/codex_tmp/bosspong_victory_azalea_fan_20260920`.

## 현재 동작 — 적용본의 꽃잎 벽 + 계속되는 흔들림

사용자 최종 피드백: 지금 적용된 Claude의 꽃잎 연출을 유지하고,
무혼 보상 뒤 퇴장하는 시점만 적용한다. 등장 후에도 조금씩 움직인다.

- 현재 본 트리에서 확인한 원형은 `d12a6399d`의 꽃잎 벽이다.
  원본 렌더러 blob: `49661da84d74d54ef90eb87f5b3299b1eb735e89`.
  확인 시 본 트리 HEAD: `7365a0e77369f4ca527acf46dde38a9150b5593f`.
- 원래의 위/양옆 진입, 앞 8×8 + 뒤 6×6 = 100개 배치 슬롯, 크기 비율 0.34/0.22,
  색·불투명도·승자 타원 배제를 복원했다. 760×750 QA에서는 87장이 그려진다.
  후보의 박 출발·250장 덮기·6개 잔향 구성은 제거했다.
- 보상 중에도 흔들림 시계가 계속 흐른다. 원래의 좌우 7px, 상하 5px,
  회전 0.075rad 진폭을 유지한다. 격자 앵커/크기는 바뀌지 않고 꽃잎이 천천히 흔들린다.
- 불씨 전광판 → 무혼 보상 완료 → 꽃잎 측면 퇴장 1.24초 → 기존 후속 연출 순서를 유지한다.
  기존 혼 승천/리플레이/전리품의 순서, 보상 지급량·시점은 바꾸지 않았다.
- Ember의 process/physics 소유권을 유지한다. 스킵해도 흔들림은 점프하지 않으며,
  reset/새 점수판에서 시계와 완료 콜백을 함께 초기화한다.
- imagegen PNG/.import와 본 트리는 편집하지 않았다.

## 현재 캡처와 검증

[9초 MP4](qa/original_sway_v4/azalea_original_sway_preview.mp4) ·
[GIF](qa/original_sway_v4/azalea_original_sway_preview.gif).

| 캡처 | 확인 |
|---|---|
| [불씨 2.80초](qa/original_sway_v4/01_ember_hold.png) | 기존 크기/배치와 승자 공간 유지 |
| [무혼 5.20초](qa/original_sway_v4/02_muhon_hold.png) | 꽃잎이 계속 천천히 움직임 |
| [퇴장 7.97초](qa/original_sway_v4/03_petals_exit.png) | 무혼 종료 후 양옆으로 흩어짐 |
| [완료 8.70초](qa/original_sway_v4/04_replay_ready.png) | 꽃잎/점수판 0, 후속 콜백 허용 |

- 실제 상태/렌더러의 760×750 Vulkan QA: 4장, 271프레임, 30fps, RTX 5070.
- 원본 렌더러와 꽃잎 전용 투명 viewport를 같은 흔들림 시각 2.8/5.2초로 비교:
  **두 장 모두 RGBA 모든 픽셀 일치(최대 채널 차이 0)**.
  원래 스타일의 보존과 새 타이머 연결을 따로 검증했다.
- 서로 다른 두 시각의 꽃잎 레이어에서는 픽셀 70.326%가 변했다(채널 차이 >2/255).
  이는 화면 점유율이 아니라 **움직임으로 달라진 픽셀 비율**이다.
  [측정 JSON](qa/original_sway_v4/motion_validation.json).
- 집중 smoke 5종 통과: 꽃잎 원형/동작/실제 overlay 전달, 무혼 행 487/487,
  Ember 보상/리플레이 89/89, 구형 차감/리플레이 108/108, letterbox.
  퇴장 전 콜백 보류, 스킵 시 흔들림 연속성, physics 중복 갱신 방지, reset,
  패배/일반 득점, 결정성/RNG 보존, 좁은/넓은 캔버스 포함.
- 반증: 별도 렌더러/overlay 복제본에서 흔들림 시각을 고정하자
  sampler 동작 및 실제 overlay 전달 검사 2건이 예상대로 실패했다(wrapper exit 1).
  생산 소스에 반증 패치를 적용하지 않았다.
- 수정 GDScript 8개 경고 없음. 전체 headless load 정상 종료 마커와 wrapper 통과.
- 실전 전체 전투와 nightly는 미실행이다. 마지막 캡처는 QA 배경만 남은 종료 증거이며,
  실제 리플레이 영상 캡처가 아니다. 재생 진입 순서는 production match-flow smoke로 검증했다.

재현: `godot/tools/run_scoreboard_victory_azalea_petals_visual_qa.ps1 -GodotExe <exe> -CaptureMotion`.
원본 픽셀 비교는 위 blob을 별도 QA 경로에 준비한 뒤
`-ReferenceRenderer res://.godot/azalea_v4_reference/original_renderer.gd`를 추가한다.
창을 작업 화면 밖에 둘 때는 `-WindowPosition '-3200,-3200'`를 사용한다.
영상 원시 프레임은 `qa/original_sway_v4/motion/`에 로컬 보존하며 커밋하지 않는다.
현재 검증 기록/파일 해시: `qa/original_sway_v4/validation.json`, `qa/original_sway_v4/logs/`.

## 이전 후보 기록 — V3 (스타일은 위 원형으로 대체)

이전 방향(2026-09-20): 양쪽 박에서 진달래 꽃잎이 부채꼴로 퍼지고,
두루마리 뒤를 감싼 다음 가장자리로 흩어지며 작은 꽃잎만 잠시 떨어진다.
추가 피드백: 같은 애니메이션에서 꽃잎이 화면 전체를 꽉 채우도록 한다.
1차의 테두리 배치를 전역 겹침 배치로 바꾸고, 박 출발·좌우 퇴장 동선과 박자는 유지했다.

### V3 동작 — 무혼 완료 후 꽃잎 퇴장

추가 피드백: 불씨 전광판 → 무혼 보상 전광판 종료 → 꽃잎 퇴장 → 리플레이 진입.
기존 승리 화면의 3초 타이머와 꽃잎의 로컬 시계를 분리했다.
0.72초에 박에서 펼쳐진 꽃잎은 로컬 1.70초 배치를 유지하며 두 전광판을 계속 채운다.
`ScoreboardState`가 실제 무혼 연출의 완료를 확인한 뒤 1.24초 동안 기존 측면 퇴장과
작은 잔향을 재생한다. 마지막 꽃잎이 사라진 후에만 기존 완료 콜백을 호출한다.
기존 보스 혼 승천 → 하이라이트 → 전리품 순서는 그대로이며, 해당 경로 전체의 진입이
꽃잎 퇴장 뒤로 밀린다. 보상 수량·지급 시점·보상음·리플레이 클립은 바꾸지 않았다.

- Ember 모드는 process가 보상/꽃잎 시계를 갱신하고 physics가 완료를 한 번 소비한다.
- 구형 점수 차감 모드는 기존 physics 소유권을 유지한다.
- 보상 스킵도 마지막 보상 강조와 꽃잎 퇴장을 거친다. 퇴장 중 입력은 소비하며
  시계를 되감거나 완료를 앞당기지 않는다.
- reset/새 점수판은 퇴장 상태와 이전 완료 콜백을 지운다.
- 보상 연출이 시작되지 않는 기존 fallback은 즉시 handoff를 해제하는 동작을 유지한다.
- PNG/.import는 변경하지 않았다. 본 트리의 match-flow WIP도 변경하지 않았다.

소유자: `scoreboard_state.gd`가 보상 완료와 퇴장 수명/콜백을 소유하고,
`victory_azalea_timeline.gd`가 렌더러와 상태의 로컬 경계(1.70/2.94초)를 공유한다.
`scoreboard_overlay_renderer.gd`는 꽃잎에만 이 시계를 전달한다.

### V3 시각 증거 및 검증

760×750, Godot 4.6.2 Mobile/Vulkan, RTX 5070. 실제 ScoreboardState 및
ScoreboardOverlayRenderer/EmberVictoryFxHost를 실행한 QA 장면이다.
보상 7개 기준: 불씨 0–3초, 무혼 3–7.42초, 꽃잎 퇴장 7.42–8.66초, 이후 후속 진입.

| 캡처 | 확인 |
|---|---|
| [불씨 유지 2.80초](qa/reward_exit_v3/01_ember_hold.png) | 꽃잎 250장, 전광판 뒤 전체 채움 |
| [무혼 유지 5.20초](qa/reward_exit_v3/02_muhon_hold.png) | 무혼 구슬 표시 중에도 250장 유지 |
| [보상 후 퇴장 7.97초](qa/reward_exit_v3/03_petals_exit.png) | 보상은 완료, 꽃잎은 측면으로 이동, 콜백 보류 |
| [후속 진입 8.70초](qa/reward_exit_v3/04_replay_ready.png) | 꽃잎/점수판 0, 완료 콜백 수신 |

[9초 MP4](qa/reward_exit_v3/azalea_reward_exit_preview.mp4) ·
[GIF](qa/reward_exit_v3/azalea_reward_exit_preview.gif).
원시 271프레임은 `qa/reward_exit_v3/motion/`에 로컬 보존하며 커밋하지 않는다.
4번째 캡처는 QA 배경만 남은 종료 증거다. 리플레이 영상 자체를 재생한 캡처는 아니다.
실제 match-flow의 보상 완료 → playback.start 호출 순서는 아래 smoke에서 검증한다.

- Ember 집중 smoke: 89/89. 보상 1/7/16개, 스킵, 종료 전후, process/physics
  중복 갱신 방지, 실제 match-flow의 replay 진입, 보상/콜백 1회, 취소/reset.
- 무혼 행/HUD smoke: 484/484. 표시 잔액·보상음·입력·갱신 소유권 보존.
- 기존 점수 차감/리플레이 smoke: 108/108. 프록시도 실제 박 출발점 API를 전달하도록 수정.
- 결과 입력 smoke: 21/21. 무혼 단계 스킵 제한 및 꽃잎 종료 후 입력 해제.
- 꽃잎/letterbox smoke 통과. 패배·일반 득점·초기화·프리웜 부정 경로 포함.
- 수정 GDScript 10개 warning scan 통과. 전체 headless load 정상 종료 마커 및 wrapper 통과.
- Vulkan 4장/271프레임. 유지 배치의 텍스처 알파 217/255 이상 점유율 99.996%,
  3×3 구역 최저 99.960%: [측정](qa/reward_exit_v3/peak_coverage.json).
- 반증: 별도 격리 복제본에 고정 점수판 시계와 즉시 보상 콜백을 되살리자
  위 Ember smoke에서 의도한 20개 단언이 실패했다(69/89, wrapper exit 1).
  생산 파일에는 반증 변형을 적용하지 않았다.
- 전체 전투 플레이와 전체 nightly는 실행하지 않았다.

재현: `godot/tools/run_scoreboard_victory_azalea_petals_visual_qa.ps1 -GodotExe <console exe> -CaptureMotion`.
결과/해시: `qa/reward_exit_v3/validation.json`, wrapper 출력: `qa/reward_exit_v3/logs/`.

## 이전 밀도 후보 기록 — 09df6c43a

아래는 보상 연동 전 2차 후보의 동작/증거다. 고정 3초 퇴장 계약은 위 현재 동작으로 대체했다.

### 이전 동작

| 점수판 시간 | 표현 |
|---|---|
| 0.00–0.72초 | 기존 두루마리·승자 초상·박 등장 |
| 0.72–1.55초 | 실제 박의 열림 위치에서 최대 250장(뒤 100, 앞 144, 작은 조각 6)이 곡선으로 퍼짐 |
| 약 1.55–1.70초 | 큰 꽃잎이 화면 전체를 겹쳐 채움. 점수판·초상·박은 앞에 유지 |
| 1.70–2.58초 | 큰 꽃잎이 좌우 바깥으로 이동하며 사라짐 |
| 2.58–2.94초 | 작은 조각만 떨어지며 사라짐 |
| 2.94초 이후 | 꽃잎 0장. 기존 3초 보상 전환 시점 보존 |

기존 imagegen PNG와 Godot 생성 UID가 있는 .import는 수정하지 않았다.
4×2 셀, 기존 경로, 로딩·프리웜·대체 텍스처를 유지한다.
박·두루마리·초상 명판은 꽃잎보다 앞에 그려진다.
절정에는 하단 승자 스포트라이트 주변도 채운다. 해당 영역의 꽃잎은
1.05–1.35초에 부드럽게 나타나고, 1.78–2.20초에 사라져 승자를 다시 드러낸다.
작은 잔향 꽃잎과 절정 전후에는 기존 승자 스포트라이트 배제를 적용한다.
게임 RNG를 사용하지 않으며, 동일 시간으로 되돌리면 동일한 배치가 나온다.
별도 노드·타이머·반복 방출이 없어 패배·일반 득점·초기화에는 꽃잎이 남지 않는다.

## 소유자

- `scoreboard_overlay_azalea_petal_renderer.gd`: 프리웜한 결정적 시드, 곡선 이동, 퇴장, 잔향, 텍스처 쿼드.
- `scoreboard_overlay_victory_renderer.gd`: 실제 박의 열림 변환에 맞는 꽃잎 출발점.
- `scoreboard_overlay_renderer.gd`: 현재 두루마리 위치·박 출발점 전달, 기존 승리 조건과 그리기 순서.
- 점수판 수명·보상·게임플레이·음향 타이밍은 변경하지 않았다.

## 시각 증거

생산 `ScoreboardOverlayRenderer.draw()`를 호출한 760×750 Vulkan 실창 캡처다.
엔진: Godot 4.6.2, Forward Mobile/Vulkan, NVIDIA GeForce RTX 5070.
선택 초상(세린), 두루마리, 9:7 점수, 박, imagegen 꽃잎을 사용한다.
별도 QA 장면이며 실제 전투부터 승리까지 플레이한 증거는 아니다.
QA 배경은 기존 단색 대체 배경이며 실제 승자 캐릭터 본체는 이 픽스처에 없다.

- [발사 0.84초](qa/dense_v2/petals_0_84_fan.png)
- [전체 채움 1.55초](qa/dense_v2/petals_1_55_frame.png)
- [퇴장 2.15초](qa/dense_v2/petals_2_15_disperse.png)
- [잔향 2.70초](qa/dense_v2/petals_2_70_remnants.png)
- [MP4 미리보기](qa/dense_v2/azalea_dense_preview.mp4): 동일 생산 렌더러 0–3초를 30fps로 샘플링한 91프레임.
- [GIF 미리보기](qa/dense_v2/azalea_dense_preview.gif): 같은 캡처를 608×600, 20fps로 변환.
- [1차 66장 비교](qa/petals_1_55_frame.png).

이전 재현은 `09df6c43a` 버전의 동일 QA wrapper를 사용한다.
원시 동영상 프레임은 `qa/dense_v2/motion/`에 로컬로 보존하며 커밋하지 않는다.

별도 투명 Vulkan viewport에 생산 꽃잎 레이어만 렌더한
[알파 캡처](qa/dense_v2/peak_petal_alpha.png)로 실제 채움 비율을 측정했다.
1.55초에 알파 217/255 이상인 픽셀은 전체의 **99.98%**이고,
3×3 구역별 최저 비율은 **99.845%**다. 통과 기준은 전체 96%, 각 구역 94%.
1차 렌더러를 그대로 복제한 반증에서는 14.102%, 중앙 구역 0%로 이 검사가 실패한다.
이 수치는 꽃잎 레이어의 화면 점유율이며 UI나 배경을 꽃잎으로 계산하지 않았다.

## 검증

- 집중 smoke: 출발 위치, 화면 9개 구역 분포, 실제 측면 이동, 작은 조각만 남는 종료 단계,
  3초 이전 완전 종료, 결정성, RNG 무접촉, 절정 전후 승자 배제,
  좁은/넓은 캔버스, 승리→패배, 초기화, 일반 득점, 프리웜 해제/복구.
- 기존 letterbox smoke 통과.
- 이번 수정 GDScript 3개 warning scan: 경고 없음.
- 전체 headless load: 정상 종료 마커 및 wrapper 통과.
  최초 실행은 격리 폴더의 미준비 import와 LFS 음원 포인터 때문에 실패했다.
  기준선 원본과 일치하는 소스·import만 준비한 뒤 통과했다.
  편집기가 열려 있는 본 프로젝트에 headless import를 실행하지 않았다.
- Vulkan: imagegen 소스, 8셀, 4장 캡처 및 91프레임 동영상.
- 퇴장 반증(1차에서 입증, 경로 동일): 격리 복제본에서 EXIT_DURATION을 0.78→78.0으로 늘리면
  `large petals travel outward instead of freezing at the halo` 단언이 실패한다.
  생산 파일에는 이 변형을 적용하지 않았다.
- 기존 `scoreboard_hwangyeokjeon_scroll_smoke`의 1차 검증 기록은 이름 관련 3건,
  숫자 프리웜 1건, 초상 프리웜 5건으로 실패한다.
  기준선의 수정 전 렌더러 3개를 별도 경로로 복제해 같은 검사를 실행했고
  동일한 9개 실패를 재현했다. 해당 소유자와 검사 경로는 이번 수정에서 바꾸지 않아
  기존 결과를 재사용하며 새로 통과했다고 보고하지 않는다.
- 캡처는 760×750 기준이다. 실제 전체 전투·다른 캐릭터별 실플레이와
  전체 nightly suite는 실행하지 않았다.

2차 결과·파일 해시는 `qa/dense_v2/validation.json`, wrapper 출력은 `qa/dense_v2/logs/`.
1차 결과는 `qa/validation.json`, `qa/logs/`에 보존했다.
착지는 관제탑이 담당한다.

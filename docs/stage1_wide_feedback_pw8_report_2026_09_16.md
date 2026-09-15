# PW-8 — 지속 게이지 앵커 / 플레이어 하단 여유

상태: **review_pending**. PW-8 전체를 한 배치로 구현한 격리 후보입니다.
착지는 관제탑 담당입니다.

- 기준선: `c1ce7a6f2fd3f92366579732b9030b4366efff02`
- 브랜치: `codex/wide-bottom-hud-pw8-20260916`
- 지정 트리: `C:/codex_gate_trees/m6_highlight_20260911`
- 본 트리 편집·통합·푸시 없음. 기존 자산 806개는 기준선 SHA-256 전부 일치.
- 증거 루트: 지정 트리의 `godot/.godot/pw8/`.

## 구현

### 지속 아이템·초식 게이지

`horizontal_timer_gauge_stack`의 단일 앵커를 변경했습니다. 모든 생산 타이머는
`sustained_timer_gauge_drawer.draw`가 canvas에서 폭을 읽는 기존 경로를 사용합니다.
150×12 채널, y722 및 행 간격18, 지속 게이지의 두 행 예약은 유지합니다.

앵커는 `stage1_pillar_ui_layout.get_field_anchors().player_dash_center`,
`PILLAR_ORB_RADIUS_BASE`, 생산 dash atlas 배율 및 타이머 프레임의 실제 오른쪽
돌출량으로 유도합니다. 소스 앵커는 새 `sustained_timer_gauge_geometry`가 소유하고
기존 drawer 상수 별칭은 유지하여 순환 preload를 피했습니다.

| 전장 | 채널 x 범위 | 채널 y | 장식 포함 결과 |
| --- | --- | --- | --- |
| 760 | 594…744 | 722 | 기존과 동일 |
| 1334 | 980.872681…1130.872681 | 722 | 전체 구슬 quad와 12px, 실제 알파와 20.295776px 간격 |

지시서의 구슬 장식 반지름 약67px는 실제 아틀라스보다 작습니다. 240px 셀의
플레이어 3상태 알파 합집합은 `(11,10,217,220)`이고, 생산 quad는 181px입니다.
필터 여유까지 포함해 전체 quad를 예약하여 제안된 x약1000보다 조금 왼쪽으로
배치했습니다. 타이머 오른쪽 돌출량은 승인 `DURATION_GAUGE_FRAME_ALPHA_BOUNDS`와
bar source 교집합에서 유도한 9.627329px입니다. 기하 JSON은 전체 타이머 장식
rect와 실제 구슬 알파 rect의 겹침0을 기록합니다.

달지 비전 초식은 기존에 존재하지 않는 `draw_top_set()` 호출에서 멈춰 타이머에
도달하지 않았습니다. 기존 팽이 렌더러의 `draw()`에 동일 tops를 전달하도록
수정했습니다. 새 FX나 그림을 만들지 않았습니다. FB16 T5가 실제 CanvasItem
draw에서 아이템2개와 초식1개의 앵커·행 예약을 함께 검사합니다.

### 플레이어 열

정책 `get_player_lane_y(width, paddle_height=50)`가 풀블리드 바닥738/기본 y688,
760 바닥750/기본 y700을 소유합니다. 지시서의 **12px 상승을 유지**했습니다.

- startup/lifecycle/round reset은 목적지 폭의 정책을 읽습니다.
- 공 충돌·serve·등장 target·draw/highlight·로프 띠는 실제 owner 위치를 읽습니다.
- 제어 설정과 API·Optimus 변신·무공 크기 변경은 같은 바닥에 정렬합니다.
- Viper/Nimbus 스킬과 그림자는 공유 floor context를 받습니다.
- 경로 선택 debug serve 원점은 플레이어 행−35이며 live serve는 기존 ball driver를
  통해 실제 행을 읽습니다. 1334→760→1334 전환과 공중 owner 위치도 검사합니다.
- Plasma의 PLAYER_Y는 호환용 초기값 별칭입니다. 발동·update·draw는 원래부터
  전달된 player_pos를 사용합니다. 나머지 효과·활주·하이라이트도 실제 위치 또는
  위 context를 소비하며 상대 스프라이트 오프셋은 유지합니다.

## 기능 GREEN

서로 다른 focused/인접 테스트 **19개**가 통과했습니다. 전체 nightly 결과는 아닙니다.

- `focused.log`: wrapper exit0, **PASS=11 FAIL=0 TOTAL=11**.
  wide-player-row, timer-stack, FB16 T5, player-rope, warp-HUD-anchor,
  boss-guard-rate, boss-row, width-context-parity, stage-entry, highlight,
  dalji-vision-chosik.
- `adjacent_smoke.log`: player-control-config, perk-owner-effect-sync,
  perk-owner-sync-flow, angel-blessing-Optimus-composition, ball-round-deps,
  sustained-timer-unified 통과. 이 최초 9개 실행은 아래 환경/기준선 실패3개를
  포함해 **PASS=6 FAIL=3**이었습니다.
- `route_hydrated.log`: 캐시 보충 후 route-serve와 route-serve-wind-target
  wrapper exit0, **PASS=2 FAIL=0 TOTAL=2**.
- `restored_green.log`: 모든 반증 원복 후 변경 씰3개 wrapper exit0,
  **PASS=3 FAIL=0 TOTAL=3**.
- `warnings.log` 20파일 + `warnings_new.log` 3파일: 각 wrapper exit0,
  `Godot warning scan passed with no GDScript warnings.`
  마지막 QA 수정은 `warning_qa_final.log`에서 재확인했습니다.
- `headless.log`: wrapper exit0, graceful shutdown 및
  `Godot headless load check passed.`
- `harness.log`: exit0, `agent harness verification: ok`; mirror64파일 정상.
- CI/pre-push 신규 씰 등록은 같은 위치에 반영했습니다. immutable staged tree
  inventory 결과는 `inventory.log`, diff 공백 검사는 `diff_check.log`입니다.

보스 기준 가드율은 기존과 동일합니다(동일 seed, 각200회).

| 폭 | 폭 보정 | 방어 | 가드율 | 방향전환 평균 | timeout |
| --- | --- | --- | --- | --- | --- |
| 760 | ON | 171 | 85.5% | 1.375 | 0 |
| 1334 | ON | 167 | 83.5% | 1.555 | 0 |
| 760 | OFF | 171 | 85.5% | 1.375 | 0 |
| 1334 | OFF | 129 | 64.5% | 0.885 | 0 |

## 의도적 RED 반증

각 제품 소스를 apply_patch로 한 항목씩 임시 변경하고 원복했습니다.

| 반증 | 로그 | 실제 wrapper 결과 |
| --- | --- | --- |
| 게이지 옛 앵커 복원 | `reverse_timer_old_anchor.log` | exit1, PASS=0 FAIL=2 |
| 플레이어 상승량0 | `reverse_player_offset_zero.log` | exit1, PASS=0 FAIL=1 |
| 초식의 기존 잘못된 draw 호출 복원 | `reverse_chosik_dead_call.log` | exit1, PASS=0 FAIL=1 |

타이머 스택의 기존 `_expect`는 오류 뒤 최종 exit0을 덮어쓸 수 있습니다.
첫 반증에서 wrapper가 엔진 오류를 검출해 RED로 분류한 것을 확인했습니다.

## Vulkan·픽셀·기하

생산 Mobile/Vulkan과 실제 창/framebuffer 크기를 사용했습니다. 각 실행 엔진의
BelowNormal, 고유 로그, 정상 tree_quit 및 wrapper exit0을 확인했습니다.
`vulkan_accepted.log`에서 네 해상도 모두 `Vulkan PASS`입니다.

| 해상도 | 스프라이트 표본 | 최소 하단 여유(field px) | 게이지/구슬 간격 | 겹침 |
| --- | --- | --- | --- | --- |
| 1920×1080 | 110 | 5.6 | 20.295776 | 0 |
| 2560×1600 | 110 | 5.6 | 20.295776 | 0 |
| 3838×2157 | 110 | 5.6 | 20.295776 | 0 |
| 3840×2160 | 110 | 5.6 | 20.295776 | 0 |

대기8프레임×5캐릭터, 좌/우 이동8프레임×4캐릭터, 각 캐릭터 첫 캡처 및 Nimbus
탑승 경로를 측정했습니다. Optimus는 현재 대기 시트와 이동 시 절차 폴백을 가지므로
시트 알파 측정은 대기를 대상으로 했습니다. 측정은 생산 sprite renderer가 발행한
실제 texture/region/dest receipt의 nonzero alpha로 계산하며 grid를 추정하지 않습니다.
캐릭터별 최소 여유는 smasher18.7378, viper6, soldier7, blacksmith5.6, optimus24입니다.
근두운은 승인 smasher 이미지에 포함된 구름과 실제 Nimbus 상태를 함께 확인했습니다.

- 기하: `.godot/pw8/geometry_<해상도>.json`
- 엔진: `.godot/pw2/run_34152_20260915173916541/stage1_<해상도>.log`
- 픽셀: `.godot/pw2/captures/pw8_accepted_dalji_stage1_<해상도>_pw8_<캐릭터>.png`
- 캐릭터 키: `smasher`, `viper`, `soldier`, `blacksmith`, `optimus`, `nimbus`.
- 기존 공/하이라이트 GPU capture, serve/rally/wall-flash/loot/route 전환도 부모 QA가
  실행했습니다. 네 해상도 이미지를 직접 열어 하단과 게이지 분리를 확인했습니다.

## 기준선 RED·환경·미실행

- 별건 Nimbus 씰의 NR-20은 `boot scripts=361 nimbus_requested=false`에서 실패합니다.
  테스트가 총수를358로 고정한 것이 원인입니다. 수집기, boot/update plan, 모듈
  catalog, helper/lazy registry 및 이 테스트는 기준선과 동일하며 이번 후보가
  request 목록을 추가하지 않았습니다. 나머지 Nimbus 기능 leg는 GREEN입니다.
  로그는 `adjacent_smoke.log`; 이 낡은 총수 assertion은 수정하지 않았습니다.
- 최초 route/timer/Vulkan 실패는 누락 임포트와 sparse LFS 포인터의 source-first
  로딩이었습니다. source와 import sidecar가 donor와 일치하는 캐시25개만 지정 트리
  `.godot`에 복사했고, SHA-256 receipt는 `cache_*.json`에 남겼습니다. 자산 원본
  overwrite=0, headless import=0. QA는 검증한 imported cache를 먼저 prewarm합니다.
- `asset_audit.json`/`asset_audit.log`: 시작 시 유령 더티806개, 다른 porcelain0;
  완료 시 해당806개 모두 c1ce7a6f2의 원본/LFS SHA-256과 일치, 불일치0.
- 기존 WritheEmberMaterial preset 및 QA 종료 ObjectDB leak 경고는 남습니다.
  serious engine error 검사와 요청된 runtime gates의 최종 결과는 위와 같습니다.
- 전체 nightly, 전체 warning scan, 온라인/모바일 실플레이, 모든 공격·변신·파츠
  조합과 무경합 fresh-process 성능 측정은 미실행입니다.
- 본 트리 editor/game은 종료하지 않았습니다. 사용자 게임은 다음 새 플레이에서
  착지된 변경을 관찰할 수 있습니다. 후보 자체는 아직 착지되지 않았습니다.

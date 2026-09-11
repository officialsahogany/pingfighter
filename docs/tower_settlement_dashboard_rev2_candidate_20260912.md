# 등정 종료 대시보드 rev2 후보

- 기준선: `41d2a11e28c5e2d5da5a77bbf4a534f2c2d0eefe` (작업 시작 시 최신 HEAD,
  `53e897f6c` 이후임을 ancestry 검사로 확인).
- 브랜치: `codex/tower-settlement-dashboard-rev2-20260912`.
- 격리 트리: `E:/codex_tmp/tower_settlement_dashboard_v2_20260912`.
- 인수 문서가 허용한 기존 트리 재사용. rev1 브랜치/커밋 및 이전 증거 보존.
  본 트리 편집·통합·푸시 없음. 착지는 관제탑 담당.

## 구현

R1: `run_record.floor`는 정산 `_state.floor`에서 읽는다. 3층 패배는 `3층`을
표시하고 영구 7층 기록은 보조줄에만 남긴다. 기존 `best_record` 모델 키는
호환용으로 유지하지만 렌더러에는 해당 셀/값/아이콘이 없다. 정산 개방의
`record_floor_reached` 호출 전에 `floor >= highest_floor`를 비교해
`lost_build.new_best`에 보존한다. 동률도 신기록으로 취급한다.

보조줄은 관제탑 인수안대로 유지했다. 현재 런의 층을 오해하지 않으면서 기존
기록을 확인할 수 있는 문맥이다. `SHOW_RUN_RECORD_SUB` 한 분기로 표시를
끄도록 격리했다. 신기록은 옅은 적갈색 붓 배지, 그 외는 MUTED 12px 기준의
역대 최고 문구다. 4개 신규 문자열 키를 7개 로케일에 모두 등록했다.

R2: 정산 개방 시 실제 `combat_victory` 이력의 노드 ID를 조회하고, 이전 맵
구간은 all-phase 캐시로 조회한다. 우회/미완료 노드와 중복 ID는 제외한다.
4천왕 그룹 자체 대신 시퀀스에서 실제 끝난 상대만 넣고, 완료 시 마지막
상대까지 모두 포함한다. 현재 런타임의 4천왕 소속 층은 11층이다. 따라서
11층 패배의 기록은 앞서 이긴 10층 보스와 완료한 11층 상대를 구분한다.
스크립트 이벤트는 방문 이력의 `resolved/victory`를 검사하고, 이벤트 노드의
맵 아이콘이 해석될 때만 포함한다. 현행 산적 이벤트는 별도 맵 아이콘이 없어
제외되며, 재사용 전투의 달지/포도대장 아이콘을 임의로 빌리지 않는다.

`lost_build.defeated`에는 floor/boss_id/display_name/icon_id의 정수·문자열만
저장한다. 복원은 이 목록을 읽고 보스 이름과 툴팁을 현재 언어로 다시 조립한다.
아이콘은 부트 캐시 `boss:<id>`를 사용한다. 38px, 간격 6px, 7개씩 2행이며
14개 초과분은 `+N`이다. 캐시에 없는 아이콘은 소켓과 히트 영역도 만들지 않는다.
산수는 상단 66px·알파 0.32로 제한했다. 도감 발견/훈장은 셀 바로 아래의
빈 줄로 옮겨 두 아이콘 행과 겹치지 않는다.

R3: 기존 플레이필드 포인터 전달 경로와 아이콘 layout rect를 재사용한다.
툴팁은 일반 하이픈으로 `1층 - 달지`를 표시한다. 우상단 12px 오프셋에서
패널 경계를 넘으면 반대로 뒤집고 클램프한다. 정적 LOD에서도 표시한다.
공유 character-info presenter를 검토했으나 아이템 상세 콜백/동적 조판 경로에
결합되어 있어, 이 화면의 사전 조판 계약에는 부트 생성 한지 조각을 사용했다.
StyleBoxTexture의 8px 모서리 보존으로 페이드와 금선을 유지한다. 호버는 소켓
안쪽 이미지 알파 0.80→0.95만 바꾼다.

아이콘 터치를 기존 아무 곳 확인 경로보다 먼저 소비하도록 두 전달 지점을
좁게 수정했다. 아이콘 press/drag/release 및 합성 마우스 이벤트는 종료시키지
않고, 손을 떼면 툴팁도 사라진다. 아이콘 밖 터치·일반 마우스 클릭·키 확인은
기존 동작을 유지한다. 별도 redraw 요청·런 통계·세이브 버전 변경은 없다.

## 검증 증거

증거 루트: `godot/.godot/dashboard_rev2_evidence/` (트리에 보존, 커밋 제외).
모든 런타임 게이트는 저장소 wrapper의 `-AllowDuringPlay`, BelowNormal 확인,
고유 PID/시각 로그 및 `finally` 우선순위 복원을 사용했다.

| 게이트 | 결과 | 로그 |
|---|---|---|
| 집중 smoke 4종 | PASS=4 FAIL=0, exit 0 | `smoke05.log` |
| 회귀 주입 반증 | 의도한 FAIL=1, exit 1 (정확히 2개 단언 검출) | `reverse01.log` |
| 반증 후 정상 재확인 | PASS=1 FAIL=0, exit 0 | `normal_after_reverse.log` |
| 변경 GDScript 12개 warning scan | PASS, exit 0 | `warnings02.log` |
| headless load | PASS, exit 0, graceful shutdown | `load02.log` |
| 실제 Vulkan 760×750, 10장 | PASS, exit 0 | `visual03.log` |
| 정확한 변경 경로 diff check | PASS, exit 0; staged 검증도 커밋 도구에서 강제 | `commit.log` |

집중 smoke는 run_settlement, settlement_renderer, phase_d_visual_qa_contract,
true_ending이다. 렌더러 단언 2,390개가 통과했다. 이전 최고 0/3/7과 이번 층 3의 양방향 판정, 전체 flow 복원,
문자열/정수 저장, 10층+연전 부분/전체 완료, 이벤트 해석/미해석/미완료,
7개 언어, 14개 넘침, 동일 rect 히트, 툴팁 경계 뒤집기, 터치/합성 마우스,
캐시 누락과 추가 텍스처 로드 0을 검사한다.

반증 토글 `TOWER_SETTLEMENT_RECORD_REVERSE=1`은 테스트에서만 현재 층을
역대 최고로 바꾸고 비교 부등호를 뒤집는다. 제품 코드에 토글은 없다.

## 캡처

최종 경로: `godot/.godot/codex_captures/tower_ascent_phase_d/rev2_after03/`.
각 정산 PNG의 `.png.json`에 PNG SHA256, run_record, 실제 그려진 아이콘 수,
툴팁 receipt가 있다. 도구가 2/12/0개 및 툴팁 문구를 검사하고 불일치 시 실패한다.
최종 04/06/07/09/10 이미지를 직접 확인했으며 셀/텍스트/아이콘의 클리핑이나
상호 겹침은 관찰되지 않았다. 툴팁은 호버 대상 위쪽에 일시 표시된다.

- `04_defeat_settlement.png`: 이번 3층 / 역대 7층 / 승리한 보스 2개.
- `06_true_ending_settlement.png`: 12층 / 신기록 / 아이콘 12개, 두 행.
- `07_zero_settlement.png`: 승리 이력 0개, 빈 소켓 없음.
- `08_static_settlement.png`: 정적 LOD.
- `09_record_hover.png`: 마우스 호버 `1층 - 달지`.
- `10_record_touch.png`: 실제 flow 입력으로 누른 터치가 툴팁을 표시하며 정산 유지.

초기 실패도 보존했다. `parse01.log`의 Object 반환 타입 추론 오류는 명시적
Dictionary로 수정했다. `smoke02.log`는 post-victory 초기 진입의 기본 이력을
픽스처가 섞어 넣은 문제와 잘못된 캐시 누락 대상(podo/dalji)을 검출했다.
`rev2_after01`은 진엔딩 역사 노드가 맵 전환 때 캐시에서 사라져 4개만 그려진
초기 픽스처로, 최종 증거에서 제외한다. 이후 주입 시점 보정 및 실제 draw count
검사를 추가했다. `rev2_after02`는 12개 확인, `after03`은 터치 보완까지 포함한다.

## 범위 및 한계

- 런 통계/경제/저장 코덱/확인 후 durable discard 계약은 유지한다.
- 기존 rev1 이전 저장에 defeated 이력이 없으면 빈 아이콘 행으로 표시하며,
  확인되지 않은 과거 승리를 추측해서 채우지 않는다.
- Vulkan에서 기존 `WritheEmberMaterial: unknown preset smasher_void_phantom_writhe`
  경고가 유지된다. rev1 기준선/최종에서도 관찰했던 별도 효과 경고다.
- 전체 nightly, 전체 warning scan, 성능 인과 실험 및 실기기 멀티터치 QA는
  수행하지 않았다. 터치 증거는 Godot 입력 이벤트와 실제 Vulkan draw이다.
- 신규 기준선의 소스 4개/필요 파생 파일 8개만 해시 검증하여 준비했다
  (`cache01.log`, issues=[]). 전체 캐시 복사/공유, headless import, 사용자
  게임/에디터 종료는 하지 않았다. 승인된 E: 잔여 40GiB 기준 유지.
- 소스 수정 7개: flow ending/renderer/runtime, settlement state/model/renderer/locale.
  검사/픽스처/캡처 5개, owner 문서 2개 및 이 보고서 1개가 커밋 범위다.

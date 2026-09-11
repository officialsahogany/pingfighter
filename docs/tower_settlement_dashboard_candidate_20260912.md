# 등정 종료 대시보드 격리 후보 · 2026-09-12

파트 A 통계 배선 후 파트 B 절차 레이아웃을 구현했다. 착지는 관제탑 담당이다.

- 기준선: `85d6be56df2c94e8769e9cf6237baf7302059842` (작업 시작 당시 최신 HEAD, `8d93c0ea0` 후손).
- 브랜치: `codex/tower-settlement-dashboard-20260912`.
- 격리 트리: `E:/codex_tmp/tower_settlement_dashboard_v2_20260912`. 커밋 SHA는 최종 전달 응답에 기록한다.
- 사용자 승인에 따라 이 작업의 E: 보존 여유 기준을 40 GiB로 낮췄다. 작업 트리는 잠금·보존한다.
- 본 트리 파일 편집, 통합, 푸시는 수행하지 않았다. 검증 중 관측한 본 트리 HEAD는 `87a8769d51be18574c9d0bfaf387e4419a77b0e9`로 독립 진행했다. 후보를 그 위로 재배치하지 않았다.

## 데이터와 생산 경로

경제 소유자 `tower_ascent_run_state`가 획득 금화·무혼 총량을 보유한다. 지출은 누적치를 줄이지 않는다. 이벤트형 통계는 flow가 부트 시 생성한 `tower_ascent_run_stats`가 보유한다. 새 런에서 0으로 초기화하고, 라운드 리셋·동일 런 전투 재진입에서는 유지한다.

공 접촉과 공통 초식 쿨다운에는 전투 준비 경계에서만 리스너를 바인딩한다. 관찰 훅에서 자동저장이나 콜드 모듈 생성을 하지 않는다. 아이템은 기존 캐시 조회 경로를 사용한다. 종료 정산 개방 뒤에는 리스너를 해제하고 카운터를 닫아, 저장된 결과와 살아 있는 카운터가 달라지지 않게 했다.

- 공: `register_contact`의 player 분기에서 1회, boss 분기·미바인딩·비타워는 0.
- 아이템: 수동 슬롯과 스마트폰 자동 사용이 모이는 성공 반환점에서 계수한다. 판도라 성공도 포함한다. 실패는 0.
- 투척 환불: 라운드 종료에 대기 중 아이템이 실제 슬롯으로 복구된 경우만 감산한다. 이미 설치되어 폭발하는 다이너마이트는 환불하지 않는다.
- 바이퍼 환불: 리셋 소유자가 적중 전 취소를 판단한 shadow/marshal/coreflip 계열의 남은 쿨다운 삭제 성공 시 감산한다. 중복 환불·저장 복원은 계수하지 않는다.
- 초식 호출 감사: 문서의 38개 집계와 달리 선정 HEAD에서 `trigger_(configured_)?cooldown(` 실행 호출 줄은 36개다(함수 정의 제외, 로컬 래퍼 포함). 전체 호출과 래퍼를 확인했다. 방패·화기·바이퍼 aura/action router의 fallback은 else/return으로 배타적이며, 바이퍼 후속 칼춤은 기존 trigger 인자로 재계수를 억제한다. 확인한 경로에 새 중복 계수는 없다. 모든 스킬을 실전 플레이로 개별 시전한 증거는 아니다.
- 무공: 최신 `runtime_skill_levels > 0`에서 mythic·초식 해금·제외 플래그·수련 이관·폐기 항목을 제외한다. 시작 카드, 보상 이력, 카탈로그 순으로 정렬하며 만렙도 포함한다. 기존 후보의 전환 플래그 OFF 동작은 보존했다.
- 최고기록: 일반 조우, 이벤트 `event:<encounter_id>`, 연전 마지막 상대를 기록한다. 이벤트가 재사용하는 stage/variant의 보스 이름으로 치환하지 않는다. 언어 변경 시 카탈로그 재해석을 우선하고 구 이름을 폴백으로 사용한다.

## UI와 저장 호환

독립 렌더러의 `build_layout(panel_rect, model)` 한 곳에서 736×706 패널, 3행 7개 셀, 문자 영역, 소켓, 넘침 배지, 확인/히트 rect를 파생한다. 내부 콘텐츠 rect는 `Rect2(20, 30, 720, 690)`이다.

무공은 4슬롯이며 초과 시 3개와 +N을 표시한다. 아이템은 실제 사용 4개, 초식은 2열×4행까지 표시하고 초과 수를 배지로 남긴다. 0회 초식은 숨기며 빈 상태 문구를 제공한다. 7개 로케일의 실제 폰트 크기를 측정해 축소·줄바꿈·말줄임을 캐시한다.

한지·산수·옥테 소켓은 기존 아트를 재사용했다. 패널과 셀은 절차 이중 금선·적갈선, 4개 모서리 회문을 선택했다. 붓띠·회문·X 폴백은 부트에서 작은 텍스처로 구워 blit한다. 금화, 무혼, 확인 버튼은 기존 드로어를 재사용한다. 12번째 부트 단계에서 아이콘까지 준비하며 정산 개방·draw에서 텍스처 로드나 이미지 스캔을 하지 않는다.

표현 시계는 flow의 delta만 받아 1.2초 내 종료한다. 정적/고주사율 LOD는 최종값을 즉시 표시한다. 데이터와 Enter/KP Enter/Space/좌클릭/터치 확인은 첫 프레임부터 유효하다. 버튼 밖 좌클릭도 기존과 같이 확인한다. 저장 폐기 pending/failed는 닫는 문구 자리에 표시한다. 기존 클리어·진엔딩 제목과 본문은 보존했다.

| 저장 위치 | 추가 내용 | 이전 파일 |
|---|---|---|
| run_state 경제 | gold_gained_total, muhon_gained_total | 키가 없으면 0 |
| flow 스냅샷 | 선택적 run_stats | 키가 없으면 빈 통계; 타입 검증 실패 시 복원 거절/롤백 |
| 정산 원본 | 획득량, 보유 무공, 사용 목록, 캐릭터 ID, 보스 기록 | 기존 rows/count 키 유지 |
| tower_ascent_records.cfg | highest_floor_boss_id/name | schema=1 유지, 빈 이름으로 로드 |
| 기록 event payload | 선택적 boss_id/display_name | 같은 event_id의 구 payload는 의미 비교 후 already_committed |

코덱 SNAPSHOT_TYPES와 체크포인트 포맷을 바꾸지 않았다. 득점 경계의 전체 flow 스냅샷에 통계가 실리며 durable base_sha256은 그대로 유지된다. 형제 이벤트 씰의 절대 필드 수만 55→56으로 동기화했다.

## 검증 증거

로그 루트: `E:/codex_tmp/tower_settlement_dashboard_v2_20260912/godot/.godot/dashboard_evidence/`.
캐시와 로그는 커밋 대상이 아니다. 표준 래퍼의 AllowDuringPlay, BelowNormal 확인, PID/시간별 로그, finally 우선순위 복원을 사용했다. 사용자 게임·에디터를 종료하지 않았고 헤드리스 import도 수행하지 않았다.

| 게이트 | 실제 결과 | 로그 |
|---|---|---|
| 최종 포커스 9개 | PASS=9 FAIL=0 TOTAL=9; All Godot smoke tests passed.; exit 0 | dashboard_smoke06.log |
| 추가 이벤트 레지스트리·QA 계약·UID 생성 | PASS=3 FAIL=0 TOTAL=3; 동일 종단선; exit 0 | compatibility07.log |
| 통계 리스너 미바인딩 반증 | PASS=0 FAIL=1; 예상 3개 단언 실패; exit 1 | stats_reverse01.log |
| 실제 득점 체크포인트 | 3개 자식 write/read/wait 모두 exit 0; 단언 123/164/181; 포함 배치 PASS=6 FAIL=0 | dashboard_smoke02.log |
| 변경 GDScript 37개 | 경고 0; exit 0 | warnings05.log |
| 최종 헤드리스 로드 | graceful headless shutdown complete; load check passed.; exit 0 | load04.log |
| 실창 Vulkan | captures=8; QA passed.; exit 0 | visual06.log |
| 하네스 | 10 tests OK; 64 skill mirror files; verification ok; exit 0 | harness02.log |
| CI/프리푸시 목록 | 기준선 482→484, 집합 동일·중복 0 | candidate_audit.json |
| diff/index 범위 | 커밋 전 정확한 경로 허용목록으로 확인 | commit_receipt.json |

포커스 9개는 run_stats, run_settlement, settlement_renderer, record_store, tower_reward_pick_v3_offer, true_ending, run_end_discard, event_combat_lifecycle, phase_d_visual_qa_contract이다. 통계 49개, 렌더러 397개, 이벤트 라이프사이클 97개 단언이 통과했다. S6 실제 자식 write/read는 206/52개 단언과 exit 0이다. 입력 5종, 버튼 hover/press, 모든 언어의 문자 경계, 7/6/9 넘침, 프리웜 뒤 반복 draw의 리소스 수 안정성을 확인했다. 이는 프레임 전체의 힙 할당 0이나 성능 벤치마크 증거는 아니다.

이전 실패 로그도 보존했다. 초기 import/LFS 의존성 누락은 HEAD 소스·import 해시가 맞는 기존 파생 파일만 격리 트리에 준비해 해결했다. QA의 오래된 연전 준비는 현재 그래프 2구역 활성화로 수정했다. S6 의존 fixture의 오래된 export_snapshot override는 부모의 sync_phases 인자와 맞췄다. 잘못 지정한 정책 씰 파일명과 이벤트 필드 수 실패는 각각 올바른 씰·56키 단언으로 해결했다. 초기에 잘못된 -Scripts 인자로 실행한 작업 소유 검사만 중단했고, 이후 -Tests로 실행했다.

Vulkan 로그의 기존 WritheEmberMaterial unknown preset 경고, S6 자식 fixture의 ObjectDB 종료 경고는 남아 있다. 표준 래퍼 통과와 별도로 기록하며 해당 경로의 무누수 증거를 주장하지 않는다. 전체 nightly, 전체 경고 스캔, 독점 성능 레인은 실행하지 않았다.

## 캡처와 한계

760×750 실창 Vulkan 캡처를 직접 확인했다. 최종 파일 루트:
`godot/.godot/codex_captures/tower_ascent_phase_d/`.

| 파일 | 확인 |
|---|---|
| 04_defeat_settlement.png | 무공 5·아이템 4·초식 6, 금화 1,957/무혼 8/타격 128; +2 배지 |
| 06_true_ending_settlement.png | 12층·연전 마지막 홍련·무패 훈장 |
| 07_zero_settlement.png | 사용/획득 0, 세 범주의 빈 문구 |
| 08_static_settlement.png | 첫 프레임 최종값; 04와 PNG SHA256 동일 |

레퍼런스 A/B 그림 파일은 부재한다. **픽셀 대조는 레퍼런스 부재**이며 §7 서술 사양을 기준으로 판단했다. 지면 크롭·산수 페이드·이중 테두리·행 간격·문자 정렬을 확인하고, CJK 문자 높이, 무혼 크기, 모서리 방향/4점, 붓띠 좌측 정렬을 polish했다. 캡처 범위의 잘림·셀 겹침은 보이지 않는다. 테스트 역시 모든 언어의 문자 영역과 셀 경계를 검증한다.

- 비정상 종료 시 마지막 득점 경계 이후 타격·사용 통계는 유실될 수 있다.
- 정산 이전에 교체되어 사라진 무공은 보유 목록에 포함되지 않는다.
- 옵티머스는 기존 공통 쿨다운 생산자가 없는 에너지형이므로 별도 사용 추적을 추가하지 않았다. 대장장이/옵티머스 전용 초식 아이콘 맵이 없을 때는 기존 규약대로 절차 X 폴백이다.
- 새 런의 실제 match reset → 시작 카드 적용에서 시작 카드 외 무공이 남지 않는 것을 검사했다.
- 외부 에셋 재생성이나 신규 원화는 없다. LFS 물질화로 status에 나타나는 402개 에셋의 원본 바이트가 모두 기준선 HEAD의 SHA256과 일치함을 확인했다. staging에서 제외한다.

## 변경 파일별 역할

| 경로 | 역할 |
|---|---|
| `.github/workflows/godot-ci.yml` | 신규 통계·렌더러 씰을 포커스 CI에 등록. |
| `docs/godot_module_ownership_ledger.md` | 통계, 바인딩, 뷰모델, 렌더러 소유권 기록. |
| `docs/godot_port_architecture.md` | 통계 생산자부터 저장·표시까지 경계 기록. |
| `godot/scripts/ball/ball_intensity.gd` | 플레이어 접촉 리스너 호출; 라운드 리셋 후 유지. |
| `godot/scripts/characters/smasher_skill_state.gd` | 공통 쿨다운 시작점에 사용·환불 리스너 제공. |
| `godot/scripts/characters/viper_skill_state.gd` | 실제로 남아 있는 쿨다운의 시전 취소만 감산. |
| `godot/scripts/core/battle_scene_match_event_driver.gd` | 전투 준비 경계에서 현재 캐릭터 owner 전달. |
| `godot/scripts/hud/runtime_perk_icon_renderer.gd` | 보유 무공 원형 아이콘 부트 준비; 기존 초식 오브 우선순위 보존. |
| `godot/scripts/hud/stage1_pillar_ui_renderer.gd` | 기존 금화 드로어 공개; 기본 alpha=1로 기존 호출 보존. |
| `godot/scripts/items/active_item_pending_throw_recovery.gd` | 실제 슬롯 복구된 아이템 ID만 환불 증거로 노출. |
| `godot/scripts/items/active_item_runtime_use_facade.gd` | 성공한 수동·자동·판도라 사용과 실제 투척 복구 계수. |
| `godot/scripts/tower_ascent/tower_ascent_flow_economy_progress.gd` | 캐시 바인딩·통계 API·최신 보유 퍽 캡처. |
| `godot/scripts/tower_ascent/tower_ascent_flow_ending_progress.gd` | 정산 전 통계·보스 기록 확정, 관찰 종료, 폐기 대기/실패 푸터. |
| `godot/scripts/tower_ascent/tower_ascent_flow_map_progress.gd` | 동일 런 전투 재진입에서 통계 유지. |
| `godot/scripts/tower_ascent/tower_ascent_flow_renderer.gd` | 12번째 부트 단계와 독립 정산 렌더러 위임. |
| `godot/scripts/tower_ascent/tower_ascent_flow_runtime.gd` | 표현 delta·포인터 전달; 기존 확인 입력 유지. |
| `godot/scripts/tower_ascent/tower_ascent_flow_snapshot_progress.gd` | 선택적 run_stats 왕복·검증 실패 롤백·정산 복원 준비. |
| `godot/scripts/tower_ascent/tower_ascent_flow_state.gd` | 런 통계와 바인딩의 생성·종료·새 런 초기화 소유. |
| `godot/scripts/tower_ascent/tower_ascent_perk_candidate_policy.gd` | 보유 무공 분류 정본; 기존 전환 플래그 OFF 후보 동작 유지. |
| `godot/scripts/tower_ascent/tower_ascent_record_store.gd` | 영구 최고층 보스 메타데이터와 구 이벤트 의미 비교. |
| `godot/scripts/tower_ascent/tower_ascent_run_state.gd` | 잔액과 독립적인 획득 금화·무혼 누적. |
| `godot/scripts/tower_ascent/tower_ascent_settlement_localization.gd` | 새 문구 17개를 7개 로케일에 제공; 기존 화폐 표기 씰 동기화. |
| `godot/scripts/tower_ascent/tower_ascent_settlement_state.gd` | 기존 키를 유지한 대시보드 모델·언어별 캐시·직렬화 원본. |
| `godot/scripts/tower_ascent/tower_ascent_run_stats.gd` | 신규 타입 검증·클램프·사용/환불·정렬 상태. |
| `godot/scripts/tower_ascent/tower_ascent_run_stats_bindings.gd` | 신규 전투 경계 캐시 조회와 약한 참조 리스너 수명. |
| `godot/scripts/tower_ascent/tower_ascent_settlement_dashboard_model.gd` | 신규 보유 무공·실사용 목록·현재 언어 보스명 조립. |
| `godot/scripts/tower_ascent/tower_ascent_settlement_renderer.gd` | 신규 단일 레이아웃·부트 텍스처·절차 조각·표현 시계. |
| `godot/tests/support/tower_ascent_run_end_discard_fixture.gd` | 실제 저장 폐기 대기/실패 중 푸터 문구 검사. |
| `godot/tests/support/tower_ascent_run_save_fanout_fixture.gd` | 부모 export_snapshot(sync_phases)와 기존 override 서명 동기화. |
| `godot/tests/support/tower_combat_checkpoint_fixture.gd` | 득점 경계 캡처·새 프로세스 복원 통계 왕복. |
| `godot/tests/support/tower_settlement_dashboard_fixture.gd` | 신규 실제 카탈로그 ID의 풍부/넘침/빈 통계 픽스처. |
| `godot/tests/tower_ascent_phase_d_visual_qa_contract_smoke.gd` | 0 통계·정적 LOD 캡처 계약 추가. |
| `godot/tests/tower_ascent_record_store_smoke.gd` | 구 schema-1 파일·구 payload·같은/낮은/높은 층·로드 검사. |
| `godot/tests/tower_ascent_run_settlement_smoke.gd` | 뷰모델·빈 값·넘침·언어·복원·첫 프레임 입력 검사. |
| `godot/tests/tower_ascent_true_ending_smoke.gd` | 완료된 연전 마지막 상대의 영구 보스 ID 검사. |
| `godot/tests/tower_event_combat_lifecycle_smoke.gd` | defeat_pending 이벤트 정체성·스냅샷 56키 검사. |
| `godot/tests/tower_event_encounter_registry_smoke.gd` | 선택적 run_stats 추가에 맞춘 형제 씰 절대 키 수 갱신. |
| `godot/tests/tower_ascent_run_stats_smoke.gd` | 신규 생산자·비타워·환불·재진입·저장·새 런·미바인딩 RED 씰. |
| `godot/tests/tower_ascent_settlement_renderer_smoke.gd` | 신규 실 draw 경로·7언어 문자 경계·LOD·입력 rect·리소스 안정성 씰. |
| `godot/tools/run_pre_push_checks.ps1` | 포커스 CI와 동일한 신규 씰 2개 등록. |
| `godot/tools/tower_ascent_phase_d_visual_qa.gd` | 실창 Vulkan 8장; 현재 그래프의 2번째 구역 준비 후 연전 진입. |
| 신규 7개 .gd의 동명 .gd.uid | Godot가 생성한 안정 UID; 중복 검사. |
| `docs/tower_settlement_dashboard_candidate_20260912.md` | 관제탑용 범위·정책·검증·한계 보고. |

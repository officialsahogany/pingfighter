# M3 구현 및 측정 계약

종료 주석: 최종 사용자 지시로 M3를 닫았다. 아래 사전 계약은 원본으로 보존한다.
GI2/G2/I2는 추가 실행하지 않으며, 최종 비용 예측 기각·더블링 재현 판정은
[최종 보고서](stutter_audit_0902_m3_final_report.md)에 있다. 부록 수집과 착지는 관제탑 소관이다.

2026-09-10. 기준 `03d23dc9d5c1e8c77f8b8ec7539ffe2d73af6d28`,
격리 브랜치 `codex/m3-loadout-20260910`. 본 트리 편집·착지·최적화는 하지 않는다.

11:32:17 KST에 고정한 외부 사전 계약의 예측을 유지한다.
수호령 상시 소환 G의 창 평균 flow_update 목표는 **3.881 ± 0.190 ms**,
더블링 창 비율은 실판 **27.42% 방향으로 증가**한다.
수치가 맞지 않아도 사전 예측과 분모를 고쳐 쓰지 않는다.

## 네 조건과 정본

O/G/I/GI는 같은 현재 기본 캐릭터·입력·점수 재무장 경로를 사용한다.
수호령과 액티브 슬롯 두 요인만 변경한다. 정식 순서는
O1, G1, I1, GI1, GI2, I2, G2, O2이다.
팔 내 더블링 비율 편차가 15%p를 넘으면 해당 팔을 4레그로 확장한다.
실패·부정 검사·무효·튀는 레그를 모두 보존한다.

첫 O1(`m3_O1_w1`)은 종료 시 `long_boost` 자연 획득으로 아이템 요인이
변했으므로 무효다. 환경·수납 계수는 통과했으나 요인 대조에는 포함하지 않는다.
이 발견 뒤 네 팔 공통으로 진입 1회 `field_spawn.reset()` 후 생산
`spawn_scheduler.shift_runtime_perk_modal_time`으로 스폰 시계를 300초 미룬다.
생산 갱신 루프를 대체하지 않는다. 종료 시 슬롯·타이머 기준점·스폰 예산이
유지되고 필드/포털/대기열이 비었는지 요구한다. 자연 드롭 없는 공통 배경이라는
재현 경계를 명시하고, 사전 예측 수치와 분모 규칙은 변경하지 않는다.

각 새 프로세스가 `D:/tmp/live_play_20260910_loadout/run5_s7.log`를 직접 열어
마지막 `[BattlePerf-Loadout]` 행을 파싱하고 사전 고정한 raw-row SHA256과 대조한다.
아이템 ID, 수량, 수호령 ID 및 스킬을 손으로 전사하지 않는다.

수호령의 실행 상태는 생산 `restore_save_snapshot`으로 복원한 뒤
실제 Spring/F7 공통 생산 `_grant_and_activate_pet`에 정본의 스킬 인수를 전달한다.
`preserve_debug_loadout=false`로 정상 reconciliation을 유지한다.
아이템은 `active_item_runtime.grant_item_to_slot` → 슬롯 append 경로를 사용하며
부여 뒤 정본 슬롯과 정확히 비교한다. 부여는 측정 전 1회이고 재주입하지 않는다.

정본과의 차이 및 해석 경계:

- 정본은 진입 순간 `guardian_stowed=true`다. 요청한 상시 소환 조건을 위해
  공통 생산 부여 함수가 실제 소환 상태로 활성화한다.
- 정본 지속 시간은 남은 8.8333초/최대 43초다. 120초 연속 소환을 위해
  진입에서 생산 `apply_tower_spring_offer_vitality(200)`를 1회 호출한다.
  지속 시간 update는 정상 실행하며 프레임별 충전·재소환·타이머 정지·비용 주입이 없다.
- 움직임/알/순찰 등의 일시적 위치와 타이밍은 새 생산 부여로 초기화된다.
- `perks`, `fusion`, `growth`, `equipped_player_skills`는 요인 밖의 현재 기본값을
  네 팔에서 동일하게 유지한다. 정본과 다른 필드는 각 레그의 `not_reproduced`에 남긴다.
  따라서 GI는 수호령/아이템 두 요인 재현이며 run5 전체 빌드의 완전 복원으로 부르지 않는다.

## 관측과 귀속

`battle_perf_guardian_counters.gd`는 생산 `lingpet_egg_runtime.update`의
기존 `guardian_summoned` 판정 직후 호출 수, 소환 수, 가시 수, 다른 수호령 수를
스칼라로 누적한다. 새 registry 검색·트리 순회·직렬화는 상시 경로에 없다.
기존 2초 Samples flush에서만 창 차분을 만들며 `content.guardian.active_pet_id`를 남긴다.
G/GI는 모든 창에서 전체 update 수=소환 수=가시 수이고 잘못된 수호령 수=0이어야 한다.
O/I는 소환 수=0이어야 한다. 수납/보유/부분 소환은 유효 G/GI로 인정하지 않는다.
분석기는 전투 창에서 양수 guardian update를 요구한다. I1에서 발견한
수호령 없는 O/I의 비전투 제외 창(예: playfield_n=92)은 update=0을
`guardian_observed=false`로 보존한다. 이것이 전투 표본이나 활성 증거가 되지는 않는다.
G/GI의 모든 창에 대한 양수 update 요구는 그대로다. 이 분석기 전용 수리는
게임 런타임과 M1 분류/분모/더블링 경계를 바꾸지 않는다.

M2 `fe0cb8f52`의 이벤트·패들·37개 FX 호스트 계수를 가져왔다.
현재 S7 afterimage 호스트의 새 `battle_field_fx_host.gd` 상속은 유지하고
동일한 관측자만 연결했다. M2 CPU 부하/입력 decorator는 M3 측정에 설치하지 않는다.
기존 companion 라벨로 이동·타격 예비 판정·스킬·애니메이션·owner 동기화를 분해한다.
겹치는 부모/자식 타이머를 합산하지 않는다. 계수·분석 GREEN은 성능 예측 증거가 아니다.

## 레인과 소스

사용자의 우선권 정정에 따라 준비 창은 새 GUID를 `CreateNew`로 먼저 예약했다.
그때 존재하던 S4/세린 검증은 종료하지 않았다. 준비 예약은 측정 시작과 별도이며
단독 실행·30초 연속 I/O 안정·32MiB/s·실행 중 경합 감시는 측정 전에 모두 요구한다.
각 정식 레그는 S57의 획득 → M3 단일 레그 → finally 반납 → 10분 쿨다운을 사용한다.
창 시작/종료 시각은 외부 영수증과 관제탑 보고에 남긴다.

소스는 명시적으로 **기준 SHA + 미커밋 해시 고정 후보**이다. 커밋된 소스라고
표시하지 않는다. 모든 Godot 소스·리소스·UID 경로와 SHA256을 측정 전에 고정하고,
레그 전후 HEAD·빈 인덱스·경로 집합·코드 해시 및 리소스 변경을 검사한다.
수정 후 재고정 시 모든 코드는 다시 해시한다. 대형 에셋은 완료한 이전 고정
영수증과 크기·mtime이 같을 때만 그 SHA256을 상속하며, 이전 영수증 SHA256과
상속 개수를 기록한다. 이것은 레그 전후의 기존 에셋 변경 검증과 같은 규칙이다.
다른 레인의 플래그가 생기면 해시 작업도 중단한다.
M3 분석기는 이 명시적 소스 영수증 어댑터만 사용하며 기존 M1의 종료·우선순위·
단독 실행·I/O·디스플레이·로그·창 분류 검사를 그대로 실행한다.

Forward+ / 실제 3840×2160 / 전체화면 / 72FPS·72틱 / VSync OFF /
120초 / LOG+SAMPLES ON / RING·DETAIL OFF / 새 프로세스·격리 userdata를 유지한다.
분석은 M1 창 분류와 창 평균의 산술 평균을 사용한다. 호출 가중 평균도 별도 보존한다.
관측 자료가 없으면 0ms/0%나 통과로 대신하지 않는다.

## 기준 소스 누락 의존성

접촉 파일 50개 검사에서 HEAD의 S7 호스트가 상속하는
`battle_field_fx_host.gd`가 커밋에 없어 로딩이 실패했다. 동일 본 트리의
기존 미추적 `battle_field_fx_host.gd`, `battle_field_fx_scope.gd`와
기존 `battle_detached_fx_host_registry.gd` WIP의 attachment 메서드를
격리 트리에 복사해 필요한 생산 의존성을 고정했다. 본 트리는 편집하지 않았다.
외부 `baseline_fx_prerequisite_sources.json`에 원본/후보 해시와 출처를 남겼다.
개행 및 기존 trailing whitespace 정리 외에 해당 구현을 변경하지 않았다.
세 파일은 M3가 새로 설계한 최적화가 아니며, 관제탑 착지 시 기존 WIP 소유자와
별도로 대조해야 하는 측정 기준의 선행 소스다.

첫 Vulkan 기능 실행에서 PSO 예열의 afterimage 생성자도 기존 `add_child`를
사용해 새 부착 계약 위반 오류가 났다. `battle_pso_prewarmer.gd`의 해당 1행을
`attach_to_canvas(self)`로 연결했다. 이것은 격리 후보의 선행 부팅 계약 수리이며
companion 상시 경로 최적화가 아니다. 첫 실패 실행은 그대로 보존한다.

같은 실행의 아이템 비교 실패는 Godot의 JSON FLOAT 대 생산 INT 컨테이너
동등성 차이였다. 외부 엔진 probe에서 배열 비교 false / 스칼라 비교 true를
확인했다. 비교기는 키·배열 순서·정확한 수치를 모두 유지하고 INT/FLOAT의
동일 값만 허용한다. 다른 값·문자열 숫자·누락 키·다른 순서는 거절한다.

`battle_pso_prewarmer_smoke`의 기존 최상위 전용 셰이더 목록 비교는 실패했다.
별도 재귀 검사 `battle_shader_pso_coverage_seal_smoke`와 실제 S7 afterimage
스모크는 통과했다. 해당 목록 및 오래된 테스트가 HEAD와 동일함을 외부
`baseline_pso_inventory_evidence.json`에 기록한다. 기존 실패를 M3 회귀로
분류하거나, 검사 자체를 수정해 GREEN으로 바꾸지 않는다.

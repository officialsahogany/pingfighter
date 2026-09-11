# M5 신화 owner 동기화와 arity 캐시

후보 base: `17b5f0210c9a51a42245f89e1b257b06c34ee79e`.
브랜치: `codex/m5-mythic-sync-20260911`.
본 트리의 파일을 편집하지 않는다. 미커밋 후보이며 성능 수용 전이다.

## 생산 경로와 변경 경계

`mythic_item_update_runtime.update → mythic_item_update_gate.sync_after_update`
에서 동기화한다. base에는 이미 F4 transient 경로가 있었다. 따라서
943행/261 set이라는 전체 파일 수를 매 transient 프레임의 실행 횟수로
간주하지 않는다. 활성화 효과만 남았거나 모달인 경우는 기존 full 경로였고,
일반 transient 경로도 10개 컨텍스트와 상태/owner 값을 매번 만들었다.
사용자가 제시한 run7 825µs와 air_strike 0.445ms는 선행 수치다.

M5는 장비/인벤토리 내용, 전환 플래그, perk source identity, raw levels,
item bonus, ignition, fusion revision을 비교해 구성 변경 번호를 갱신한다.
장비/레벨 사본은 구성 변경 때만 생성한다. 각 계열의 원시 입력을 비교하고
바뀐 계열만 기존 getter로 투영한다. 이는 producer setter에만 의존하는
변경 번호와 달리 직접 debug 쓰기도 감지하는 observed revision이다.
매 프레임 입력 배열 비교 비용은 남아 있으며 0.2ms 충족 여부는 측정 대상이다.

- owner/runtime identity, reset, full sync, snapshot 모드 전환은 캐시를 무효화한다.
- 센서 getter의 token 정규화처럼 getter 부작용이 있으면 완료 후 입력을 저장한다.
- 바뀐 snapshot 키만 shallow 사본에 적용하고 바뀐 owner 필드만 set한다.
- 중첩 effect 배열이 비어 있지 않으면 해당 계열을 갱신한다. 같은 크기의
  배열 내부 변경을 size/hash만으로 생략하지 않는다. 마지막 원소 제거도 감지한다.
- 라그나로크 단독 경로는 두 boolean만 비교하며 전 계열 투영을 호출하지 않는다.
  모달과 겹쳐도 기존 라그나로크 단독 scope의 우선순위를 마지막 프레임까지 유지한다.
- 활성화/모달의 기존 full snapshot 모드는 진입/구성 변경 때 full sync를 한 번
  수행한다. 안정 프레임에는 transient 및 Pandora 필드만 갱신한다.
- full snapshot에는 없고 transient에는 있는 `celestial_armor_context`의 키
  집합 차이도 보존한다. top-level context는 양쪽 경로 모두 유지한다.
- 장착/해제/획득/롤 변경/restore/reset의 명시적인 full sync는 유지한다.
  공개 UI 값의 정밀도나 갱신 주기를 낮추지 않는다.

## 공유 arity 캐시

`method_arity_cache.gd`는 `(Script resource, method name)`으로 최대 선언
인자 수를 보관한다. native-only Object는 engine class를 키로 쓴다.
기존 `args.size() >= requested` 호환성 판정을 그대로 유지한다.
default 인자가 있다고 required arity로 바꾸거나 vararg 의미를 새로 추가하지 않는다.
존재하지 않는 메서드도 캐시하며 actor instance를 보유하지 않는다.
`set_script` 교체는 새 키를 사용한다. 같은 Script의 in-place reload는
reload owner가 `invalidate_script(script)` 또는 `clear()`를 호출해야 한다.

## 씰과 역방향

- `stutter_m5_mythic_sync_smoke.gd`: 실제 MythicItemRuntime와 schema owner,
  기존/후보 `sync_after_update` 차등 비교. clean/dirty, 계열 밖 이벤트,
  중첩 배열 같은 크기 변경/마지막 제거, perk/전환/점화, owner 교체, reset,
  외부 overwrite, full-mode 구성 변경, Pandora 선택/타이머/항목 변경/종료 및
  라그나로크 마지막 프레임과 모달 동시 활성화의 분기 우선순위를 검사한다.
- `STUTTER_M5_REVERSE_SYNC=1`: 테스트가 변경된 simple 계열 입력을 이미
  동기화한 것으로 위조한다. 실제 생산 게이트가 그 변경을 생략하면
  snapshot 차등 및 dirty-build 씰이 RED여야 한다. 런타임에 역방향 분기를 넣지 않는다.
- `stutter_m5_arity_cache_smoke.gd`: 6개 실제 award adapter의 1/3 인자 호출,
  컨텍스트/deps 보존, Script 교체/상속/해제, native/miss, 실제 air strike와
  grounded 반대 레그. 36회 adapter 호출에서 Script/method miss는 2회다.
  실제 RuntimePerkState 대상도 여섯 adapter의 총 42골드와 단 한 번의 조회를 검사한다.
- `STUTTER_M5_REVERSE_ARITY=1`: 실제 공용 캐시를 비활성화한다.
  동일 씰이 반복 metadata scan을 감지해 RED여야 한다.
- 기존 `mythic_transient_sync_slimming_smoke`와 `mythic_round_start_sync_smoke`
  를 함께 실행한다. focused CI와 pre-push에 새 씰 두 개를 같이 등록한다.

## 성능 수용 계약 — 아직 미실행

관리자 발급 토큰/허용 창과 run7 원본 로그·로드아웃을 확인한 뒤 실행한다.
이 후보는 레인을 acquire/release하거나 토큰을 생성하지 않는다.
동일 source/engine/renderer/display/loadout와 동등한 경합 조건을 고정하고,
P1=A→B, P2=B→A, P3=A→B의 세 쌍을 같은 쌍 안에서 연속 실행한다.
각 레그 N=5를 측정 전에 고정한다. 모든 반복, 실패·무효 시도 및 창 영수증을
남기며, 이미 유효한 쌍을 더 유리한 쌍으로 교체하지 않는다.

`STUTTER_M5_SYNC_BASELINE=1` 및 `STUTTER_M5_ARITY_BASELINE=1`이 A,
각각 `0`이 B다. 환경은 프로세스 시작 때 한 번 읽는다. 다른 입력과 reverse
변수는 동일하게 고정한다. min-of-5는 각 레그의 같은 정의로 수집된 5개
반복값에 적용하고 원시 5개를 함께 보고한다. 프레임 전체 최소값으로 바꾸지 않는다.
원본 run7의 계측 경계와 재현 조건을 확인하기 전 임의의 helper microbench를
이 수용 레그로 간주하지 않는다.

각 유효 쌍의 B에서 mythic sync ≤0.2ms, air_strike ≤0.1ms를 확인하고
A/B 전후값과 차이를 모두 보고한다. functional GREEN/경고 검사 성공은
성능 수용이 아니다. 현재 `performance_pairs=0`, `performance_accepted=false`.

증거 루트: `D:/tmp/stutter_audit_0902/m5_sync_20260911`.
실행 exit/terminal과 미실행·환경 차단은 최종 후보 보고서에서 구분한다.

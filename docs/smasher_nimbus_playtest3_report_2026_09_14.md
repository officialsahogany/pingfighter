# NR-5 근두운비행 실플레이 3차 — 검토 후보

`e138260be`의 [NR-5 지시문](smasher_nimbus_ride_playtest2_directives_2026_09_14.md)을 구현했다.
지정 기능 게이트 GREEN, 의도적 반증 2건 RED, 실제 투척 슬롯 경로의 Vulkan 캡처 GREEN이다.
격리 후보만 커밋하며 착지·push는 하지 않는다. 착지는 관제탑 소유다.

## 기준과 격리

- 브랜치: `codex/smasher-nimbus-playtest3-20260914`.
- 지정 트리 `C:/codex_gate_trees/mi_e_bf763d0_20260910` 재사용. 시작 detached HEAD는
  `f21614b93c39adeff54c5067a69bc92c87494b29`였다.
- 본 트리 최신 HEAD를 재스냅샷해 `d9cdb562fafbd2fd7b1b60e3c206a20c54096d77`에서 시작했다.
  스테이징 직전 재확인도 동일하다. `D:/main/bosspong`은 읽기만 했다.
- 이전 작업의 트리 잠금과 원시 status 949개(시딩 에셋 916, 미추적 import 33)가 이미 있었다.
  지정 재사용 지시에 따라 모두 보존했다. 새 워크트리·완전 시딩·캐시 재시딩은 하지 않았다.
  초기 인덱스는 비어 있었고, 후보에는 요청 구현·검증·보고·캡처 13경로만 포함한다.

## 변경

컨트롤러가 외부 락을 `nimbus_land_lock`과 `nimbus_hold_lock`으로 나눠 전달한다.
공유 스턴·`player_skill_input_locked`·허공환영 충전 락은 기존 24px/frame 빠른 착지를 유지한다.
투척 포즈·벽 설치 등 아이템 런타임 락은 비행을 유지하며 W/S 입력을 무시하고 S 더블탭 버퍼를
폐기한다. 입력 수준은 계속 동기화하므로 락 해제 후 홀드가 새 에지로 변하지 않는다.
드레인·잔상 갱신은 계속 진행된다. LAUNCH의 자동 상승과 LAND의 자동 낙하는 기존 단계대로 진행한다.
라운드 경계·미장착·ball_active=false의 즉시 force_land도 유지한다.

기존 신령환 자동조작 전용 반환 경로에도 외부 락 키가 있었다. 같은 아이템 유지 락으로 바꾸고
반환 전 잔상 finalize를 연결했다. 이 경로와 스킬 락 우선순위도 별도 수치로 확인했다.
착지 락과 유지 락이 동시에 참이면 착지 락이 우선한다.

`paddle_bounce_event_router.register_player_hit`의 기존 기력 획득 게이트에
`not _is_nimbus_gauge_gain_blocked(deps)`를 추가했다. helper는 owner·`has_method("is_airborne")`를
확인한다. 실제 패들 접촉과 잔상 반사 모두 LAUNCH/FLY/LAND에서는 기력을 얻지 않는다.
콤보 등록·타격 연출·신령환 가드 드레인은 기존 경로이며, 캐릭터 정보창의 획득 산식은 변경하지 않았다.

드레인은 `DRAIN_PER_SECOND = 30.0`. 한국어/EN config와 ZH/JA/ES/PT-BR/RU 설명, 툴팁
`기력 30/초`, NR-1 §0 기력 행을 동기화했다. 설명에는 비행 중 받아쳐도 기력을 얻지 못한다는 문구를
추가했다. 기존 기능과 봉인 초식명을 유지하면서 문장을 합쳐 7줄 제한 안에 넣었다.

## 값으로 확인한 씰

NR-20/21은 지시문의 새 투척/기력 레그 이름이다. 기존 동번호 부트/그림자 레그도 그대로 통과했다.

| 씰 | 최종 관측 |
| --- | --- |
| NR-01 | 이륙 48프레임: 기력 500 → 476, y=540 |
| NR-07 | FLY 120프레임: 60 소모. 기력 3에서 5프레임 뒤 0.5·FLY, 6프레임 뒤 0·LAND |
| NR-20 투척 락 | 실제 ItemRuntime/ThrowController의 pending throw 락, 12프레임 모두 FLY·offset 350·y=350·더블탭 버퍼 -1, 드레인 6.0 |
| NR-20 잔상 | 락 첫 프레임에 기존 2샘플 보존, 12프레임 뒤 자연 만료로 1샘플. 유지 락이 잔상을 리셋하거나 시계를 멈추지 않음 |
| NR-20 W/S | 상한 클램프로 잘못 통과하지 않도록 offset 175에서도 W와 S 모두 무시. 락 해제 후 W는 179로 상승 |
| NR-20 다른 락 | 벽 설치와 신령환 자동조작은 offset 179 유지. 스킬 락 추가 시 LAND·offset 155 |
| NR-18 스턴 | 다음 프레임 LAND·y=374, 24px/frame 단조 낙하, 15프레임 뒤 y=700·IDLE·쿨 6초 |
| NR-21 지상 접촉 | 실제 Detector → Processor → Bounce → Router 경로, 기력 100 → 150, 콤보 +1, 공 반사 |
| NR-21 공중 접촉 | LAUNCH/FLY/LAND 각각 기력 100 유지, 콤보 +1, 공 반사 |
| NR-21 잔상 | 실제 Nimbus 잔상 충돌/반사 경로, 기력 100 유지, 콤보 +1 |
| NR-21 가드 | owner 없음/메서드 없음은 정상 획득 허용. 신령환 가드 드레인은 100 → 97, 콤보 증가 유지 |
| 투척 query 스모크 | 대기 투척 없음: 락 false, pending throw: true, clear 후 false |

NR-16은 실제 툴팁 `_wrap_text`, `ThemeDB.fallback_font`, 12px로 측정했다. 폭 300에서 좌우 패딩
24를 뺀 **276px**가 본문 폭이다. 각 설명의 `30` 포함·`40` 부재·획득 불가 문구·기존 봉인 초식명,
7줄 제한 결과를 재결합했을 때 원문과 정확히 같음을 단언했다.

| 로케일 | ko | en | zh | ja | es | pt-BR | ru |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 실제 줄 수 | 5 | 5 | 4 | 5 | 5 | 5 | 6 |

## 의도적 RED 2건

로그 루트는 `D:/tmp/nr5_20260914/`다. 각 임시 변경에서 실제 wrapper exit 1을 확인한 후 패치로
복구했다. 기대값은 반증에 맞춰 바꾸지 않았다.

`red_hold_as_land.log`: 컨트롤러의 착지 락에 유지 락을 다시 OR했다.

```text
NR-20 RED item_hold frame=1 phase=3 offset=326.0 y=374.0 buffer=-1 gauge=499.5 samples=0
NR-20 RED item_hold 12_frames drain=0.0 trail_samples=2 -> 0
smasher_nimbus_ride_smoke: FAIL failures=19
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

`red_gauge_gate_removed.log`: 기력 획득 게이트에서 Nimbus AND 조건만 제거했다.

```text
NR-21 RED gauge afterimage before=100 after=150.0 combo=1
NR-21 RED gauge contact phase=2 event=player_paddle before=100 after=150.0 combo=1 vy=-13.230637550354
smasher_nimbus_ride_smoke: FAIL failures=5
Smoke summary: PASS=0 FAIL=1 TOTAL=1
```

첫 개발 실행의 실패(`smoke_initial.log`)는 별도다. ItemRuntime의 지연 초기화가 테스트가 넣은
ThrowController를 교체하던 순서, 잔상 초기 anchor의 샘플 생성 시점, 실제 충돌 이벤트명
`player_paddle`을 fixture에서 바로잡았다. 이후 생산 경로의 정방향과 위 반증을 확인했다.

## 최종 게이트

| 게이트 | 결과 / 로그 |
| --- | --- |
| 지정 스모크 3종 | wrapper exit 0, `Smoke summary: PASS=3 FAIL=0 TOTAL=3` / `smoke_final2.log` |
| 접촉 warning scan `-Paths` | GDScript 9개, wrapper exit 0·경고 0 / `warning_final2.log` |
| headless load | wrapper exit 0·graceful shutdown 완료 / `headless_final.log` |
| Vulkan 실창 760×750 | wrapper exit 0·`ok captures=1 throw` / `windowed.log` |
| diff | 정확한 13경로의 `git diff --cached --check` exit 0 |
| CI/pre-push 목록 | 534개 락스텝, 기존 allowlist 5개, new=0 stale=0 errors=0 / `inventory.log` |

지정 스모크는 `smasher_nimbus_ride_smoke`, `active_item_throw_query_smoke`,
`smasher_plasma_parity_smoke`다. CI/pre-push 목록은 변경하지 않았으며 전체 CI/nightly 실행은 아니다.
기존 `-AllowDuringPlay` 래퍼·BelowNormal·고유 로그를 사용했고 호출자 우선순위는 `finally`에서 복원했다.
다른 게임/에디터를 종료하지 않았고 headless import도 실행하지 않았다.

## 실제 투척 캡처

재현: `godot/`에서 `./tools/run_nimbus_ride_windowed_qa.ps1 -Throw`.
실제 main scene 부트 후 컨트롤러 이륙/상승을 거쳐, 활성 서브 상태에서 폭화탄을 슬롯에 넣고
`active_item_runtime.use_slot(0, battle, registry)`를 호출한다. 실제 아이템 사용·투척 포즈·런타임 락·
컨트롤러·상태·결과 적용·actor 렌더 경로를 통과한다. 테스트 소유 장면의 자동 진행만 고정했다.

```text
NR-QA throw slot_used=true lock=true phase=2 offset=350.0 drain12=6.0 pose_active=true progress=0.555
NR-QA 17_fly_throw_hold physical_pos=(270.0, 350.0) offset=350.0 state=2 gauge=446.0 samples=3
NR-QA wrapper passed: exit=0 marker='smasher_nimbus_ride_windowed_qa: ok captures=1 throw' Vulkan 760x750
```

![공중 투척 준비 포즈 중 고도 유지](qa/smasher_nimbus_ride_20260914/17_fly_throw_hold.png)

기존 투척 포즈로 몸체가 기울어져도 물리 높이는 350이며, 캐릭터와 구름은 공중에 남는다.
잔상은 정지 시간에 따라 자연 만료하므로 이 캡처에는 3샘플이 보인다.
기존 Vulkan/RGB8 변환 및 ObjectDB/RefCounted 종료 경고는 남아 있고, 래퍼의 serious-error 분류는
통과했다. 이를 전역 경고/종료 수명 문제 해결로 보고하지 않는다. 접촉 GDScript 경고 0은 별도 결과다.

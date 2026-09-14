# NR-3 비행 중 봉인·임시 발밑 구름 제거 보고 (2026-09-14)

한령탄·건곤환문의 봉인을 근두운비행의 LAUNCH/FLY/LAND 동안으로 제한했다. 지상에서는 함께
장착해도 정상 사용하며, 착지 뒤 다음 입력·표시 프레임부터 봉인이 풀린다. 임시 발밑 구름 host와
UID를 제거했고, 기존 픽셀 시트의 구름 및 NR-FX-1 구름 궤적은 유지했다.

기준은 본 트리를 읽어 재스냅샷한 `fc286c68575217c57c0bab05f51d9e8e50429d40`이다.
해당 커밋의 [NR-3 지시문](smasher_nimbus_ride_playtest2_directives_2026_09_14.md)을 적용했다.
지정 게이트 `C:/codex_gate_trees/mi_e_bf763d0_20260910`의 detached `434fc85f3`를 재사용해
`codex/smasher-nimbus-seal-airborne-20260914` 브랜치를 만들었다. 검증 후 본 트리 HEAD도
`fc286c685`로 동일했다. 본 트리 편집·통합·푸시는 하지 않았다. 착지는 관제탑 소관이다.

지정 트리에는 이전 NR-1 잠금 표식과 기존 수정 자산 916개·미추적 `.import` 33개가 있었다.
지시문 머리말의 무잠금·status 0 조건과 실제가 달랐으며, 사용자가 지정한 트리 재사용 범위에서
그대로 보존했다. 새 워크트리나 전체 캐시 시딩은 없다. 커밋은 NR-3의 정확한 28개 경로로 한정한다.

**소유권과 전달 경로**

- `smasher_nimbus_ride_state.is_sealing_skill(skill_name)`이 `is_airborne()`과 대상 이름을 판단한다.
  한령탄·건곤환문의 입력/발동 가드는 `deps.smasher_nimbus_ride_state`에 묻고, 상태나 메서드가
  없으면 봉인하지 않는다. `skill_config.is_skill_sealed_by_nimbus`와 스냅샷 키
  `nimbus_sealed_skills`를 삭제했다.
- 컨트롤러의 기존 순서인 Nimbus → 건곤환문을 유지했다. 둘째 S 탭에 LAUNCH가 먼저 시작되어
  그 프레임의 건곤환문 처리가 실행되지 않는다. 이후 LAUNCH 잠금 및 비행 상태 봉인이 이어진다.
- actor와 별도로 그려지는 pillar/tooltip에도 같은 상태의 `get_actor_draw_context()`를 공급한다.
  `battle_draw_pillar_context`는 기존 캐시 인스턴스를 읽고, HUD drawer → pillar layout 및 hover
  builder가 `nimbus_ride`를 전달한다. 슬롯 어둡게와 잠금 행은 이 컨텍스트의 `airborne`을 읽는다.
  장착 스냅샷 객체가 같은 상태로 유지돼도 지상/이륙/비행/착지 표시가 바뀐다.
- 설명 7개와 비급 detail 7개를 비행 중 문구로 바꾸고 기존 한령탄·건곤환문의 로케일별 명칭을
  보존했다. 잠금 행은 `잠금 · 근두운비행 비행 중 사용 불가`다.

**관제탑 실측 가정과 달랐던 두 표면**

1. 실제 actor 컨텍스트는 지시문의 8키가 아니라 9키였다. `cloud_host`만 제거하면 8키가 된다.
   소비자 검색에서 `paddle_size`는 삭제되는 host만 읽었으므로 이 중복 키도 제거했다. 내부
   `_paddle_size`와 각 잔상 샘플의 크기는 유지한다. 최종 7키 집합을 모든 상태에서 값으로 단언한다:
   `airborne, cloud_anchor, launch_t, offset_y, smoke_puffs, state, trail_samples`.
   이후 NR-FX-2의 도약 앵커·단계·시계에 필요한 키는 남아 있다.
2. 명시된 프리웜 파일 4곳의 등록 5개만 제거해도 scripts 계수는 357이었다. 추가로
   `battle_entry_script_prewarm.collect_registered_consumer_keys`가 actor 카탈로그 전체에서 Nimbus를
   다시 등록하고 있었다. 이 자동 등록 경로에서 자산이 없는 Nimbus만 제외하자 356이 됐다.
   런타임 레지스트리 등록은 유지한다. 초기 357 관측은 이 경로가 남아 있던 중간값이며, 최종 실측은
   **scripts 356 / audio 225 / textures 61 / synthetic_frames 4**다. scripts 상한을 357 → 356으로 조였다.

상태의 host 멤버·생성/prewarm·PREDELETE·clear·컨텍스트 키와 actor renderer의 sync를 제거했다.
`prewarm_assets_step()` 호환 메서드는 남고 프리웜 계획에서는 제외된다. Windowed QA의 이전
host 준비 호출도 제거했다. `smasher_wheel_cloud_fx_host`의 load 카운터와 NR-FX-1 드로우 경로는
변경하지 않았다. 아키텍처 문서와 모듈 소유권 장부도 갱신했다.

**값으로 확인한 씰**

| 씰 | 최종 관측 |
| --- | --- |
| NR-09 지상 | 근두운 장착 상태, W 61 tick: 충전 60프레임·기력 500 → 440; S 37 tick: 건곤환문 발동·기력 500 → 400 |
| NR-09 공중 | LAUNCH/FLY/LAND 모두 충전 0·한령탄 미발동·건곤환문 미발동·두 상태에 전달한 기력 500 유지. FLY/LAND 시작 높이 350 |
| NR-09 착지 | LAND offset 10 → 다음 컨트롤러 tick y=700·IDLE·한령탄/건곤환문 ready=true; 이후 홀드로 두 초식 정상 사용 |
| NR-09b | 실제 컨트롤러 더블탭 뒤 둘째 탭 771ms 홀드: `launch_first=true phase=1 warp=false simultaneous=0` |
| NR-09 HUD | 실제 pillar → hover/layout 컨텍스트에서 ground/landed는 잠금 없음·슬롯 ready=true, launch/fly/land는 잠금 있음·ready=false |
| 스냅샷 독립성 | 5상태 모두 장착 스냅샷 객체 동일. 반대 값을 넣은 옛 `nimbus_sealed_skills` 키도 표시 판단에 영향 없음 |
| NR-16 | ko/en/zh/ja/es/pt-BR/ru 설명·detail에 비행 중 문구 포함, 장착 중 문구 미포함; 기존 초식명 포함 씰도 GREEN |
| NR-20 | 5상태 모두 위 7키 집합 일치. 명시 계획·자동 등록에서 Nimbus 없음, 최종 요청 경로에도 없음, scripts=356 |

**요청된 의도적 RED 3건**

아래 로그는 `D:/tmp/nr3_20260914/`에 있다. 각 임시 패치에서 실제 래퍼 exit 1을 확인한 뒤
패치로 복구했다. 테스트 기대값을 반증에 맞춰 변경하지 않았다.

| 로그 | 임시 되돌림 | 실제 RED 발췌 |
| --- | --- | --- |
| `red1_equipped_seal.log` | 두 초식의 가드를 `skill_config.is_skill_equipped("nimbus_ride")`로 복원 | `NR-09 RED phase=0 equipped=true plasma=false charge_frames=0.0 gauge=500.0 warp=false warp_gauge=500.0` |
| `red2_cached_tooltip.log` | 툴팁이 옛 스냅샷 키를 읽도록 복원 | `NR-09 RED tooltip phase=fly skill=plasma locked=false slot_ready=false` |
| `red3_boot_registration.log` | 선택 캐릭터 부트 계획에 Nimbus 등록 복원 | `NR-20 RED boot scripts=357 nimbus_requested=true`, `ERROR: confirmed script budget exceeded` |

```text
# red1: wrapper exit 1
smasher_nimbus_ride_smoke: FAIL failures=4
Smoke summary: PASS=0 FAIL=1 TOTAL=1
# red2: wrapper exit 1
smasher_nimbus_ride_smoke: FAIL failures=16
Smoke summary: PASS=0 FAIL=1 TOTAL=1
# red3: wrapper exit 1
LOADING_I_BUDGET scripts=357 audio=225 textures=61 synthetic_frames=4
loading_i_budget_tripwire_smoke: FAILED failures=1
Smoke summary: PASS=0 FAIL=2 TOTAL=2
```

중간 개발 검증의 `NR-20 RED boot scripts=357 nimbus_requested=true`는 위 의도적 반증과 별개다.
이를 통해 카탈로그 자동 등록을 발견·수정했고, 복구 후 아래 최종 게이트를 실행했다.

**최종 게이트**

| 게이트 | 결과 / 로그 (`D:/tmp/nr3_20260914/`) |
| --- | --- |
| 지정 스모크 5종 | exit 0, `Smoke summary: PASS=5 FAIL=0 TOTAL=5` / `smoke_final.log` |
| 접촉 GDScript `warning scan -Paths` | 삭제 파일을 제외한 20개, exit 0·경고 0 / `warning_final.log` |
| headless load | exit 0·graceful shutdown 완료 / `headless_final.log` |
| 실창 Vulkan 760×750 | exit 0·2 captures·content_scale DISABLED / `windowed_final.log`, `windowed_engine_nr3_20260914.log` |
| diff | 접촉 diff check 및 정확한 28개 경로의 `git diff --cached --check` exit 0 |
| CI/pre-push 목록 | 531개 락스텝, 기존 allowlist 5건 포함·new=0 stale=0 errors=0. 목록 무변. 전체 CI/nightly를 실행한 결과는 아님 |

지정 스모크는 `smasher_nimbus_ride_smoke`, `smasher_plasma_parity_smoke`,
`warp_gate_afterimage_smoke`, `smasher_nimbus_cloud_trail_render_smoke`,
`loading_i_budget_tripwire_smoke`다. Windowed 재현은 `godot/`에서
`./tools/run_nimbus_ride_windowed_qa.ps1 -Seal`이다. 기존 `-AllowDuringPlay` 선언 래퍼와
BelowNormal·고유 로그를 사용하고, 호출자 우선순위는 `finally`에서 복원했다.

![지상 한령탄 충전, 두 초식 잠금 없음](qa/smasher_nimbus_ride_20260914/12_ground_plasma_unsealed.png)

지상 실창: 물리 y=700, IDLE, 한령탄 충전 60프레임·기력 440, 두 툴팁에 잠금 없음.

![FLY, 두 초식 잠금](qa/smasher_nimbus_ride_20260914/13_fly_skills_sealed.png)

FLY 실창: 물리 y=350, 한령탄 충전 false, 두 툴팁 잠금 행 표시. 임시 3장 구름이 사라지고
픽셀 시트의 발밑 구름과 뒤쪽 NR-FX-1 궤적이 보인다. 캡처는 실제 main scene 부트·컨트롤러·
결과 적용·actor/pillar 컨텍스트·툴팁 렌더러 경로를 사용한다.

실창에는 기존 RefCounted/ObjectDB 종료 경고가 남는다. 래퍼가 이를 오류로 분류하지 않는다는
한계는 [이전 보고](smasher_nimbus_speed_report_2026_09_14.md)와 같다. 접촉 GDScript 경고 0과
headless 정상 종료는 별도 GREEN이며, 이번 작업을 전역 종료 수명 문제 해결로 보고하지 않는다.

# 지시문 회귀수리 0903 배치 R5-C — [P1] 탑 등정 수직 슬라이스 기본-ON 게이트 공용 하네스 (HEAD-RED 약 37건)

- 발행: 관제탑 2026-09-03. 기준 HEAD `804be130d` 이후 최신 HEAD. HEAD 락스텝 351/351 (배치 L `5ed625132` 가 `stutter_l_live_gate_smoke.gd` 를 추가해 R5 발행 시 표기한 350 은 스테일이다).
- 격리 워크트리: `D:\codex_tmp\bosspong_r5c_<HEAD7>` (브랜치 `codex/r5c-tower-slice-fixture-20260903`).
- 금지: 본 트리 편집·통합·푸시. 사용자 실창·에디터 종료 금지.
- R5-A·R5-B 와 병행 가능하나, `sage_ring_port_smoke.gd`·`transcendent_crown_port_smoke.gd` 는
  R5-B 와 공유한다. 그 둘은 **R5-B 착지 후 재실행**으로 최종 판정한다.

## 배경 — 이것은 생산 결함이 아니다

`godot/scripts/tower_ascent/tower_ascent_feature_flags.gd` 의 `DEFAULT_VERTICAL_SLICE_ENABLED := true` 는
의도된 현재 기본값이다. `tower_ascent_unlock_filter.gd:23-25` 는 슬라이스가 켜져 있고 레지스트리에
`tower_ascent_unlock_store` 가 없으면 **fail-closed** 로 전부 잠근다.
`active_item_field_spawn_pool.gd:303-319` 는 모든 액티브 후보를 그 필터에 통과시키고,
332-333행은 슬라이스가 켜져 있으면 패시브/신화 레인을 통째로 `continue` 한다.

문제의 스모크들은 레지스트리를 `null` 로 주거나 `mythic_item_runtime` 만 서빙하는 페이크를 준다.
그래서 후보 집합이 공집합이 되고 "필드 스폰 후보에 X 가 있어야 한다" 단언이 전멸한다.

**실플레이는 영향 없다.** `gameplay_core_module_catalog.gd:200` 이 `tower_ascent_unlock_store` 를 등록하고,
`tower_ascent_unlock_store.gd:15` 의 `_default_unlocked` 기본값이 `true` 다. 즉 순수한 **테스트 하네스 결함**이다.

## 요구

1. **공용 하네스 1건으로 고쳐라. 37개 파일을 각각 편집하지 말 것.**
   검증자가 명시적으로 요구한 사항이다. 두 방향 중 하나를 골라 근거와 함께 채택하라.
   - (a) 공용 페이크 `tower_ascent_unlock_store` 를 제공하는 테스트 헬퍼를 만들고, 필드스폰 풀을 호출하는
     스모크가 이를 레지스트리에 꽂게 한다. 생산 기본 경로(슬라이스 ON)를 그대로 시험하므로 **권장**이다.
   - (b) `TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(false)` 전문을 넣어 레거시 캠페인 경로를
     시험한다. 플래그 파일이 문서화한 QA 경로지만, 기본값 경로를 시험하지 않게 된다.
   (a) 를 채택하면 왜 (b) 가 아닌지, (b) 를 채택하면 기본값 경로의 커버리지 손실을 무엇으로 메울지 적어라.
2. 대상 군집은 아래 6개다. 같은 메커니즘이므로 한 하네스로 덮여야 한다.
   - 아이템 포트 스모크 16종: `bluetooth_ring`, `danger_sensor_belt`, `dowsing_goggles`, `foul_whistle`,
     `item_field_spawn_pool`, `lucky_coin`, `mystic_dice_active_item`, `neural_helmet`, `rainbow_fur_glove`,
     `reinforced_boomerang_gauntlet`, `sacred_laurel`, `shrapnel_armor`, `smartphone`, `soul_burst`,
     `star_detector`, `venom_mist_gauntlet`
   - 런타임 퍽 스타포인트 수집 재라우팅 5종
   - 레거시 플로우 씰이 플래그를 고정하지 않는 4종(battle-core-flow, verdict=confirmed)
   - 광장 경제 풀 3종 (**주의**: `plaza_academy_menu_smoke.gd` 는 검증자가 오탐으로 판정했다. 제외하고,
     그 테스트의 실제 첫 오류를 별도로 보고하라)
   - 코만도 널-레지스트리 카탈로그/풀 3종
   - 링펫 퍽 픽스처 2종
3. **다른 클러스터에 있으나 같은 단언을 가진 3종**을 함께 확인하라. 자기 클러스터가 착지된 뒤 이 단언이
   드러난다: `gold_digger_port_smoke.gd:111`, `sage_ring_port_smoke.gd:141`,
   `transcendent_crown_port_smoke.gd:148`.
4. 하네스가 생산 코드를 바꾸지 않음을 증명하라. `godot/scripts/` 변경 0줄이 기본 기대값이다.
   생산 변경이 꼭 필요하다고 판단하면 **고치지 말고** 사유와 함께 보고하라(설계 결정은 관제탑·사용자 몫).
5. 반증 레그: 하네스를 끈 상태에서 대표 3종이 여전히 RED 인지 확인해, 하네스가 실제로 원인을 덮고 있음을 증명.

## 수용 기준

- 대상 스모크 전수 전/후 표. 하네스 1건 + 대상 파일의 최소 편집만으로 GREEN.
- `godot/scripts/` diff 0줄(예외는 사유 보고).
- 반증 레그 RED→GREEN 증명.
- 표준 게이트: 변경 파일 워닝 스캔, 헤드리스 로드, `git diff --check`, 락스텝 351 불변.
- `plaza_academy_menu_smoke.gd` 오탐 판정과 그 실제 원인 별도 보고.

## 보고 형식

채택안과 근거 / 하네스 diff / 전후 표 / 반증 레그 / 오탐 1건 재판정 / 격리 후보 tip.

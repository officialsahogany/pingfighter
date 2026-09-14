# 지굴왕 땅굴파기 자동 발동 복귀 완료 보고 (2026-09-14)

사용자 원문: "지굴왕스킬 땅굴파기를 타격발동형에서 자동발동형으로 변경".
2026-09-02 결정(타격 발동, `docs/molewang_tunnel_hit_trigger_report.md`)을
번복하는 사용자 결정이다. 원본 pygame 은 게이지+쿨다운 자동 발동이었으므로
발동 시점 자체는 원본 쪽으로 되돌아가지만, 게이지는 재도입하지 않고
쿨다운 단독(25초) 자동 발동으로 둔다(GRT-060 BG 변환 유지).

## 범위

- 생산 소유자: `godot/scripts/stages/stage2/stage2_molewang_boss_state.gd`
- 생산 호출 경로: `BattleEffectsUpdateController` -> `stage2_boss_variant_skill_state.gd::update`
  -> `stage2_molewang_boss_state.gd::update` -> `_try_activate_tunnel`
- 보스 타격 경로(`register_boss_hit`)는 할퀴기만 소유한다.

## 구현 계약

- `update()` 가 `tunnel_active` 가 아니고 `can_activate_tunnel(context)` 이면
  같은 프레임에 `_try_activate_tunnel(context, deps)` 로 시작한다. 준비 술어는
  이전과 같다: 쿨다운 0, 할퀴기 시전 아님, 공 활성, 서브 대기 아님, 경쟁
  스크립트 소유자(링펫 꼭두각시 등) 없음.
- `_try_activate_tunnel` 은 먼저 파열광 결계(`BossSkillParryGate.try_parry`)를
  통과시킨다. 막히면 25초를 재장전하고 `molewang_parried_skill_id="tunnel_raid"`
  만 보고한다. 통과하면 `_activate_tunnel` 뒤 `hit_emerge_timer` 를 지우고
  스크립트 보스 결과(`boss_pos`·`boss_vel=0`·소유 플래그)에
  `molewang_tunnel_triggered=true`·`molewang_tunnel_burst_rock_count` 를 실어
  돌려준다. 바위 버스트·시작 큐·첫 마운드는 `_activate_tunnel` 안에서 그대로다.
- `register_boss_hit()` 은 땅굴을 절대 시작하지 않는다. 결과의
  `molewang_tunnel_triggered` 는 항상 `false` 다. 할퀴기 분기·결계·공 속도 0.8배·
  스핀 0.55 는 불변이다.
- 카드: `trigger_type=instant`(무표식), `ready == can_activate_tunnel(context)`,
  `ready -> casting` 은 자동 시작 프레임에서 일어난다. 이제 "ready 인데 안 나온다"
  는 상태가 존재하지 않는다(ready 가 되는 첫 갱신 프레임에 시작).
- 동시 준비: 땅굴이 갱신에서 먼저 시작되고 할퀴기는 타이머·쿨다운·음성을
  소비하지 않은 채 다음 보스 타격을 기다린다. 땅굴 소유 중의 보스 타격은 땅굴을
  재시작하지도, 할퀴기를 내지도 않는다(`can_activate_spinning_claw` 의
  `not tunnel_active` 게이트).
- 출현 위치는 자동 시작 순간의 플레이어 위치에 고정한다(타격 발동 때와 같은
  잠금 규칙, dig -> travel 경계 재계산 없음). 회피 창은 dig 30f + travel 40f.
- 리셋·득점·`cancel(null)`·라운드 재시작·형제 변형 전환·RNG 분리 계약은 그대로다.

## 집중 씰 (`stage2_molewang_boss_port_smoke.gd`)

- 음성 1: 쿨다운 0 + 서브 대기 10초(200×0.05s) → 땅굴 없음, `boss_pos` 없음,
  시작 큐 0, 쿨다운 0 유지.
- 음성 2: 쿨다운 0 + 공 비활성 10초 → 동일.
- 음성 3(핵심, 비공허 확인): 모든 준비 게이트가 열린 상태에서 생산 보스 타격
  1회(`PaddleBouncePostHitHandler` 관통) → 땅굴 없음·charging·쿨다운 0·큐 0.
- 양성: 땅굴+할퀴기 동시 준비에서 생산 `update(1/60)` 1회 → `tunnel_active`,
  `tunnel_dig`, 쿨다운 25, 결과에 `molewang_tunnel_triggered`·`boss_pos`·
  `boss_vel=0`·소유 플래그, 카드 casting, 시작 큐 정확히 1회, 할퀴기 타이머 0·
  쿨다운 0·큐 0, `hit_emerge_timer` 0.
- 땅굴 소유 중 보스 타격: 땅굴 dig 유지·쿨다운 25 유지·할퀴기 미발동·공 속도/스핀
  보정 없음. 종료 뒤 다음 타격에서 할퀴기 발동.
- 목표 고정·dig/travel/emerge/return 프레임 창·마운드 10·i-frame 36·귀환·해제 씰은
  자동 시작 픽스처(`_activate_tunnel_for_test` = 갱신 1회)로 그대로 통과.
- 형제 씰: `boss_skill_card_cooldown_contract_smoke`(tunnel_raid 를
  `ON_BOSS_HIT_SKILL_IDS` 에서 제거, 쿨다운 양수면 자동 시작 없음 + 0 이면 갱신에서
  시작, `_cast_skill` 은 갱신 소유자 관통), `boss_gauge_to_cooldown_conversion_smoke`,
  `stage2_molewang_tunnel_burst_rocks_smoke`(갱신 결과의 버스트 개수),
  `feedback22_boss_skill_parry_coverage_smoke`(땅굴 결계는 갱신 경로에서 판정,
  막히면 25초 소비).

## 결과

클린 게이트 트리(LFS 스킵 스파스, HEAD 379720be8 + 후보 10파일만):

- 스모크 5종 `Smoke summary: PASS=5 FAIL=0 TOTAL=5` / `All Godot smoke tests passed.`
  (`[BossSkillCardCooldownContract] TRIGGER_DECLARATIONS=42 TRIGGER_INSTANT=25
  TRIGGER_ON_BOSS_HIT=17 TRIGGER_MATCH=42`, `HIT_TRIGGER_READY_GATE_CASES=19`).
- 터치 GDScript 경고 스캔 9/9 경고 0건.
- 본 트리(타 레인 WIP 포함)에서는 같은 5종 중 `boss_skill_card_cooldown_contract_smoke`
  만 RED 인데, 기준선(변경 전)과 동일한 산적(`tower_sanjeok_combat_state`) 3건이며
  지굴왕 무관. 본 트리 headless load check PASS.

역방향 반증(임시 인플레이스 토글, 복원 완료):

- 반증 1: `update()` 자동 시작 분기 제거 → 포트 스모크 RED
  (`one ready production update must synchronously auto-start Tunnel Raid ...` 외 7건).
- 반증 2: `register_boss_hit` 에 땅굴 시작을 되살림 → 포트 스모크 RED
  (`a production boss hit must never start a ready Tunnel Raid; only the update owner may`).
  첫 판에서 이 레그가 쿨다운 1.0 상태로 타격해 양쪽 세계에서 통과하는 공허 GREEN
  이었음을 이 반증이 잡아냈고, 준비 완료 상태 타격으로 고쳐 RED 를 확인했다.

## Vulkan 증거

`run_molewang_tunnel_hit_trigger_visual_qa.ps1`(경로 유지, 의미는 자동 발동으로
개정): Vulkan mobile, NVIDIA GeForce RTX 5070, 2020x1246, 캡처 2장,
`molewang_tunnel_hit_trigger_visual_qa: ok`. 보스 타격 호출 0회.

| 프레임 | 상태 | SHA-256 |
|---|---|---|
| `01_pre_start_frame_card_charging.png` | 쿨다운 1/60 잔여, 카드 charging(무표식), 땅굴 없음 | `BF6C2FB81860F7D3A543E142D4ECEF748F6611C4E353C09FE5B93F77DC36665A` |
| `02_auto_start_frame_tunnel_dig_mound.png` | 갱신 1회로 쿨다운 만료 → 같은 프레임 casting, dig, 첫 마운드 | `5F6BBE9596B86011A04CF1ABA33907884808DDF089F81C307FBACC55FFF7CEEC` |

경로: `.godot/codex_captures/molewang_tunnel_auto_trigger_20260914/`.
기존 9단계 땅굴 실창 회귀 `run_feedback16_s3_molewang_tunnel_visual_qa.ps1`
(자동 시작 경로로 개정) 9/9, `feedback16_s3_molewang_tunnel_visual_qa: ok`.

## 남은 것

- 실플레이 확인 미실시(사용자).
- 본 트리 `molewang_tunnel_hit_trigger_visual_qa.gd` 의 타 레인 WIP 레그
  (귀환 추적 캡처 3~5, emerge 20프레임 기대)는 현행 상수 30프레임과 어긋나
  본 트리 실행이 그 레그에서 RED 다. 이 착지의 커밋본(2캡처)은 클린 트리에서
  GREEN 이며 그 WIP 는 해당 레인이 맞춘다.

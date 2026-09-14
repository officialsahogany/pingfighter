# 보스 스킬카드 쿨다운 계약

이 계약은 `StageBossVariantCatalog`가 아니라 Godot 1~8층의 **런타임 보스
스킬 HUD producer 전수**에 적용한다. 정본 씰은 `scripts/stages/stage*/` 아래에서
`get_hud_context()`를 구현하고 `*_boss_skill_hud_skills` payload를 실제 게시하는
concrete state를 발견한다. Stage 2/3의 `*_boss_variant_skill_state.gd`는 같은
concrete owner를 위임하는 router이므로 중복 보스로 세지 않는다.

현재 전수는 14보스·39스킬이다.

- Stage 1: 달지, 각시탈, 포도대장
- Stage 2: 청린귀, 지굴왕, 거미각시
- Stage 3: 연묘, 포웅귀, 옥토선자
- Stage 4: 퐁크
- Stage 5: 홍련
- Stage 6: 테트리서
- Stage 7: 아카무
- Stage 8: 미노타우로스 placeholder

### 피드백13 무접촉 프레임 감사

`time`/`deferred_time` 카드의 `progress`는 발동 게이지나 점수 해금과 합성하지
않고 오직 쿨다운 레일을 게시한다. 자원 계약을 유지하는 보스는 게이지·상호배제·타격
대기까지 포함한 실제 발동 가능 여부를 production activation predicate와 같은
`ready`로 게시한다. BG 변환 대상인 지굴왕·거미각시·포웅귀·옥토선자는 게이지와
확률 발동을 모두 폐기한 cooldown-only owner이므로 `activation_gauge_*` 필드를
게시하지 않는다.

### 피드백16 지굴왕 땅굴파기 readiness

지굴왕 `tunnel_raid` 카드의 `ready`는 런타임 발동 owner인
`stage2_molewang_boss_state.gd`의 `can_activate_tunnel(context)` 결과를 그대로
게시한다. 즉 25초 쿨다운이 0 이하이고, 할퀴기 시전이 비활성이고, 공이 활성
상태이고, serve 대기 중이 아니며, 링펫 꼭두각시 같은 다른
scripted boss owner가 없어야 한다. HUD만 이 gate 일부를 생략해 ready를 먼저
표시하거나 production update만 별도 조건을 더하는 이중 predicate는 금지한다.

발동 시점(사용자 결정 2026-09-14, 2026-09-03 타격 발동 계약 번복): `tunnel_raid`는
`instant` 카드이며 같은 술어가 참이 되는 첫 production `update()` 프레임에
`_try_activate_tunnel`이 자동으로 시작한다. `register_boss_hit()`은 땅굴을 시작하지
않고 `spinning_claw`만 소유한다. 결계에 막힌 자동 시작도 25초를 재장전한다. 정본:
`docs/molewang_tunnel_auto_trigger_report.md`.

### BG-1~BG-4 cooldown-only 변환

- 지굴왕: `tunnel_raid` 25초, `spinning_claw` 20초.
- 거미각시: `web_trap` 30초, reactive `web_rescue` 25초.
- 포웅귀(FB23-C): 재충전은 `deadly_hug` 60초, `cotton_throw` 25초,
  `cotton_bomb` 18초, `heart_beam` 15초. 첫 대기는 각각 15/12/9/9초를
  유지한다(`min(총량, 기존 초기값)`, `0 < initial <= total`). 사혼포옹이
  첫 판에서 지나치게 늦게 등장하지 않도록 첫 대기와 반복 간격을 구분한다.
  동시 ready 타격 우선순위는 cotton throw → cotton bomb →
  deadly hug → heart beam이다.
- 옥토선자: `mirror_world` 70초, `size_shift` 6초, `rabbit_projectile` 8초.
  경화수월은 원본과 같이 공 활성·serve 대기 아님·경쟁 scripted boss owner 없음
  조건에서 쿨다운 단독으로 자동 발동한다. 70초 값은 사용자 지정이며, 타격 회전은
  size shift → rabbit만 유지한다.

네 owner의 `reset()`은 양수 초기 대기를 적재하고 `reset_round()`는 부분 소진
잔량을 보존한다. 실제 시전만 총량을 다시 적재하며, 결과/HUD/pressure·run snapshot은
폐기된 `boss_special_gauge` 키를 게시하지 않는다. 구버전 snapshot의 해당 키는
restore owner가 없으므로 무시한다. Stage 7 아카무 Awakening gauge는 이 변환 범위가
아니다.

`tunnel_raid.progress`는 25초 cooldown 레일만 나타낸다. 25초가 모두 흘렀어도
serve 대기/공 비활성/할퀴기 시전/경쟁 owner 상태이면 `progress=1`,
`ready=false`가 정상이다. 자원 gate는 없으며 HUD도 activation-gauge 필드를
게시하지 않는다.

아래 표는 공 접촉·득점 사건 없이 실제 `BattleEffectsUpdateController.update()`를
6프레임 호출한 감사 결과다. MF-B rev2는 Tower 원숭이 2장과 산적 1장을 포함하여 시간 레일
37개 전부 감소/증가했고, 비시간 계약 5개는
종류를 명시한 채 숫자 감소 판정에서 제외했다.

| 층/보스 | production update 종단선 | 무접촉 시간 레일 | 비시간 계약 | 결과 |
|---|---|---|---|---|
| 1 달지 | controller → 달지 cooldown state | spinning_top, whip | 없음 | 기존 GREEN |
| 1 각시탈 | controller → 각시탈 cooldown state | fan_throw, fan_wind | 없음 | 기존 GREEN |
| 1 포도대장 | controller → 포도대장 cooldown state | arrest_rope, patrol_guards | 없음 | 기존 GREEN |
| 1 산적 이벤트 | controller → tower_sanjeok_combat_state | sanjeok_club_strike | 없음 | 30초, 무접촉 6프레임 정확히 0.1초 감소, 실제 boss-hit 발동과 round/cast 취소 잔량 보존 |
| 2 청린귀 | controller → Stage 2 variant router → 청린귀 state | jungle_quake, speed_defense, water_cannon | 없음 | water_cannon 점수-lock의 progress 덮어쓰기 제거 |
| 2 지굴왕 | controller → Stage 2 variant router → 지굴왕 state | spinning_claw, tunnel_raid | friend_moles(event_cycle) | 게이지 합성 제거, tunnel_raid shared predicate 봉인 |
| 2 거미각시 | controller → Stage 2 variant router → 거미각시 state | spider_rage, web_rescue, web_trap | 없음 | web_trap 게이지 합성 제거, spider_rage 해금 후 50초 레일 전환 |
| 2 원숭이 이벤트 | controller → tower_monkey_combat_state | monkey_banana_slice, monkey_wild_roar | 없음 | 18/27초, 무접촉 6프레임 각각 정확히 0.1초 감소, round/cast 취소 잔량 보존 |
| 3 연묘 | controller → Stage 3 variant router → 연묘 state | curse_chest, psycho_ball, tear_shower | 없음 | 기존 GREEN |
| 3 포웅귀 | controller → Stage 3 variant router → 포웅귀 state | cotton_bomb, cotton_throw, deadly_hug, heart_beam | 없음 | 4카드 게이지 합성 제거 |
| 3 옥토선자 | controller → Stage 3 variant router → 옥토선자 state | mirror_world, rabbit_projectile, size_shift | 없음 | 3카드 게이지 합성 제거 |
| 4 퐁크 | controller → pillar background → map state → Ponk state | magnetic_field, meditation | illusion_ripple(score_latched) | 기존 GREEN |
| 5 홍련 | controller → Hongryun state | hongryun_fireball | hongryun_inferno(resource_gauge) | 기존 GREEN |
| 6 테트리서 | controller → Tetriser state | stage6_guard, stage6_tetro_drop, stage6_wall | stage6_super(resource_gauge) | 기존 GREEN |
| 7 아카무 | controller → Akamu state | stage7_clone, stage7_cloud, stage7_shuriken, stage7_superspeed | 없음 | 기존 GREEN |
| 8 미노타우로스 | controller → Minotaur state | 없음 | stage8_earthquake(placeholder) | route 감사, 숫자 감소 비대상 |

보스 목록을 별도 상수로 손 관리하지 않는다. `scripts/stages/stage*`와
`scripts/tower_ascent`의 `get_hud_context()` 소유자가 런타임 HUD payload를
게시하면 탐색 결과에 자동 진입하며, metadata나 시전 fixture가 없으면 씰이 RED가
된다. 시전 fixture는 발견된 스킬을 production activation owner로 통과시키는
adapter일 뿐이며 보스 전수 목록의 원천이 아니다.

MF-B rev1은 `monkey_boss_skill_hud_skills`의 두 ID를 자동 발견 결과에서 요구한다.
전수 검증 후 `EVENT_PRODUCER=tower_monkey_combat_state … CARDS=2 … GREEN=true`를
출력한다. `BOSS_SKILL_CARD_OMIT_EVENT_DISCOVERY_FIXTURE=1`은 Tower 디렉터리를
발견에서 제외하는 의도한 RED다. 기준 `d045f35d3`는 원숭이 없이 14보스/39스킬로
통과했으며, rev1은 15보스/41스킬을 검사한다.

산적 착지 `63845dfd3` 위의 rev2는 같은 자동 탐색으로 16보스/42스킬을 검사한다.
산적의 `on_boss_hit` 시전 adapter는 실제 `register_boss_hit()`를 호출하며,
무접촉 검사는 산적 전용 deps를 생산 effects controller로 보낸다.
`ROUND_PRESERVE=37`, `ROUND_RESET_EXCEPTIONS=1`, `ROUND_CAST_CANCEL=9`를 검증하고
원숭이 카드 2장의 `GREEN=true` 출력과 프레임 11 투척 계약을 유지한다.

## 카드 payload

모든 카드는 다음 키를 낸다.

- `id`: 보스 안에서 안정적인 스킬 ID.
- `status`: 현재 상태. 최소 `charging`, `ready`, `casting`을 구분한다.
- `cooldown_remaining`: 다음 발동까지 남은 시간, tick 또는 자원량.
- `cooldown_total`: 진행률 분모. 항상 epsilon보다 커야 한다.
- `progress`: 기본 레일은
  `clamp(1.0 - cooldown_remaining / cooldown_total, 0.0, 1.0)`.
- `ready`: 실제 발동 가능 상태.
- `cooldown_contract`: 아래 계약 종류 중 하나.
- `initial_ready_allowed`: 전투 첫 publication에서 즉시 ready인 명시적 디자인
  예외인지 여부.
- `trigger_type`: 표시 전용 발동 분류. 공용
  `BossSkillTriggerClass.TRIGGER_INSTANT` 또는
  `BossSkillTriggerClass.TRIGGER_ON_BOSS_HIT` 중 하나다.
- `round_transition_policy`: time 계열 쿨다운을 라운드마다 다시 채우는 명시적
  예외에만 `reset`을 게시한다. 생략값은 `preserve`다.
- `round_transition_reason`: `round_transition_policy=reset`이면 필수인 안정적 근거 ID.
- `implemented`: `placeholder`이면 반드시 `false`.

시간 카드의 `progress`에는 접촉으로 차는 boss gauge, score unlock, 상호배제 같은
희소 발동 gate를 `min()`으로 합성하지 않는다. 그런 gate는 `ready`와 선택적
`activation_gauge_*`에 남겨, 카드의 쿨다운 움직임과 실제 발동 가능 상태를 동시에
정직하게 게시한다.

기존 렌더러 호환 키(`active`, `cooldown`, `cooldown_progress` 등)는 소비자가
남아 있는 동안 유지한다. 계약 판정의 정본은 `cooldown_remaining`,
`cooldown_total`, `progress`, `ready`다.

`trigger_type`은 발동 로직의 switch가 아니다. production activation owner가 먼저
정본이고, payload 선언은 그 실동작을 설명한다. `instant`는 레일/사건 조건이
충족되는 즉시 owner가 발동하는 카드, `on_boss_hit`는 레일이 가득 찬 뒤 다음 정상
보스 타격을 기다리는 카드다. 공통 카드 렌더러는 `on_boss_hit`에만 채움 다겹 주사
타격 인장을 우상단에 그린다(피드백22-17. 형태·색·밝기 규칙은 GRT-060 "타격 표식
형태 규칙"이 정본이다). `instant`와 선언 없는 링펫 카드는 무표식이 기본이다.

## reset, reset_round, 진행, 재충전

`time` 스킬은 스킬별 `*_INITIAL_COOLDOWN_*` 상수를 선언하고 `reset()`에서
`remaining = initial > 0`, `total > 0`, `progress < 1`, `ready = false`로
시작한다. 초기값 0은 카드를 첫 프레임부터 100%로 만드는 즉시-ready 선언이므로
암묵적으로 쓰지 않는다. 정말 즉시 시전이 디자인이면
`initial_ready_allowed=true`를 payload에 명시하고 이 문서에 이유를 기록한다.
현재 허용 예외는 0개다.

`reset()`은 매치/스테이지 전체 리셋이다. 양수 초기 대기값으로 다시 채우는 것이
맞다. `reset_round()`는 득점 뒤 다음 라운드로 넘어가는 경계다. 여기서는 게이지,
활성 플래그, 연출 타이머, 투사체를 각 보스의 라운드 규칙에 맞게 정리하되 이미
흐른 cooldown 잔량은 보존한다. 시전 중이던 스킬도 `casting -> charging`으로
취소하지만, 그 취소가 cooldown을 0 또는 초기값으로 덮어쓰면 안 된다.

라운드 전환 숫자 계약은 기존 `cooldown_contract` metadata로 나눈다.

| 계약 | `reset_round()` 계약 | 전수 씰 |
|---|---|---|
| `time` | 부분 소진 잔량 보존 | 기본 보존 |
| `deferred_time` | arm된 랜덤/스케줄 잔량 보존 | 기본 보존 |
| `event_cycle` | 남은 physics tick 보존 | 기본 보존 |
| `score_latched` | 라운드가 latch 발동 경계일 수 있음 | 숫자 동등성 제외, latch 시전 계약으로 검사 |
| `resource_gauge` | 보스별 round carry/reset 규칙 적용 | 숫자 동등성 제외, 자원 충전 계약으로 검사 |
| `placeholder` | 실행 owner 없음 | 숫자 동등성 제외, unavailable 계약으로 검사 |

time 계열을 정말 라운드마다 재시작해야 한다면 암묵적으로 덮어쓰지 않는다.
`round_transition_policy=reset`과 `round_transition_reason`을 카드에 게시하고 씰과
이 문서에 근거를 등재해야 한다. 현재 유일한 예외는 홍련 화염탄이다. 원본/상태
주석의 “라운드 시작 2.5초 후 활성” 오프닝 스케줄 때문에 매 라운드
`FIREBALL_INITIAL_DELAY_SEC`로 재장전하며 reason은 `per_round_opening_delay`다.
청린귀 `speed_defense`는 라운드 직후 3초 serve-grace를 카드에 잠시 게시하지만
실제 25초 interval인 `speed_defense_since_activation`은 보존한다. 씰은 이 연출
lock이 아니라 실제 cooldown owner의 잔량을 비교한다.

전수 라운드 레그를 처음 적용하면서 2~3층 진단 대상 밖의 Stage 4 퐁크에서도
자기역장과 명상이 각각 25초·18초 총량으로 되감기는 결함을 실측했다. 두 스킬은
라운드 재시작 근거가 없는 일반 `time` 레일이므로 활성/연출 정리만 유지하고 잔량을
보존한다. 별도 reset 예외로 등록하지 않는다.

각 activation owner는 시전 성공 뒤 양수 cooldown 또는 양수 재충전 자원을
복구한다. 다음 production update/event를 진행하면 remaining은 줄고 progress는
늘어야 한다. float 레일은 `<= epsilon` / `> epsilon` 밴드로 판정하고 정확한
`== 0.0` 또는 `is_equal_approx()` write gate에 의존하지 않는다(GRT-037).

쿨다운 감소 owner는 production에서 정확히 한 경로다. Stage 1~3과 5~8은
`battle_effects_update_controller.gd`가 활성 state의 `update()`를 한 번 호출하고,
Stage 4는 controller → pillar background → map state → Ponk state 한 체인으로
호출한다. ball/effects 양쪽이 같은 state를 갱신하는 2배속 경로는 금지한다
(GRT-018).

공 접촉·득점·희소 사건이 전혀 없어도 전투 중인 매 production frame에서
`time`/`deferred_time` 잔량은 감소하고 카드 `progress`는 증가해야 한다. 점수로
잠긴 청린귀 물대포와 별도 resource-gauge 카드도 이 쿨다운 레일을 0으로 덮지
않는다. BG 변환 네 보스는 cooldown-only이지만 상호배제·reactive event·타격 대기
조건은 계속 실제 `ready` predicate에 포함되므로 쿨다운 진행만으로 event gate를
우회하지 않는다.

## 계약 종류

- `time`: 초 기반 레일. reset 후 진행하고 시전 종료/성공 뒤 양수로 재충전한다.
- `deferred_time`: 첫 publication은 비활성·비-ready로 게시하고 첫 live update가
  양수 랜덤/스케줄 레일을 arm한다. 아카무 수리검처럼 0/0 표면만으로 결함 판정을
  내릴 수 없는 경우다.
- `event_cycle`: 고정 physics tick 레일. `friend_moles`처럼 score unlock과
  active window를 가지며 live tick마다 정확히 한 tick 진행한다.
- `score_latched`: `illusion_ripple`처럼 점수 사건 뒤 라운드나 unlock 상태에
  발동하는 latch. 양수 total과 score/cast 전이를 게시한다. `spider_rage`는 점수
  해금만 유지하고 첫 해금 시전 뒤에는 50초 `time` 레일을 사용한다.
- `resource_gauge`: 홍련폭염의 용구슬과 테트리서 필살 게이지처럼 사건/전투
  update가 자원을 채운다. HUD에는 `remaining = total - current`를 게시해 같은
  progress 식을 유지한다.
- `placeholder`: 아직 시전 owner가 없는 명시적 빈 슬롯. 양수 total,
  `implemented=false`, `ready=false`, `progress<1`이어야 한다.

## 초기 대기값 판단

기본 청린귀는 지진 40초, 물대포 30초, 속도방어 25초를 초기 대기로 쓰고,
기본 연묘는 눈물 25초, 저주상자 35초, 사이코볼 70초를 채운 채 시작한다. 따라서
전투 시작 직후 모든 보스 스킬을 즉시 발동시키는 것이 기존 의도가 아니다.
2~3층 신규 보스에는 이미 첫 시전 뒤 사용하던 재충전 총량을 초기값으로 재사용했다.

| 보스 | 스킬 | 초기 대기 | 근거 |
|---|---|---:|---|
| 지굴왕 | tunnel_raid | 25초 | `TUNNEL_COOLDOWN_SEC` |
| 지굴왕 | spinning_claw | 20초 | `SPINNING_CLAW_COOLDOWN_SEC` |
| 지굴왕 | friend_moles | 2880 tick(40초) | `FRIEND_MOLES_COOLDOWN_TICKS` |
| 거미각시 | web_trap | 30초 | `WEB_TRAP_COOLDOWN_SEC` |
| 거미각시 | web_rescue | 25초 | `WEB_RESCUE_COOLDOWN_SEC` |
| 거미각시 | spider_rage | 50초 | 점수 4점에서 즉시 1회 시전 후 `RAGE_COOLDOWN_SEC`, 라운드 잔량 보존 |
| 포웅귀 | cotton_throw | 12초 | `COTTON_THROW_INITIAL_COOLDOWN_SEC`; 재충전 25초 |
| 포웅귀 | cotton_bomb | 9초 | `COTTON_BOMB_INITIAL_COOLDOWN_SEC`; 재충전 18초 |
| 포웅귀 | deadly_hug | 15초 | `DEADLY_HUG_INITIAL_COOLDOWN_SEC`; 재충전 60초 |
| 포웅귀 | heart_beam | 9초 | `HEART_BEAM_INITIAL_COOLDOWN_SEC`; 재충전 15초 |
| 옥토선자 | mirror_world | 70초 | `MIRROR_COOLDOWN_SEC` |
| 옥토선자 | size_shift | 6초 | `SIZE_SHIFT_COOLDOWN_SEC` |
| 옥토선자 | rabbit_projectile | 8초 | `RABBIT_COOLDOWN_SEC` |
| 아카무 | 그림자분신 | 8초 | 기존 시전 완료 재충전 `COOLDOWN_SEC` |
| 아카무 | 구름장막 | 15초 | 기존 균등 범위 10~20초의 기대값 midpoint |

구름장막 초기값은 최소 10초나 최대 20초로 치우치지 않는 균등 범위의 기대값
15초다. reset에서 RNG를 소비하면 전투 RNG 순서가 바뀌므로 deterministic
midpoint를 사용한다. 첫 시전 이후에는 기존대로 10~20초를 다시 roll하며,
`cooldown_remaining`과 `cooldown_total`을 같은 양수 값으로 재장전한다.

1층 세 보스는 별도 cooldown state를 쓴다. runtime timer 0 / duration 양수는
progress 0 / not-ready를 뜻하며 update가 timer를 채우는 반대 방향 레일이다.
아카무 수리검도 첫 live tick에서 8~25초 스케줄을 arm하는 정상
`deferred_time`이고, 극정호신은 Awakening 첫 공개 시 50초 레일을 arm한다.
표면의 reset 숫자만 보지 않고 첫 publication과 live owner를 함께 판정한다.

## 봉인

정본은 `res://tests/boss_skill_card_cooldown_contract_smoke.gd`이다. 성공 마커는
실제 발견한 보스/스킬/계약 종류 수를 출력한다.

```powershell
./tools/run_smoke_tests.ps1 -Tests res://tests/boss_skill_card_cooldown_contract_smoke.gd
$env:BOSS_SKILL_CARD_ZERO_INITIAL_FIXTURE='1'
./tools/run_smoke_tests.ps1 -Tests res://tests/boss_skill_card_cooldown_contract_smoke.gd
Remove-Item Env:BOSS_SKILL_CARD_ZERO_INITIAL_FIXTURE
$env:BOSS_SKILL_BLOCK_AUTO_TRIGGER_FIXTURE='1'
./tools/run_smoke_tests.ps1 -Tests res://tests/boss_skill_card_cooldown_contract_smoke.gd
Remove-Item Env:BOSS_SKILL_BLOCK_AUTO_TRIGGER_FIXTURE
$env:BOSS_SKILL_CARD_ZERO_ROUND_RESET_FIXTURE='1'
./tools/run_smoke_tests.ps1 -Tests res://tests/boss_skill_card_cooldown_contract_smoke.gd
Remove-Item Env:BOSS_SKILL_CARD_ZERO_ROUND_RESET_FIXTURE
$env:BOSS_SKILL_NO_CONTACT_TICK_REMOVAL_FIXTURE='1'
./tools/run_smoke_tests.ps1 -Tests res://tests/boss_skill_card_cooldown_contract_smoke.gd
Remove-Item Env:BOSS_SKILL_NO_CONTACT_TICK_REMOVAL_FIXTURE
```

첫 명령은 현재 14보스·39스킬의 required keys, 양수 total, reset 비-ready,
여러 tick/event의 progress 변화, production 시전 owner, 재충전, 단일 update owner를
전수 검사하고, 39개 전부의 `trigger_type` 존재와 실동작 분류 일치를 함께 봉인한다.
현재 발동 분류는 `TRIGGER_INSTANT=22`, `TRIGGER_ON_BOSS_HIT=17`이고 계약 분포는
`TIME=33 DEFERRED_TIME=1 EVENT_CYCLE=1 SCORE_LATCHED=1 RESOURCE_GAUGE=2 PLACEHOLDER=1`이다.
이 중 라운드 숫자 검사는 time/deferred/event 35개를 전수로 돌며,
`ROUND_PRESERVE=34`, 명시적 홍련 예외 `ROUND_RESET_EXCEPTIONS=1`을 출력한다.
지굴왕·옥토선자 6스킬은 활성 시전 취소 뒤에도 재장전 잔량이 보존되는지 별도
`ROUND_CAST_CANCEL=6` 레그로 확인한다.

두 번째 명령은 새 전수 범위인 Stage 7 아카무 `stage7_clone` 초기값을 0으로
되돌리는 반증 픽스처이며 반드시 러너 RED여야 한다. 씰은 focused CI와 pre-push
두 목록에 같은 경로로 등재한다. 세 번째 명령은 `instant`로 선언된 1층 자동 스킬의
production activation을 막는다. 레일이 가득 찬 뒤에도 발동하지 않으므로 반드시
RED여야 한다. 네 번째 명령은 지굴왕 `spinning_claw`의 `reset_round()` 직후 잔량을
0으로 만드는 test-only 반증이며 반드시 RED여야 한다.

마지막 반증 명령은 포웅귀의 실제
`BattleEffectsUpdateController → stage3_boss_variant_skill_state` dependency를
test-only로 제거한다. 무접촉 6프레임 뒤 4개 time cooldown과 card progress가 모두
정지해 반드시 RED다. 정상 마커는
`BOSSES=14 TIMED_SKILLS=33 EXCLUDED_NON_TIME=6 FRAMES=6 CONTACTS=0
PRODUCTION_ENTRY=true`를 출력한다.

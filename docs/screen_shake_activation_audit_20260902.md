# 화면 흔들림 활성점 감사 — 2026-09-02

## 범위와 계수

`godot/scripts/**/*.gd`에서 `set_screen_shake`, `max_screen_shake`,
`max_sustained_screen_shake`, `max_decaying_screen_shake`를 전수 검색했다. 검색 결과의
API 정의는 4개이며,
같은 이벤트의 `max`/`set` 호환 분기 중복 15줄, 현재 어떤 생산 소비자도 참조하지
않는 `commando_supply_drop_crash_response.gd`의 휴면 헬퍼 1줄을 제외하면 생산
활성점은 61개다. 휴면 헬퍼는 삭제하지 않았으며 재연결 시 별도 활성점으로 다시
감사해야 한다.

R6 재감사에서 폭화탄·바주카는 축별 선형 감쇠 채널로, 딸기 3종은 사각 채널의
`frames / 60.0`, `intensity_px`로 복원했다.
Godot 전용 값은 범위 확장을 피하려고 유지했다. 아래의 `검토` 표시는 새 사각
포락에서 2px 미만일 수 있어 2px로 올릴지 호출 자체를 제거할지 연출 판단이
필요하다는 뜻이다.

## R6 보정 선례 전수 재검색 (2026-09-05)

| 검색식 | 생산 호출자 결과 | 판정 |
|---|---:|---|
| `40.0 / 30.0` 및 화면 흔들림 문맥의 `/ 30.0` | 0 | 옛 2배 길이 보정 제거 |
| `9.0 / 35.0` | 0 | 옛 35px→9px 강도 보정 제거 |
| `GRENADE_SCREEN_SHAKE` | 폭화탄 정본 3상수와 그 소비/씰만 존재 | 타 호출자의 보정 선례 재사용 없음 |

딸기 원본 근거는 현재 레거시 정본 `pingfighter.py:43284-43285`,
`:43302-43303`, `:43589-43590`이다. 폭화탄은 `:54445`, `:95861-95866`,
바주카는 `:112103`, `:95854-95859`에서 재도출했다. 폭렬화통은 공용 사각
채널 원본과 일치하므로 이번 배치에서 값을 바꾸지 않았다.

## 동적 전달 호출자 재도출 (2026-09-09)

R6 은 `동적 유지`/`동적 검토` 로 표시한 행(4·21·40)에서 **라우터까지만** 보고
실제 상수를 따라가지 않았다. 사용자 보고(천뢰진경 스턴공 명중 흔들림 과다)로
그 행들을 끝까지 추적해 9/3 이전 감쇠 의미론에 맞춘 보정값 3건과 인자 순서
뒤바뀜 1건을 찾았다. 넷 다 2026-09-03 사각 포락 복원 이전 커밋이다.

| 행 | 호출자 | 변경 전 | 변경 후 | 근거 |
|---:|---|---|---|---|
| 40 | 천뢰진경(라그나로크) 스턴공 명중 | `1.38s`, `22px` 사각 | `18/60s`, `14px` 사각 | `pingfighter.py:174358-174359` |
| 10 | 화력지원 폭발 | `1.6s`, `10px` 사각 | `0.8s`, `16px` 선형 감쇠 | Python 정본 없음, 저작 시 감쇠 포락(`10 x 1.6 = 16px`, `1.6 / 2 = 0.8s`) |
| 30 | 링펫 지면 강타 | `0.60s`, `24px` 사각 | `0.30s`, `14.4px` 선형 감쇠 | 저작 주석이 "14.4px peak, decaying over ~0.30s" 로 의도를 명시 |
| 21 | 링펫 개틀링 마운트/발사 | `(2.0, 0.08)`, `(3.0, 0.15)` | `(0.08, 2.0)`, `(0.15, 3.0)` | `_trigger_feedback_shake(registry, amount, intensity)` 인자 순서 |

개틀링은 강도가 서브픽셀이라 감쇠 채널에서는 안 보였지만, 사각 포락에서는
`max_screen_shake` 가 타이머와 강도를 **축별로 따로** `max` 하므로 2~3초 동안
흔들림 타이머를 붙잡아 그 사이 발생한 다른 흔들림의 지속을 같이 늘렸다.

씰: `screen_shake_caller_parity_smoke`(화력지원),
`ragnarok_hammer_port_smoke`, `lingpet_headbutt_skill_smoke`,
`lingpet_gatling_burst_skill_smoke`,
`commando_firearm_projectile_impact_state_smoke`(화력지원 채널 분리).

실창 Vulkan 씰: `run_screen_shake_caller_envelope_visual_qa.ps1`. 네 생산
호출자를 실제로 무장시킨 뒤 프레임마다 생산 진폭으로 플레이필드를 옮겨 그려
정지 프레임과 픽셀 변화를 잰다. 측정값(RTX 5070, Forward Mobile, 2020x1246):

| 케이스 | 최고 진폭 | 첫 프레임 변화 | 하드 스톱 | 그 프레임의 폐기값 |
|---|---:|---:|---:|---:|
| 천뢰진경 명중 | 14.00px | 149,639px | 18프레임에서 0px | 22.00px (162,554px) |
| 화력지원 폭발 | 16.00px | 153,519px | 48프레임에서 0px | 10.00px (139,259px) |
| 링펫 지면강타 | 14.40px | 151,068px | 18프레임에서 0px | 24.00px (165,771px) |
| 링펫 개틀링 | 2.00px | 110,945px | 5프레임에서 0px | 0.08px(서브픽셀) |

교차 오염 레그: 개틀링 직후 랠리 타격(`0.12s / 4px`)을 걸면 수정본은 랠리
자기 정지 프레임(8)에서 `0.00px / 0px` 로 끝나지만, 인자 뒤바뀐 폐기값에서는
같은 프레임에 `4.00px / 118,036px` 로 계속 흔들린다. 개틀링 폐기값은 진폭이
서브픽셀이라 자기 가시성으로는 반증되지 않으므로 이 레그가 정본 반증이다.

## 생산 활성점 61개

| # | 소유자 / 이벤트 | 요청값 또는 전달식 | 판정 |
|---:|---|---|---|
| 1 | `ball_round_controller.gd` 라운드 피드백 | `0.10, 3.0` | 유지 |
| 2 | `ball_motion_event_processor.gd` 접촉 A | `0.035, 1.1` | 검토 |
| 3 | `ball_motion_event_processor.gd` 접촉 B | `0.035, 1.0` | 검토 |
| 4 | `active_item_effect_feedback.gd` 공용 아이템 피드백 | `shake_amount, shake_duration` | 동적 검토 |
| 5 | `commando_emergency_supply_state.gd` 긴급 보급 | `0.08, 2.0` | 유지 |
| 6 | `cheongringwi_vision_chosik_state.gd` 지맥 진입 | 계산식 | 유지 |
| 7 | `cheongringwi_vision_chosik_state.gd` 지맥 펄스 | `0.040+ratio*0.025, 1.6+ratio*1.2` | 검토 |
| 8 | `cheongringwi_vision_chosik_state.gd` 지맥 종료 | 계산식 | 유지 |
| 9 | `commando_firearm_hit_feedback_dispatcher.gd` 총기 프로필 | 프로필, 기본 `0.04, 1.2` 사각(바주카 전용 감쇠와 분리) | 검토 |
| 10 | `commando_firearm_hit_feedback_dispatcher.gd` 폭발 프로필 | 화력지원 `0.8s`, `16px` 감쇠 / 바주카 `10/60`, X `6`, Y `4.8` 감쇠 | 둘 다 저작 포락 복원(9/9) |
| 11 | `lingpet_bomb_surprise_skill.gd` 소폭발 | `0.035, 0.80` | 검토 |
| 12 | `lingpet_bomb_surprise_skill.gd` 대폭발 | `0.080, 1.40` | 검토 |
| 13 | `blacksmith_thor_shield_state.gd` 방패 접촉 | `0.018, 0.55` | 검토 |
| 14 | `boss_skill_parry_gate.gd` 패리 | `0.025, 0.55` | 검토 |
| 15 | `wall_bounce_controller.gd` 벽 반사 | 계산식 | 유지 |
| 16 | `paddle_bounce_rally_feedback_router.gd` 패들 반사 | `0.075..0.10, 2.2..2.6` | 유지 |
| 17 | `commando_supply_drop_state.gd` 항공기 추락 | `0.20, 7.0` | 유지 |
| 18 | `lingpet_dragon_breath_skill.gd` 용숨결 | `0.05, 1.5` | 검토 |
| 19 | `stage3_kuromi_awakening_state.gd` 각성 진행 | `0.10+progress*0.12, 7+progress*8` | 유지 |
| 20 | `stage3_kuromi_awakening_state.gd` 각성 파열 | `0.35, 15.0` | 유지 |
| 21 | `lingpet_gatling_burst_skill.gd` 개틀링 | `0.08, 2.0` / `0.15, 3.0` | 인자 순서 수정(9/9) |
| 22 | `stage3_teddy_bear_boss_state.gd` 테디 타격 | `0.10, 5.0` | 유지 |
| 23 | `stage3_psychoball_state.gd` 사이코볼 | `0.12, 7.0` | 유지 |
| 24 | `stage5_hongryun_state.gd` 홍련 연출 | `0.05*scale, 1.2*scale` | 검토 |
| 25 | `active_item_throw_grenade_flare.gd` 폭화탄 | `40/60`, X `12`, Y `10` 감쇠 | 원본 복원 |
| 26 | `active_item_throw_dynamite.gd` 폭렬화통 | `0.67, 35.0` 사각 | 값 불변(판정 대기) |
| 27 | `active_item_throw_molotov.gd` 주 폭발 | `0.10, 3.0` | 유지 |
| 28 | `active_item_throw_molotov.gd` 잔불 | `0.05, 1.5` | 검토 |
| 29 | `active_item_throw_spider_mine.gd` 거미 지뢰 | `0.18/0.08, 5.0/2.0` | 유지 |
| 30 | `lingpet_headbutt_skill.gd` 지면 강타 | `0.30s`, `14.4px` 감쇠 | 저작 포락 복원(9/9) |
| 31 | `active_item_throw_tear_gas.gd` 최루탄 | `0.07, 2.0` | 유지 |
| 32 | `stage2_arachne_boss_state.gd` 아라크네 | `0.10, 4.0` | 유지 |
| 33 | `stage2_boss_rage_coordinator.gd` 분노 | `duration_sec, strength` | 동적 유지 |
| 34 | `stage2_molewang_boss_state.gd` 몰왕 | `0.10, 4.0` | 유지 |
| 35 | `stage2_quake_coordinator.gd` 지진 | `0.040+ratio*0.025, 1.6+ratio*1.2` | 검토 |
| 36 | `horn_strawberry_bomb_state.gd` 딸기 폭탄 | `8/60, 12px` 사각 | 원본 복원 |
| 37 | `horn_strawberry_eat_state.gd` 딸기 꼭지 | `12/60, 15px` 사각 | 원본 복원 |
| 38 | `horn_strawberry_horn_charge_state.gd` 뿔 돌진 | `24/60, 35px` 사각 | 원본 복원 |
| 39 | `stage2_rock_feedback_coordinator.gd` 바위 | `0.045, 2.2` | 유지 |
| 40 | `mythic_item_audio_router.gd` 신화 아이템 공용 | 천뢰진경 명중 `18/60`, `14px` 사각 / 그 외 `amount, intensity` | 천뢰진경 원본 복원(9/9) |
| 41 | `lingpet_solar_bolt_skill.gd` 태양탄 | `0.055, 2.0` | 유지 |
| 42 | `stage2_water_cannon_impact_coordinator.gd` 물대포 | `0.060, 3.0` | 유지 |
| 43 | `stage2_water_fragment_player_hit_applier.gd` 물 파편 | `0.048, 2.5` | 유지 |
| 44 | `lingpet_wild_roar_skill.gd` 야성 포효 | `amount, intensity` | 동적 유지 |
| 45 | `mythic_item_knee_pads_runtime.gd` 무릎 보호대 | `0.08, 3.0` | 유지 |
| 46 | `smasher_cleanse_state.gd` 정화 | `0.10, 3.0` | 유지 |
| 47 | `smasher_dash_spirit_state.gd` 대시 영체 | `0.10, 3.2` | 유지 |
| 48 | `smasher_player_dash_controller.gd` 대시 시작 | `0.12, 4.0` | 유지 |
| 49 | `smasher_player_dash_controller.gd` 대시 재시작 | `0.12, 4.0` | 유지 |
| 50 | `smasher_power_smash_motion_controller.gd` 천뢰격 | `(15+c*2)/60, 10+c*2` 지속 API | 원본 유지 |
| 51 | `smasher_recovery_state.gd` 회복 | `0.13, 4.0` | 유지 |
| 52 | `smasher_shield_kiting_state.gd` 방패 타격 | `0.11, 3.2` | 유지 |
| 53 | `smasher_warp_gate_state.gd` 워프 진입 | `0.12, 4.0` | 유지 |
| 54 | `smasher_warp_gate_state.gd` 워프 꼬리 | `0.06, 2.0` | 유지 |
| 55 | `smasher_wheel_state.gd` 바퀴 접촉 | `0.08, 6.0` | 유지 |
| 56 | `smasher_wheel_state.gd` 바퀴 강타 | `0.12, 9.0` | 유지 |
| 57 | `smasher_wheel_state.gd` 바퀴 꼬리 | `0.06, 3.0` | 유지 |
| 58 | `viper_jetpack_state.gd` 공중 타격 | `0.055, 2.2` | 유지 |
| 59 | `viper_skill_chaos_spear_runtime.gd` 혼돈의 창 시동 | `0.08, 3.5` | Godot 전용 유지 |
| 60 | `viper_skill_runtime_action_router.gd` 세린 스킬 공용 라우터 | 아래 원본 대응표 | 복원 |
| 61 | `viper_skill_wall_leap_runtime.gd` 벽도약 폭발 | `0.12, 7.0/5.2` | 유지 |

## 세린 원본 대응값

| 이벤트 | 원본 | Godot 요청 |
|---|---:|---:|
| 화랑비천각 공 적중 | 14프레임, 6px | `14/60, 6` |
| 등벽비룡각 벽 착지 | 6프레임, 3px | `6/60, 3` |
| 등벽비룡각 재등반 | 4프레임, 2px | `4/60, 2` |
| 등벽비룡각 공 적중 | 12프레임, 5px | `12/60, 5` |
| 환영비각 공 적중 | 20프레임, 8px | `20/60, 8` |
| EMP 강하 착지 | 12프레임, 4px | `12/60, 4` |
| 혼돈의 창 첫 충돌 | 14프레임, 18px | `14/60, 18` |
| 혼돈의 창 폭발 | 24프레임, 30px | `24/60, 30` |

화랑비천각 시동 `0.14, 4.5`, 등벽비룡각 시동 `0.12, 4.0`, EMP 준비
`0.08, 3.2`, 혼돈의 창 시동 `0.08, 3.5`는 Godot 전용 연출이라 유지했다.

## 2px 미만 연출 판단 요청

다음 값은 이번 패리티 변경에서 임의 상향/삭제하지 않았다.

- 즉시 2px로 상향하거나 제거 후보: 공 접촉 `1.1`, `1.0`; 토르 방패/보스
  패리 `0.55`; 폭탄 놀래키기 `0.80`, `1.40`; 용숨결 `1.5`; 화염병 잔불
  `1.5`.
- 스케일이나 프로필에 따라 2px 미만이 되는 후보: 총기 프로필 기본 `1.2`,
  홍련 `1.2*scale`, 지맥/지진 `1.6+ratio*1.2`, 공용 아이템·분노·개틀링·
  야성 포효·신화 오디오의 동적 전달값.

## 테스트 소유

- 집중 CI/pre-push: `battle_feedback_screen_shake_envelope_smoke.gd`,
  `smasher_power_smash_screen_shake_parity_smoke.gd`.
- nightly 전용 생산 호출값 단언: `viper_core_flip_port_smoke.gd`,
  `viper_marshal_kick_port_smoke.gd`, `chaos_spear_port_smoke.gd`,
  `viper_emp_strike_port_smoke.gd`.
- 실창 Vulkan 씰: `run_screen_shake_envelope_visual_qa.ps1`; 화랑비천각 생산
  적중 핸들러 직후 두 프레임의 플레이필드 픽셀 차이를 검사하고, 제거된
  `intensity * timer` 식의 0.9px 역조건도 같은 렌더 경로에서 0픽셀로 봉인한다.

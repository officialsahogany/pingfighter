# M4 수호령 비용 수리 후보 — 변경된 짝비교 계약 ACCEPT

2026-09-11 08:40, 유효 P1/P2/P3 세 쌍을 확보했다. 전−후 차이는
0.475316830 / 0.176521547 / 0.895480386ms이며 평균 0.515772921ms가
표본 표준편차 0.361182744ms보다 커서 사용자 수용식을 통과했다. 분석 exit 0.
P2/P3는 사용자 지시로 배타 입장을 해제하고 짝 내 경합 균등을 검증했다.
경합이 달랐던 P2 세 쌍은 양수 개선폭이어도 제외하고 모든 레그를 보존했다.
[최종 수용 보고서](stutter_audit_0902_m4_contention_acceptance_report.md)에
변경 근거, 사전 기준, 전체 레그, 원시 증거와 제한을 기록했다. 착지는 관제탑이 한다.

2026-09-10. owner 동기화의 반복 로드아웃 정규화와 변경 없는 프로필 재동기화를
제거했다. 동일 소스 스위치 비교의 **D/GI 20초 진단**에서 owner 평균은
0.531618 → 0.158059ms였다. headless owner 진단은 0.681300 → 0.170807ms였다.
**아래 2026-09-10 진단 당시에는 정식 수용 레그가 0개였다.** 현재 수용 결과는 위 갱신과 최종 보고서를 따른다.

2026-09-11 수용 설계는 [세 쌍 교대 계약](stutter_audit_0902_m4_paired_acceptance_contract.md)으로
수정됐다. 아래 진단·수리·동작 씰 증거는 그대로 보존하며, 조건별 평균 비교는 더 이상 쓰지 않는다.

## 후보와 증거 경계

- 후보 트리: `E:/codex_tmp/bosspong_m4_guardian_03d23dc9d`
- 브랜치: `codex/m4-guardian-cost-20260910`
- base HEAD: `03d23dc9d5c1e8c77f8b8ec7539ffe2d73af6d28`
- 선행 소스: `E:/codex_tmp/bosspong_m3_loadout_03d23dc9d`의 같은 base + 미커밋 Godot 62파일.
- 초기 측정 당시 M4 변경은 미커밋·미스테이징이었다. 수용 후 사용자 지시로
  M4 소유 21경로만 격리 브랜치에 보존 커밋한다. 본 트리 편집·통합·푸시는 하지 않는다.
  착지는 관제탑이 한다. base SHA를 완성된 후보 커밋으로 읽으면 안 된다.
- 증거 루트 `EVIDENCE` = `D:/tmp/stutter_audit_0902/m4_guardian_20260910`.
- `m3_inherited_source.json`은 상속 62파일 영수증이다. `m4_owned_manifest.json`과
  `m4_owned.patch`는 **M3 후보에 더해지는 M4 소유 변경만** 담는다. 상속 변경을 M4 성과로 세지 않는다.
- 생성 전 lifecycle PreviewCreate/Create, 명시적 `PlannedCacheGiB=30`, 80GiB reserve를 확인했다.
  격리 캐시는 M3 소스 및 `.import` 해시 일치 항목만 독립 복사했다. 전체 `.godot` 공유나
  headless import를 하지 않았다. 캐시 영수증 `cache_*.json`을 보존한다.

## 먼저 수행한 귀속과 두 기존 함정

코드 수리 전 작성한 [첫 귀속 산출물](stutter_audit_0902_m4_attribution_first.md)에
M3 G1/GI1의 직접 자식 라벨 전체를 보존했다. 약 0.56ms는 미지의 단일 호출이 아니었다.

| M3 선행 측정의 잔여 분해 | G1 ms | GI1 ms |
|---|---:|---:|
| update − owner − motion | 0.555792 | 0.604074 |
| 이미 존재하던 9개 직접 자식 라벨 합 | 0.515117 | 0.559095 |
| 라벨 경계 밖 잔여 | 0.040675 | 0.044979 |

9개는 ball_hit, skill_effects, strike_arm, vfx_states, afterglow, duration,
draw_anim, advance, prewarm_step이다. 부모와 손자를 중복 합산하지 않았다.
M4는 `physics.lingpet.setup`과 owner 아래 7개 세부 라벨을 추가했다.
setup은 snapshot invalidation / pending owner flush / stage transient 검사이며,
수리 전 headless 진단의 평균 0.004340ms였다. 계측 경계와 함수 인자 평가 비용을
없어진 시간으로 취급하지 않는다. headless 숫자를 M3 D/GI 잔여에서 직접 빼지 않는다.

| 기존 함정 | 수정 전 확인한 현재 경로 | +1.19ms에 대한 답 |
|---|---|---|
| GRT-028 전체 HUD snapshot | 비소유 stage1 선행 return, 생산 rail은 `get_rail_card_surface()` 사용 | 구형 전체 snapshot 경로의 직접 기여 0. 생산 runtime에 rail 6회씩 호출한 4종 씰에서 full snapshot build 0 |
| GRT-032 멤버십의 14마리 전수 scan/deepcopy | `is_lingpet_skill → has_active_skill_entry →` 정적 index membership | 구형 scan/copy 경로의 직접 기여 0. 기존 rail 씰에서 전체 카탈로그 대조·miss·copy 격리 통과 |

이 0은 **실행되지 않는 구형 호출의 직접 기여**라는 뜻이다. 현재 HUD 전체 비용을
0ms로 타이밍 측정했다는 뜻이 아니다. 두 기존 함정은 draw 소속이므로
`physics.flow_update` 증가에 draw 비용을 합산할 수도 없다.
별개로 살아 있던 `_sync_owner → get_loadout → _normalize_loadout`의 배열 생성,
스킬 ID 정규화/카탈로그 조회가 이번 실제 표적이었다.

## 수리한 생산 경로

1. `lingpet_loadout_state.get_runtime_loadout()`은 저장 시 이미 정규화된 로드아웃을
   내부 읽기 전용 참조로 제공한다. `_sync_owner`만 이 경로로 전환했다.
   모든 생산 저장 writer를 확인했다. 외부 save/offer getter의 분리된 복사 계약은 유지한다.
2. `lingpet_guardian_run_context_coordinator.sync_current_profile()`은 profile/run/hatch
   owner identity, 로드아웃 identity, pet ID, 정수 변경 번호, duration max로 변경을 감지한다.
   안정 프레임에는 배열 키 생성·deepcopy·카탈로그 순회를 하지 않는다.
   변경 시 기존 configure/reward/hatch/rating 동기화 본문을 그대로 실행하고
   migration이 끝난 **뒤**의 변경 번호를 보관한다.
3. current profile, guardian run state, hatch roll state에 변경 번호를 추가했다.
   획득/교체/강화/부화 값/제안 프로필/restore/reset과 직접 쓰는 두 debug 필드를 추적한다.
   매 틱 줄어드는 duration remaining은 키에 넣지 않고, rating 입력인 duration max를 비교한다.
   reset에서 보관한 owner 참조를 해제한다. revision API가 없는 대역은 기존 경로로 내려간다.
4. `lingpet_cost_policy.gd`의 `STUTTER_M4_BASELINE=1`은 기존 두 비용 경로,
   `0` 또는 미설정은 최적화 경로다. 동일 소스로 BEFORE/AFTER를 뽑는다.
   두 조건에 새 계측과 변경 번호 bookkeeping은 공통으로 존재한다.
   `STUTTER_M4_PROFILE=1`일 때 세부 라벨을 기록하며 환경 변수는 프레임마다 읽지 않는다.

이동·타격·스킬·애니메이션 알고리즘, authoritative RNG, 카탈로그 내용, 지표 분석기,
레인 및 IO 정책은 수정하지 않았다.

## headless owner 진단 — 정식 레그 아님

각 행의 세 값은 **한 프로세스 안의 720틱 반복 3회**다. 100틱 warmup 후 측정했다.
production runtime/restore/grant 경로를 사용하지만 FakeOwner, 공 비활성 조건이며,
D/GI 전체 실장이나 120초 canonical 레그를 대신하지 않는다.
원본 M3 마지막 loadout row SHA-256은
`948f3105b23ceaa356a84d7d6a5b325e58d5d5a17631d0d734cc1f74432cacd8`로 고정했다.

| 실행/원본 로그 | update 반복 1 / 2 / 3 ms | update 평균 | owner 반복 1 / 2 / 3 ms | owner 평균 |
|---|---|---:|---|---:|
| 수리 전 `profile_before_2.log` | 1.441539 / 1.434794 / 1.490328 | 1.455554 | 0.660500 / 0.659469 / 0.685267 | 0.668412 |
| loadout 수리 후 `profile_after_loadout.log` | 1.167137 / 1.236997 / 1.196665 | 1.200267 | 0.382268 / 0.404494 / 0.391638 | 0.392800 |
| context 수리 후 `profile_after_context.log` | 0.719179 / 0.709051 / 0.706493 | 0.711575 | 0.133046 / 0.130499 / 0.130711 | 0.131419 |
| 동일 소스 BEFORE `profile_same_source_before_green.log` | 1.506501 / 1.493860 / 1.451846 | 1.484069 | 0.695850 / 0.681639 / 0.666411 | 0.681300 |
| 동일 소스 AFTER `profile_same_source_after_green.log` | 0.923343 / 0.917278 / 0.925928 | 0.922183 | 0.168439 / 0.170985 / 0.172999 | 0.170807 |

위 5개는 각 smoke wrapper exit 0 및 `PASS=1 FAIL=0` terminal을 확인했다.
동일 소스의 owner 차이는 0.510493ms, 약 74.9%다. **이 값으로 수용을 주장하지 않는다.**
서로 다른 시각의 진단에서 손대지 않은 이동 등도 흔들렸다. 특히 초기 context 후
0.131ms를 이후 실행의 0.171ms 대신 선택해서 개선을 부풀리지 않는다.

| 동일 소스 owner 자식 라벨 | BEFORE 평균 ms | AFTER 평균 ms |
|---|---:|---:|
| loadout | 0.283431 | 0.003102 |
| context | 0.222087 | 0.005478 |

모든 자식 라벨과 모든 반복은 `diagnostic_profiles_all.json`에 손실 없이 추출했다.
실패한 첫 실행 `profile_before_1.log`도 남겼다. 파일 이동 뒤 ok marker 이름을 맞추기
전 실행 `profile_same_source_before.log`는 engine failures=0이지만 wrapper RED였으며,
1.416992 / 1.478689 / 1.520854ms, 평균 1.472178ms를 함께 보존한다. GREEN 표에 섞지 않는다.

## D/GI 실장 진단 — 수용용 120초 canonical과 구별

기존 `run_stutter_f_probe.ps1`의 `-SamplesOnly` 진단 모드로 실행했다.
M1 D display receipt는 BEFORE/AFTER 모두 `ok=true`, Forward+, framebuffer/window
3840×2160, fullscreen, 72fps/72physics, vsync=0이다. GI fixture도 두 조건 모두
`ok=true`, `continuous_summon_verified=true`, `slots_unchanged=true`, 위의 source row SHA가 같다.
M3의 기존 제한인 fresh companion 초기화 및 perks/fusion/growth/player skill 기본 배경은
`battle.json.m3_fixture.not_reproduced` 그대로 보존했다.

| 최종 진단 | flow_update ms | guardian update ms | owner ms | guardian update 표본 수 |
|---|---:|---:|---:|---:|
| BEFORE `d_gi_diagnostic_before_preloaded.log` | 3.308683 | 1.328694 | 0.531618 | 1061 |
| AFTER `d_gi_diagnostic_after_preloaded.log` | 2.899731 | 0.949093 | 0.158059 | 1059 |
| 차이 BEFORE − AFTER | 0.408952 | 0.379601 | 0.373559 | — |

둘 다 실제 wrapper exit 0과 `STUTTER_F_PROBE_OK ... acceptance=diagnostic_only`를 확인했다.
값은 해당 20초 진단의 라벨 total/count 평균이다. canonical 유효 창 평균을 흉내 낸 값이 아니다.
두 조건 모두 외부 에디터 1개가 있었고 환경 contaminated로 기록됐다. 30초 quiet/IO admission을
받은 120초 수용 레그가 아니며, condition별 1회이므로 평균을 추가로 만들어 수용하지 않는다.
flow 차이 0.408952ms는 **0.424481379ms보다 작다.** 단일 비교 예외를 만족하지 않는다.

| D/GI owner 세부 라벨 | BEFORE ms | AFTER ms |
|---|---:|---:|
| loadout | 0.203771 | 0.002933 |
| context | 0.173595 | 0.005508 |
| loadouts_snapshot | 0.001540 | 0.001447 |
| skill_surfaces | 0.023801 | 0.022354 |
| profile_surface | 0.008338 | 0.007868 |
| snapshot_publish | 0.083226 | 0.081704 |
| extra_publish | 0.013294 | 0.013331 |

현재 D/GI BEFORE의 setup은 0.008286ms다. 모든 직접 자식의 합을 update에서 빼면
0.036554ms가 함수 경계/인자 평가/계측 hook 등을 포함하는 미세 잔여로 남는다.
이를 특정 호출의 절감이라고 추정 배분하지 않는다. 원래 약 0.56ms의 큰 덩어리는
앞의 9개 라벨로 분해됐으며, 새 owner 하위 라벨이 실제 수리 부위를 지목했다.

모든 진단 시도는 `d_gi_diagnostics_all.json`에 원본 case/log SHA와 함께 남겼다.
다음 실패 값은 버리지 않고 보존하지만 정상 표본 평균에 합치지 않는다.

| 그 밖의 D/GI 시도 로그 | wrapper | flow / update / owner ms | 원인 |
|---|---|---|---|
| `d_gi_profile_before.log` | BLOCKED exit 3 | 없음 | 초기 exclusive admission에 에디터/게임 2개 |
| `d_gi_diagnostic_before_contended.log` | RED exit 1 | 2.787463 / 1.422084 / 0.572673 | 격리 import 누락 |
| `d_gi_diagnostic_before_retry.log` | RED exit 1 | 3.753441 / 1.513950 / 0.613789 | 뒤늦게 로드된 training/result 리소스 누락 |
| `d_gi_diagnostic_before_final.log` | RED exit 1 | 3.291409 / 1.489105 / 0.597612 | result scroll import 누락 |
| `d_gi_diagnostic_before_ready.log` | RED exit 1 | 2.784083 / 1.353444 / 0.559377 | result box import 누락 |
| `d_gi_diagnostic_before_sealed.log` | RED exit 1 | 3.104025 / 1.593929 / 0.634250 | egg/campfire 직접 preload 누락 및 파생 script 오류 |

위 RED는 엔진 내부 ok/exit 0만 보고 통과시킨 적이 없다. 원인 파일은 M3 source와 import
hash가 같은 캐시로 보충했고, 결과 prewarm 의존성과 직접 preload 25개를 확인한 뒤 최종
BEFORE/AFTER를 실행했다. 모든 기존 실패 case와 픽셀 캡처도 보존했다.
실제 Vulkan 3840×2160 캡처를 직접 열어 확인했다. 이는 실장 render 확인이며,
서로 다른 실시간 게임 상황의 캡처를 pixel-equality 씰이라고 부르지 않는다.
게임플레이 불변은 아래의 고정 입력 차등 씰로 증명한다.

## 동작 불변 씰과 역검사

`stutter_m4_guardian_parity_smoke.gd`가 실제 runtime의 네 수호령을 BEFORE/AFTER
각 360틱씩 비교한다. 매 틱 전체 runtime snapshot, ball 위치/속도, owner 위치/게이지,
motion ratio, boss context, walk phase/frame, strike frame/active와 마지막 global RNG를 비교한다.
부화 값 변경, 강화, 최대 생명력, debug 게이지, save/restore, level 교체와 update skip을 포함한다.
각 종의 실제 활성 스킬을 장착하고 이동·시전·공 접촉이 각각 양수여야 통과한다.

| 종 | 이동한 틱 | 실제 시전 | 공 접촉 | 서로 다른 틱 | rail full snapshot build |
|---|---:|---:|---:|---:|---:|
| orosha | 258 | 1 | 1 | 0 | 0 |
| maribo | 134 | 1 | 5 | 0 | 0 |
| rabi | 206 | 1 | 5 | 0 | 0 |
| onimaru | 166 | 1 | 1 | 0 | 0 |

최종 `candidate_green.log`: wrapper exit 0, `PASS=2 FAIL=0 TOTAL=2`.
trace 원본 `parity_candidate_green.json`. rabi soul_clone의 생산 seed는 wall-clock을
포함한다. 차등 fixture에서 **그 외부 시간 입력만** 고정한 subclass를 주입했다.
생산 seed 코드는 그대로다. 초기 빈 스킬 fixture 및 clock 미고정 실패 기록도 보존하며
이를 최종 스킬 불변 증거로 사용하지 않는다.

| 고의 역검사 | orosha / maribo / rabi / onimaru 차이 틱 | wrapper |
|---|---|---|
| tick 90 hatch 변경 번호 누락 | 117 / 270 / 30 / 270 | exit 1, PASS=0 FAIL=1 |
| tick 70 실제 이동 상태 교란 | 290 / 290 / 290 / 220 | exit 1, PASS=0 FAIL=1 |

두 RED는 각각 `parity_revision_sealed_red.*`, `parity_motion_sealed_red.*`에 보존했다.
그 뒤 역검사 변수를 제거한 최종 GREEN을 다시 실행했다. 정상 비교용 state 값을
결과에 맞춰 보정하거나 다른 틱을 버리지 않았다.

추가 직접 실행: GRT-012/013 patrol/defense hold/animation freeze/ground Y 씰,
`lingpet_rail_card_shared_smoke`, `stage1_dalji_commando_hud_layout_smoke`,
`lingpet_companion_skill_effect_update_gate_smoke`, `lingpet_banana_slice_skill_smoke`,
`lingpet_headbutt_skill_smoke` GREEN. GRT-016의 기존 pending-refire idle 갱신 검사도
`stutter_m4_guardian_liveness_smoke`에서 그대로 실행해 GREEN이다.

Solar Bolt 전체 씰의 golden icon 파일명 기대값 하나는 RED다. BEFORE 스위치에서도
`solar_baseline.log`에 동일 실패를 재현했다. 해당 test/catalog/skill 파일이 M3와 같다는
SHA 증거는 `solar_unchanged_source.json`이다. obsolete icon 기대값은 수정하지 않았다.
일부 FakeOwner 기반 씰은 ObjectDB 종료 경고를 남겼다. wrapper는 이를 허용했으므로
기능 GREEN이지만 전체 로그 무경고 또는 실제 게임 메모리 누수 부재 증거라고 부르지 않는다.

## 게이트와 남은 비용

- production 접촉 파일 경고 스캔: `warning_final.log`, 9 scripts GREEN.
  이후 바뀐 진단/씰 3경로: `warning_final_test_paths.log`, checked 3/3, no GDScript warnings.
- `load_final.log`: wrapper exit 0, `Godot headless load check passed.`
  추가 캐시 준비 뒤 최종 재확인은 `load_candidate_final.log`에 기록했다.
  production `.gd`는 동일하다. 초기 missing import 실패는 별도 로그에 보존했다.
- 최종 diff 및 패키지 적용 가능 여부는 `final_diff_check.log`와 `patch_check.log`에 기록한다.
- 전체 nightly는 실행하지 않았다. focused 검사 결과를 nightly 완료로 해석하지 않는다.

실장 D/GI AFTER에서 owner의 남은 큰 부분은 snapshot_publish 0.081704ms,
skill_surfaces 0.022354ms, extra_publish 0.013331ms, profile_surface 0.007868ms다.
owner 밖에는 motion 0.221329ms, ball_hit 0.121925ms, skill_effects 0.079909ms,
strike_arm 0.073016ms 등이 남았다. 동작 갱신 빈도는 유지했다.

동일 소스 AFTER headless에서 owner의 남은 큰 부분은 snapshot_publish 0.091936ms,
skill_surfaces 0.030927ms, extra_publish 0.015404ms, profile_surface 0.008491ms다.
owner 밖에는 motion 0.255071ms, skill_effects 0.100729ms, strike_arm 0.086541ms,
vfx_states 0.075813ms, afterglow 0.069292ms, draw_anim 0.057640ms 등이 남았다.
공 비활성 fixture의 ball_hit 0.007698ms를 M3 실장 ball_hit의 감소로 주장하지 않는다.

**전체 수호령 hot path가 allocation-free가 된 것은 아니다.** 이번에는 측정으로 지목한
loadout/context의 안정 프레임 경로를 정수/참조 비교로 바꿨다. 기존 profile surface의 배열 키,
스킬 표면 및 owner 전달을 위한 컨테이너 비용은 남는다. 변하는 cooldown/위치/스킬 상태를
매 프레임 전달해야 하며, 이 부분까지 묶어 생략하는 수리는 별도 세분화·동작 씰이 필요하다.
비용을 줄이기 위해 이동 갱신 빈도나 애니메이션·공 판정을 줄이지 않았다.

## 관제탑 수용 계약

관제탑이 정한 조용한 창에서만 수행한다. M1 D = S7, Forward+, 3840×2160 fullscreen,
72fps/72physics, vsync off. M3 GI의 canonical source row 및 아이템/수호령 부여 경로를 유지한다.
`run_stutter_m3_leg.ps1`과 분석기의 더블링·메타 제외·유효 창 기준을 수정하지 않았다.
32MiB/s, 매 레그 30초 연속 안정, 120초 측정, 레인 토큰 및 실패 무효 처리도 그대로다.

1. cache 준비까지 끝난 M4 후보 전체를 `stutter_m3_source.py freeze`로 새로 고정한다.
   M3 소스 영수증을 M4 트리의 영수증으로 재사용하지 않는다.
2. BEFORE `STUTTER_M4_BASELINE=1`, AFTER `=0`; 두 조건 모두 `STUTTER_M4_PROFILE=1`.
   같은 source receipt를 쓰고 레그별 환경 값을 별도 영수증에 기록한다.
   `STUTTER_M4_PARITY_REVERSE`와 `STUTTER_M4_REVISION_REVERSE`는 미설정/0이다.
3. `run_stutter_m4_pair.ps1`으로 GI를 P1 BEFORE→AFTER, P2 AFTER→BEFORE,
   P3 BEFORE→AFTER로 실행한다. 각 쌍은 하나의 소유 창을 유지하고 쌍 종료/실패 때 반납한다.
   각 레그의 source 검증과 30초 안정 구간은 유지한다. 원래 contract의 source row와
   예측 검증 상수는 바꾸지 않고, M4 짝비교 판정은 별도 분석기가 수행한다.
4. 각 쌍의 BEFORE−AFTER 차이가 모두 양수이고 세 차이의 평균이 표본 표준편차(n−1)보다
   클 때 수용한다. 기존 조건별 평균 비교와 0.424481379ms 단일 비교 예외를 대체한다.
   모든 레그 값·무효 사유를 남기고 유효한 이상치를 제거하지 않는다. 한 레그 무효 시
   쌍 전체를 무효로 보존하며, 재시도는 두 레그 모두 새 고유 Tag/Attempt로 수행한다.
5. owner ≤ 0.24ms 목표를 같은 D/GI 조건에서 판정한다. 원문의 < 0.9ms 보조 목표는
   guardian의 순증 비용 기준이다. update 부모 라벨과 G−O 순증은 서로 다른 양이므로
   하나를 다른 것으로 대체하지 않는다. 성능 수용과 착지는 관제탑의 후속 작업이다.

위 수용 설계 변경은 런타임 소스와 씰을 바꾸지 않는다. 환경변수 전환 여섯 번의 실제
오프라인 I/O는 각각 read/write 0 B였다. 각 레그의 소스 검증 I/O는 별도 영수증으로 기록한다.
상세 실행 명령, 실패 규칙, 전환 I/O 범위, 검증/패키지는 새 계약 문서를 따른다.

이전 진단 레인의 시작 영수증: `M4_PROFILE_window_start.json`,
`2026-09-10T19:16:24.8445935+09:00`, token `b349050784a948208779fcbe73dfe74f`.
반납 결과는 `M4_PROFILE_window_end.json`에 고정한다.

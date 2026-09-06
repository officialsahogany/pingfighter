# 배치 F 수정2 후속 — 01adc43d3 기준

편집: `codex/stutter-f-rev2-01adc43d3-20260906`, sparse `D:\codex_tmp\bosspong_stutter_f_rev2_01adc43d3`.
측정: `D:\codex_tmp\bosspong_g_gate_4e6817c99`, HEAD `01adc43d3ca0d2e0ffe37360594b416eafc36865`.

현재 결론: **F2-0 GREEN, 배치 전체는 미완/반송**. 최종 정본 S2 22.0%, S3 15.3%로 FAIL이다.
첫 사용의 집중 수리와 상태 동일성·종료 오류 해소를 전체 전투 성능 합격으로 확대하지 않는다.

## F2-0 — GREEN

사용자 후속 지시의 종료 기준으로 닫음. `--mode=transition --stage=4` 기본 옵션 1회,
`--retire-stage4-cache` 없음. 2026-09-06 KST, 에디터 없음, companion before/during 모두 0.

- 실제 래퍼 exit 0, engine exit 0, serious 0.
- 최종 라인: `STUTTER_F_PROBE_OK exit=0 companion_processes=0 acceptance=diagnostic_only`.
- `retirement.json`: 자기참조 키 `[]`, deps 38개, `cache_reset_diagnostic=false`, 씬 종료 후 배경 생존 `false`.
- 3→4 벽시계 10.880995초. 진입 후 5초 physics max 7.436ms, draw max 10.736ms.
- 원본: `godot/.godot/codex_captures/stutter_f_probe_battle_31748_20260905204431417`.
- 엔진의 시작 우선순위 AboveNormal 1회는 래퍼가 BelowNormal로 복구했다. run.json에 기록됨.

F2-0 GREEN은 하네스 및 종료 serious 오류 기준이다. F1~F8 성능 전체 합격은 아직 아니다.

## 별도 시각 티켓 F-VIS-01 — 클리어 하이라이트

이전 F2-0 실창 증거에서 첫 프레임 좌상단 검정 사각형과 1초 시점 보드 안 중첩 HUD가 관찰됐다.
760×750 및 native 창 양쪽에서 재현. 실제 frame renderer와 frame payload 2개를 사용했고 fallback은 없었다.
원인은 아직 확정하지 않았다. 사용자 지시대로 기록만 하며 F2 성능 측정의 차단 조건으로 사용하지 않는다.
증거 경로와 캡처는 `stutter_audit_0902_f_rev2_codex_result_20260906.md`의 클리어 진단 참조.

## 실행 범위와 증거

원본 보존 루트: `D:\tmp\stutter_audit_0902\f_rev2_01adc43_20260906`.
`raw/`에는 실행 로그·JSON·TSV·760×750 PNG만 보존한다. 사용자 데이터와 `.godot` 캐시를 형제 트리에 복사하지 않았다.
`raw_manifest.json`은 파일별 SHA-256, `followup_all_cases.json`은 유효/무효 실행 목록이다.
`measured_source_25668_1808.json`, `measured_source_43356.json`, 각 `*_source_audit.json`으로 측정 당시 소스를 구분한다.
최종 행렬/정본의 고정 소스는 `gate_source_epoch_final_fuse_source.json`, 전달 후보와의 대조는
`gate_source_epoch_final_delivered.json`이다. 후자는 36개 경로의 정규화된 내용 일치와
`project.godot`/`battle_resources.gd`의 HEAD 일치를 확인했다. 최종 수집 후 변경은 미실행 F7 PowerShell 판정 보완뿐이다.
원본 아카이브는 1,645개 파일 / 662,475,984바이트이며, 프로브 204회 중 유효성 조건 충족 181회·무효 23회다.
이 유효성 집계에는 성능 FAIL 및 의도적 역 레그도 들어 있으므로 181회 성능 PASS라는 뜻이 아니다.
F7 별도 20개 파일의 해시는 `f7_raw_manifest.json`에 있으며 사용자 데이터는 제외했다.
본 트리 HEAD는 여전히 `01adc43d3`이며 본 트리 WIP, `battle_resources.gd`, 로딩 페이싱 코드는 변경하지 않았다.

실험은 Vulkan Mobile, RTX 5070, 72fps/72 physics ticks, 에디터 없는 새 프로세스다. 실제 부트 입력 게이트가 열린 뒤
측정 창만 760×750으로 맞춘다. 일부 실행의 시작 AboveNormal은 래퍼가 BelowNormal로 복구하고 `priority_drift`에 보존한다.
진단 링의 프레임 비율과 정본 2초 창 비율을 서로 대체하지 않는다.

## F1 — 첫 사용 전체 행렬과 정확한 상태 보존

첫 행렬에서 선언했던 **F1 전체 GREEN은 철회했다.** 31종의 활성화 시작 라벨은 모두 4ms 이내였지만,
실제 입력 뒤 2초 동안 수집한 상위 `physics.items.active_runtime`에 투척 9종의 60~131ms 후속 비용이 남았다.
grenade 130.556ms, flare 재검증 61.584ms, tear_gas 64.085ms, dynamite 60.196ms,
molotov 65.087ms, boomerang 100.103ms, banana 67.129ms, soap 63.008ms, spider_mine 65.486ms.
grenade의 `physics.callback.active_items.throws`는 130.294ms다. 활성화만 재는 하위 라벨은
예비동작 뒤 실제 방출/갱신 비용을 대표하지 못했다. 이 행렬은 전체 F1 FAIL의 수정 전 증거로 보존한다.

후속 원인 분해: `battle_46488_20260905235054851`의 전체 갱신 66.973ms 중
`physics.items.throws.stage2_immunity`가 66.557ms, release 0.121ms, effects 0.204ms였다.
모든 투척의 후속 갱신이 S1에서도 S2 면역 상태를 `get_instance()`로 새로 만들었다.
스테이지 진입 프리웜은 그대로 두고, 면역 조회만 이미 존재하는 상태를 읽도록 수정했다.
S2 상태가 없으면 활성 면역도 없으며, 실제 S2에서는 진입 준비가 이 상태를 소유한다.
후보 `battle_10120_20260905235338330`: 전체 0.586ms, 면역 조회 0.009ms.
이 조회 수정만 제거한 역 레그 `battle_31024_20260905235530736`: 전체 62.897ms, 조회 62.548ms.
세 레그 모두 wrapper/engine 0, serious 0, companion 0, 같은 LOG/SAMPLES/DETAIL/RING 진단 설정이다.
이는 현재의 약 63~67ms 원인의 증거이며, 역사적 6.833초의 원인 증거는 아니다.

새 오너 스모크는 실제 throw controller와 실제 S2 skill state로, 부재 시 생성 금지,
기존 비활성 상태 유지, 활성 면역의 스턴·넉백·혼란 해제, 권위/독립 RNG 불변을 검증했다.
수정 제거 시 부재/생성 단언 2개 RED(wrapper 1), 복원 시 PASS(wrapper 0).
`throw_lookup_reverse_smoke.log`, `throw_lookup_restored_smoke.log` 참조.
예비동작 아이템 8종에는 실제 방출 edge 라벨과 방출 정확히 1회 조건도 추가했다.
행렬의 관찰 범위는 입력 뒤 2초이며, 장기 효과의 전체 생애를 인증하지 않는다.
수정 후 wrapper 36224의 새 프로세스 31종은 모두 serious 0·companion 0이었다.
30종은 전체 갱신까지 4ms 이내였으나, 다이너마이트는 17.730ms로 여전히 FAIL이었다.

다이너마이트의 두 번째 원인은 `ActiveItemThrowDynamite.place_dynamite → GameAudio.play_dynamite_fuse
→ GameAudioPlayerFactory.create → ProjectResourceLoader.load_audio_stream`의 WAV 캐시 미스였다.
`projectile_item_audio.gd`의 cue 사양에는 도화선이 있었지만, 동적 플레이어라는 이유로 setup 목록에도
별도 prewarm 목록에도 없었다. 기존 오디오 준비 step 4의 `PREWARM_CUE_IDS`에 `dynamite_fuse`만 추가했다.
동적 플레이어 생성·피치 난수·종료/취소 정리와 기존 로딩 페이싱은 그대로다.

- 수정 후 `battle_32456_20260906002446875`: 전체 첫 사용 0.710ms, throws 0.252ms, 실제 방출 0.138ms.
- cue 추가만 제거한 `battle_40920_20260906002739380`: 전체 8.622ms, throws 8.429ms, 방출 0.137ms로 RED.
- 두 레그 모두 같은 LOG/SAMPLES/DETAIL/RING, wrapper/engine 0·serious 0·companion 0이다.
- 생산 오디오 step 4 스모크는 WAV 사전 캐시, 프리웜 중 플레이어 생성 0/RNG 불변,
  실제 재생의 같은 스트림·원래 피치 RNG 1회·finished 연결·stop 후 WeakRef 해제를 확인했다.
  `dynamite_positive_smoke_v2.log` PASS, cue 제거 `dynamite_removed_smoke_v2.log`는 실제 캐시 부재 단언으로 wrapper 1 RED.
- 앞선 `dynamite_before_fix_smoke.log`와 `dynamite_positive_smoke.log`는 테스트 자체 WeakRef 타입 추론 경고로
  실행되지 않은 무효 준비 로그다. 생산 결함의 RED 근거로 사용하지 않는다.

두 투척 수정까지 고정한 최종 전종 행렬은 wrapper 34744, 09:32 KST 시작이며 아래 최종 표로 집계했다.

카탈로그 34종을 감사했다. `strange_vial`은 비활성, `ammo_box`·`doping_potion`은 스매셔 획득 경로가 없어 정식 행렬에서 제외한다.
나머지 31종이 대상이다. 수호령이 생성하는 우유·치즈류도 포함했다. 첫 행렬은 조건 미충족 행을 성공으로 세지 않았다.
알은 소환 무공 해금 및 시작 알 부화 완료, 영수는 실제 보유 마리보와 소모된 지속력, 대성영단은 미완성 무공을 먼저 준비했다.
이 조건들은 측정 구간 전에 생산 경로의 debug grant로 구성하고 실제 아이템 슬롯 입력·소비·아이템별 라벨을 확인한다.

| 아이템 | 이전 실제 첫 사용 ms | 후보 ms | 제거/역 레그 ms | 현재 해석 |
|---|---:|---:|---:|---|
| 신비의 주사위 | 20.956 | 0.263 | 10.389 | 입력 모듈 콜드 생성 원인, 집중 GREEN |
| 재생 물약 | 24.790 | 0.278 | 12.874 | 미사용 바이퍼·코만도 상태 생성 원인, 집중 GREEN |
| 대성영단 | 12.469 | 4.649 (중간 FAIL) / 2.567 (이전 행렬 PASS) | 11.020 | 최종 결과 정확 동일, 시간 변동은 잔여 |

- 주사위는 `runtime_perk_mystic_dice_runtime_state.get_modal_input()`의 콜드 컴파일/생성이 지배했다.
  기존 부트 스크립트 큐가 준비를 끝낸 뒤 입력 모듈만 수동 상태로 준비한다. 주사위 굴림·모달 시작·RNG는 전진시키지 않는다.
- 재생 물약은 선택하지 않은 캐릭터의 스킬 상태까지 생성했다. 현재 존재하는 캐릭터 상태만 조회하여 쿨다운/효과를 정리한다.
  이미 존재하는 모든 대상은 그대로 초기화하며, 역 레그는 예전 `get_instance` 호출을 사용한다.
- 대성영단은 소유한 미완성 무공만 기존 카탈로그 순서로 필터링하고 기존 목표 레벨 적용 경로를 사용한다.
  후보의 catalog 0.105ms, candidate_pool 0.127ms, activate 4.355ms 중 신화 아이템 갱신이 3.331ms다.
  비-null 소유자까지 비교하자 `common_bulk_up`의 패들 X 좌표가 달랐다. 1→5 일괄 적용은 279.25,
  기존 레벨별 적용은 float32 좌표를 4번 쓰며 279.2500305175781이었다. 허용오차 비교는 철회했다.
  이 무공만 기존 레벨별 경로를 유지한다. 47종과 경계/비정수 위치·시작 레벨을 바꾼 20개 추가 사례에서
  최종 레벨·소유자 필드/패들·쿨다운·선택 연출·RNG를 정확한 동등 비교로 통과했다.
  먼저 생산 부트의 주사위 입력 프리웜을 직접 실행하여 퍽/소유자 불변과 다음 권위 RNG 동일성을 확인했다.
  프리웜을 실행한 후보와 실행하지 않은 역 레그의 대성영단 결과도 동일했다.
  수정 전 `mastery_exact_boot_before_fix.log`는 해당 좌표 차이로 wrapper 1 RED,
  수정 후 `mastery_exact_after_fix.log`는 `eligible_cases=47 geometry_cases=20 exact_state_comparison=true`, wrapper 0.
  이는 결과 동일성의 해소이며 중간 4.649ms 성능 FAIL을 취소하지 않는다.
  투척 수정 전 행렬 `battle_6236_20260905232642525`는 common_swiftness=1 실제 grant 후 활성화 2.567ms였다.
  두 투척 수정 후 최종 행렬은 활성화 2.894ms / 전체 갱신 3.298ms다.
  `common_bulk_up` 예외 분기가 이 시간 감소의 원인이라고 주장하지 않는다.
- **9월 5일의 6.833초 정지는 재현하지 못했다.** 위 수십 ms 원인을 그 역사적 정지의 주인으로 확정하지 않는다.

### 최종 F1 행렬 — 수집 범위 GREEN

09:32 KST에 고정한 소스의 31종을 모두 새 프로세스에서 수집했다. 최초 부트 오류 3개
(aipill/boomerang/banana)는 무효로 남기고 동일 소스·동일 플래그로 각각 1회 재실행했다.
재실행 wrapper 45268의 세 레그는 모두 오류 없이 통과했다. 최종 유효 31종은 wrapper/engine 0,
serious 0, companion 0, 실제 슬롯 소비가 확인됐다. 활성화 및 입력 뒤 2초 전체 갱신의 최악은
**대성영단 3.298ms**로 4ms 이내다. 예비동작 8종은 실제 방출 1회도 확인했다.
이 판정은 장기 효과 전체 생애나 역사적 6.833초 재현·원인 규명을 포함하지 않는다.

case 접두사는 모두 `stutter_f_probe_battle_`이다. 원본 JSON은 `raw/`와 `final_epoch_34744_45268.json` 참조.

| 아이템 키 | 활성화 max ms | 2초 전체 갱신 max ms | 실제 방출 횟수 / max ms | case |
|---|---:|---:|---:|---|
| `gauge_charge` | 0.111 | 0.565 | — | `34744_20260906003247821` |
| `lingpet_spirit_water` | 0.415 | 0.813 | — | `34744_20260906003317260` |
| `lingpet_egg` | 0.481 | 0.837 | — | `34744_20260906003347610` |
| `life_elixir` | 0.147 | 0.539 | — | `34744_20260906003418538` |
| `vitamin_pill` | 0.143 | 0.621 | — | `34744_20260906003448174` |
| `aipill` | 0.106 | 0.501 | — | `45268_20260906005839754` |
| `pandora_box` | 0.081 | 2.237 | — | `34744_20260906003546565` |
| `mystic_dice` | 0.281 | 0.681 | — | `34744_20260906003616175` |
| `grenade` | 0.135 | 0.611 | 1 / 0.121 | `34744_20260906003645658` |
| `flare` | 0.132 | 0.556 | 1 / 0.136 | `34744_20260906003715014` |
| `tear_gas` | 0.202 | 0.750 | 1 / 0.125 | `34744_20260906003744379` |
| `dynamite` | 0.181 | 0.566 | 1 / 0.120 | `34744_20260906003813833` |
| `molotov` | 0.221 | 0.670 | 1 / 0.139 | `34744_20260906003843095` |
| `stopwatch` | 0.213 | 0.601 | — | `34744_20260906003912266` |
| `magnet_field` | 0.147 | 0.744 | — | `34744_20260906003941615` |
| `long_boost` | 0.163 | 0.524 | — | `34744_20260906004011044` |
| `regeneration_potion` | 0.429 | 1.048 | — | `34744_20260906004040394` |
| `holy_barrier` | 0.132 | 0.515 | — | `34744_20260906004109901` |
| `dash_boost` | 0.151 | 0.521 | — | `34744_20260906004139386` |
| `wall` | 0.143 | 0.519 | — | `34744_20260906004208520` |
| `trampoline` | 0.125 | 0.613 | — | `34744_20260906004237934` |
| `campfire` | 0.162 | 0.732 | — | `34744_20260906004307391` |
| `boomerang` | 0.203 | 0.810 | 1 / 0.264 | `45268_20260906005909508` |
| `banana` | 0.192 | 0.650 | 1 / 0.177 | `45268_20260906005939368` |
| `soap` | 0.197 | 0.715 | 1 / 0.155 | `34744_20260906004435426` |
| `spider_mine` | 0.175 | 0.557 | — | `34744_20260906004504771` |
| `elixir_of_mastery` | 2.894 | 3.298 | — | `34744_20260906004534103` |
| `milk_bottle` | 0.134 | 0.537 | — | `34744_20260906004603535` |
| `cheddar_cheese` | 0.243 | 0.899 | — | `34744_20260906004633395` |
| `camembert_cheese` | 0.153 | 0.587 | — | `34744_20260906004703486` |
| `emmental_cheese` | 0.157 | 0.600 | — | `34744_20260906004732955` |

## F2 — 실제 하이라이트 경로와 별도 종료 누수

초기 고정 5초 준비는 점수판/서브 대기 중 끝날 수 있었다. 실제 랠리의 최신 포즈 2개 이상을 확인한 다음
실제 `battle_scene_match_event_driver.handle_score_event`로 매치 포인트를 득점하도록 하네스 조건을 보완했다.
포즈·렌더러·프레임 payload를 인위적으로 주입하지 않는다. 시각 잔여 F-VIS-01은 위 별도 티켓으로 유지한다.

스테이지 2에는 별도 생산 종료 누수가 있었다. `stage2_variant_boss_renderer`가 프리웜 중 만든 부모 없는 거미줄 FX 풀을
보유하고, transient clear는 재사용을 위해 분리만 했다. RefCounted 소유자 종료에서 풀을 명시적으로 해제하도록 수정했다.
실제 prewarm 풀의 미부착/부착 후 분리 두 경우를 검사했다. 해제 코드를 임시 제거하면 두 단언이 RED, 복원하면 GREEN이다.
실제 S2 클리어와 S2→3 전환의 종료 serious 0도 확인했다.

최신 고정 준비 버전의 클리어 1/2/3/4/6/7 승리 진입 max는 각각 1.650/1.360/1.439/1.476/1.331/1.356ms였다.
S5의 이전 실패는 최신 포즈 0개인 서브 대기 상태에 하네스가 득점 이벤트를 직접 넣은 경우다.
15.662ms는 정상 playback 시작이 아니라 release_clips 경로였다.
최신 포즈를 기다린 S5 `stutter_f_probe_battle_45224_20260905223930439`는 실제 하이라이트 진입 1.675ms,
physics 2.921ms, draw 11.697ms, wrapper/engine 0·serious 0·companion 0이었다.

하네스 보완만으로 원인을 닫지 않고 생산 득점 경로를 추가 검증했다.
`stutter_f_probe_battle_9924_20260905225858354`는 실제 S5 스매셔 부트 후
`ball_active=false, waiting_for_serve=true, visual_count=0, score=6/7`에서
골 경계를 지난 볼 좌표로 생산 `battle_scene_ball_update_driver.update_ball`을 100회 호출했다.
득점/기록/상태 변화는 0이었다. 실제 서브 후 활성 볼·포즈 2개에서 같은 골 좌표는 생산 이벤트 소유자를 통해 7/7이 됐다.
wrapper/engine 0·serious 0·companion 0. 직접 score-event 호출로 얻은 반증이 아니다.

경로 감사: 오프라인 player 득점 소유자는 ball driver와 boss-health 소비 경로다.
`ball_update_controller.update`의 비활성 볼 반환은 S5 홍련 바닥 판정과 공 운동 판정보다 앞선다.
S5 스매셔의 생산 boss-health max/current는 0/0이며 pending=false다.
따라서 **측정한 S5 스매셔의 기록 없는 서브 대기 클리어는 생산 호출로 도달하지 않았다**.
코만도의 별도 체력 처치 모집단까지 불가능하다고 일반화하지 않는다.
초기 serve-guard 진단 `45032_20260905225727846`는 3초 대기 중 실제 자동 서브가 발생해 조건을 잃었으므로 무효다.

## (b) 보상 카드 — 재설계 시도, 4ms 미달로 착지 유예

생산 경로: `BattleSceneDrawer → VictoryLootPhaseState → TowerRewardPickState → RuntimePerkOverlayRenderer`.
세트별 20 warm draws + 실제 200 draws, seed 90503, 렌더 시계 고정, 760×750.

스냅샷·선택지 자격·상태 패널 모델을 구매/강화/외부 모달 복귀/언어·레이아웃 변경 경계에서 갱신한다.
카드 바탕은 섬유·반점·모서리 좌표를 보상 시작 전에 준비한다. 드로우 경로의 캐시 미스에는 원래 정확한 연산을 사용하고
선택 애니메이션·색·호출 순서를 유지한다. 준비 테이블은 해당 선택지 두 레이아웃과 선택 양 끝점으로 제한된다.
강화 직후 입력이 이전 셀을 읽는 회귀를 기존 feedback14 스모크가 잡았고, dirty 경계를 캐시 조회 전에 처리하여 수정했다.

| 선택지 | 최종 후보 p95 ms | 같은 소스 역 레그 p95 ms | 4ms |
|---|---:|---:|---|
| general | 6.130 | 6.179 | FAIL |
| vision | 7.073 | 6.011 | FAIL |
| dowsing_five | 6.269 | 9.771 | FAIL |

최종 쌍은 `reward_45224_20260905224017140` / `reward_45224_20260905224038086`이다.
후보/역 레그 세 PNG의 RGBA 바이트는 모두 동일했다. 실창 캡처도 확인했다.
회차 간 변동이 크고 최종 vision 후보는 역 레그보다 느렸다. 일관된 성능 개선으로 주장하지 않는다.
상태 패널 비용은 줄었지만 바탕/테두리와 다수 CanvasItem 그리기 호출 비용이 남았다.
현재 수치로 (b) 착지를 권고하지 않는다. 다음 변경은 정적 그리기 명령 유지 또는 미리 삼각분할한 바탕의 별도 설계이며,
계층/알파/선택 애니메이션/픽셀 동일성과 수명 정리를 다시 검증해야 한다. 그림을 줄여 기준을 맞추지 않았다.

## F4 — 3→4 목표 통과, 확장 진입 예산은 잔여

3→4 기본 레그는 F2-0의 7.436ms physics / 10.736ms draw / 10.881초로 목표를 통과했다.
이 값은 `01adc43d3`에 이미 포함된 수리 후 값이며 이번 후보의 추가 개선으로 돌리지 않는다.
다른 진입은 첫 5초의 물리/그리기 예산 초과가 남았다. 종료 오류가 해소된 것과 8/12ms 예산 통과를 구분한다.
loading step.6·필러·영물 prewarm의 세부 peak는 `followup_all_cases.json.loading_peaks`에 포함한다.

| 진입 | 벽시계 s | 첫 5초 physics max ms | draw max ms | loading step.6 max ms | loading pillar max ms |
|---|---:|---:|---:|---:|---:|
| 1→2 | 12.177 | 8.937 | 13.895 | 114.123 | 2.559 |
| 2→3 | 8.887 | 10.881 | 12.310 | 84.033 | 29.654 |
| 4→5 | 10.365 | 8.641 | 13.667 | 13.628 | 13.919 |
| 5→6 | 8.698 | 8.437 | 11.291 | 13.728 | 2.530 |
| 6→7 | 21.123 | 5.837 | 8.868 | 0.225 | 2.091 |

앞의 네 예산 초과 레그는 오류 해소 후 값이다. 6→7은 확장 예산을 통과했다.
첫 5초와 loading 중 peak는 구간이 달라 합산하지 않는다.

## F5 / F6 — 링에 정렬한 진단

추가 실제 콜백과 하위 라벨을 포함해 96개 선택 라벨을 수집한다. 링 용량을 늘려 hot 경로에 새 동적 구조를 만들지 않았다.
드라이버의 전체·flow_update·callbacks·deps·lookup 및 player/ball/effects 등 콜백을 같은 프레임 ID와 physics tick 수에 연결했다.

| 기본 로드아웃, 각 2분 | active frames | battle_scene p95 ms | 더블링 프레임 | 그 중 tick 2개 이상 |
|---|---:|---:|---:|---:|
| S1 | 8572 | 6.936 | 7 | 7 |
| S2 (수리 후) | 8502 | 7.280 | 18 | 18 |
| S3 | 8610 | 5.930 | 4 | 4 |
| S4 | 8611 | 5.977 | 2 | 2 |

이 네 레그는 wrapper/engine exit 0, serious 0, companion 0이다. 초기 S2 링은 종료 누수로 무효다.
수리 후 S2는 `battle_43356_20260905221551851`; pillar p95 1.671ms / max 6.233ms,
actors 1.402/3.223ms, scoreboard 0.832/3.520ms, flow_update 4.041/20.498ms다.
S1의 주요 draw 하위 p95는 pillar_scene 1.986ms, post_pillar_hud 1.071ms, scoreboard 0.911ms, context 0.884ms다.
진단한 S1/S3/S4에서 선택된 단일 draw 하위 max는 8ms 이하였다. 부모 battle_scene max는 하위 max 씰과 구분한다.

flow_update 프레임 합 p95는 S1 3.907ms, S3 4.150ms, S4 4.706ms다.
주요 콜백은 player와 ball이며 S4에서는 effects도 비슷하다. 다중 틱 동반은 관측됐지만,
그 상관만으로 어떤 한 콜백이 캐치업 연쇄를 시작했다고 단정하지 않는다.
F6의 진단 선행 회신 범위이며 상위 두 콜백의 수정은 아직 완료되지 않았다.
F5 상위 세 컴포넌트의 신규 최적화도 완료로 표시하지 않는다. 기본 로드아웃은 9월 5일 실판과 동등한 부하가 아니다.

최종 정본 S2 실패 뒤 추가한 링 `battle_45268_20260906010009168`은 **무효**다.
engine 0이지만 `Invalid polygon data, triangulation failed` 2건으로 wrapper exit 1·serious 2였다(companion 0).
생산 호출 주인은 `pillar_liquid_drawer.gd:212 _draw_fast_lod_liquid → draw_polygon`이며,
`stage2_pillar_scene_drawer → stage1_pillar_ui_renderer → pillar_gauge_orb_fill_renderer`에서 호출됐다.
해당 액체 오너는 게이트 HEAD와 diff 0이다. `_build_fast_lod_liquid_points`의 입력별 기하 원인은 아직 확정하지 않았고
기존 `pillar_liquid_fast_lod_polygon_smoke`가 이 실판 입력을 포함하는지도 미검증이다. **F-PROD-02 별도 생산 결함**으로 남긴다.
하네스에서 오류를 숨기거나 액체 그리기를 끄지 않았다. 이 레그의 draw p95/프레임 링 숫자는 합격 표에서 제외했다.

최종 수집 중 시스템 CPU 5초 진단에서 다른 비-Godot 프로세스의 약 192.6% 단일 코어 기준 사용도 관찰됐다.
과거 회차의 동시 표본이 없어 성능 차이의 원인으로 확정하지 않는다. companion 0 조건을 충족한 S2·S3 정본 FAIL을
이 관찰만으로 무효화하지 않았다(`final_canonical_host_cpu_diagnostic.json`). 다른 프로세스를 종료하지 않았다.

## F7 / F8 / 정본 — 단독 2분 창과 별도 에디터 진단

최종 수용 레인은 에디터 없는 단독 실행, 같은 스매셔 기본 로드아웃, S1~4 각 2분이다.
LOG+SAMPLES만 사용하고 DETAIL/RING/LiveGate/하이라이트 trace를 끈다. 명시적 Begin/End 사이의 Samples만 집계한다.
유효 창은 `00.playfield_frame_total n>=100`, 더블링은 `process.shell.delta max>=27776us`, 각 스테이지 <15% 그대로다.
사용자 실판의 재현 또는 체감 GREEN을 대신하지 않는다.

| 스테이지 | 9/5 실판 더블링/유효 (비율) | 투척 수정 전 후보 비율 | 최종 더블링/유효 | 최종 비율 | <15% |
|---|---:|---:|---:|---:|---|
| S1 | 18/96 (18.8%) | 0.0% | 7/59 | 11.9% | PASS |
| S2 | 21/75 (28.0%) | 5.1% | 13/59 | 22.0% | FAIL |
| S3 | 93/151 (61.6%) | 8.5% | 9/59 | 15.3% | FAIL |
| S4 | 67/72 (93.1%) | 3.4% | 6/59 | 10.2% | PASS |

최종 네 레그는 wrapper 34744의 `20260906004802762` / `20260906005030380` /
`20260906005300025` / `20260906005527322`, 모두 wrapper/engine 0·serious 0·companion 0이다.
각 레그의 최종 라인은 `STUTTER_F_PROBE_OK exit=0 companion_processes=0 acceptance=diagnostic_only`.
이는 수집 성공이며, 표의 성능 실패와 양립한다. 합계 236창 중 35창(14.8%)이어도
판정은 **각 스테이지**이므로 S1~4 수용 기준은 FAIL이다. 유효한 실패를 이전 PASS나 추가 진단 값으로 대체하지 않는다.

투척 수정 전 후보는 각 59창, wrapper 41624의 S1/S3/S4
`20260905225956884` / `20260905230456463` / `20260905230726465`,
wrapper 6236의 S2 `20260905231014481`이며 모두 유효한 이전 소스 epoch로 보존한다.
9/5는 에디터 F5·다른 실판 로드아웃/진행 부하이고, 9/6은 기본 로드아웃 자동 서브 하네스다.
부하와 난수 진행이 동일한 원인 비교가 아니므로 비율 차이를 특정 수정의 효과로 귀속하지 않는다.
모든 레그의 playfield n<100 창 0, missing playfield 창 0, delta 제외 컴포넌트 ≥250ms 0.
부분 창이 없으므로 그 Boundary proc max는 **해당 없음(null)**이며 0ms로 치환하지 않았다.
F8의 이 측정 구간에서는 큰 정지가 관측되지 않았지만 더블링 게이트는 실패했다.
F1·확장 진입·(b)의 컴포넌트 예산 및 사용자 체감은 각각 따로 판정한다.

최종 236창의 컴포넌트 비교는 아래와 같다. `전체/교집합`은 max ≥8ms 라벨-창 수 / 그중 정본 더블링 창과의
교집합 수다. max도 해당 ≥8ms 모집단의 최악값이다. 최종 정상 전투 창에는 클리어/보상/전환 이벤트가 없으므로
그 행의 0건을 이벤트 비용 0ms 또는 이벤트 최적화 증거로 읽지 않는다. 해당 이벤트의 실제 비용은 F1/F2/F4/(b) 표를 따른다.

| 컴포넌트 | 9/5 전체/교집합 건수 | 9/5 전체/교집합 max ms | 최종 전체/교집합 건수 | 최종 전체/교집합 max ms |
|---|---:|---:|---:|---:|
| `physics.items.active_runtime` | 3/2 | 6833.231/39.742 | 0/0 | 해당 없음 |
| `physics.scoreboard_result.victory_presentation` | 8/7 | 1188.916/374.490 | 0/0 | 해당 없음 |
| `draw.scene.tower_reward_pick` | 89/31 | 122.902/122.902 | 0/0 | 해당 없음 |
| `physics.lingpet.prewarm_step` | 2/0 | 594.829/해당 없음 | 0/0 | 해당 없음 |
| `process.frame.stage_transition_loading.step.6` | 7/0 | 962.755/해당 없음 | 0/0 | 해당 없음 |
| `draw.pillar_overlay.hud` | 3/1 | 320.495/20.705 | 0/0 | 해당 없음 |
| `draw.scene.playfield` | 43/15 | 68.171/14.762 | 1/0 | 9.766/해당 없음 |
| `draw.scene.pillar_scene` | 3/2 | 52.618/9.191 | 0/0 | 해당 없음 |
| `draw.scene.post_pillar_hud` | 6/2 | 11.200/9.830 | 0/0 | 해당 없음 |
| `physics.update_driver.flow_update` | 210/127 | 6837.172/89.997 | 11/1 | 14.657/9.479 |

정본 더블링 창 중 process/draw/physics shell의 max가 모두 8.3ms 이하인 창은 S1 2/7, S2 0/13,
S3 7/9, S4 3/6이다. 다른 창의 max를 같은 프레임 비용으로 합산하지 않는다.
S2·S3의 실패 서명이 서로 같다고 단정할 수 없으며, `final_canonical_shell_diagnostic.json`에 원본 구간별 집계를 남겼다.

| F8 지표 | 9/5 실판 전체 | 최종 4×120초 |
|---|---:|---:|
| playfield 관측 n<100 창 | 177 | 0 |
| 해당 창 Boundary monitor proc max ms | 233.83 | 해당 없음(null) |
| playfield 키 없는 창 | 321 | 0 |
| delta 제외 ≥250ms 라벨-창 / 서로 다른 창 | 262/37 | 0/0 |
| 그중 playfield 관측 라벨-창 | 69 | 0 |

9/5와 최종 하네스의 모집단·부하 차이를 유지한 참고 전후 표다.
더블링의 정지 블라인드 스팟 보완 문단은 HEAD의 `frame_budget_72fps_optimization_design.md:149`에 이미 반영돼 있으며 정의를 바꾸지 않았다.

첫 정본 S1은 다른 세션의 UID 임포터가 들어와 중단됐다.
`stutter_f_probe_battle_43356_20260905221825967`은 companion 28668/45464를 기록한 **무효 레그**다.
End/완성 결과가 없으므로 남아 있는 창 일부만 잘라 합격으로 사용하지 않는다.
두 번째 `battle_45224_20260905224104029`도 호란 QA PID 28984/43916 개입으로 무효다.
세 번째 S2 `battle_41624_20260905230225990`는 부트 구슬 렌더러 생성 오류 serious 1로 무효다.
120초를 완료했어도 합격 집계에 포함하지 않는다.

F7은 별도 에디터 진단 레인만 사용한다. 사용자 07:45 KST 지시로 두 레그 모두 LOG+SAMPLES를 사용한다.
임시 `editor/run/main_run_args`로 같은 프로브를 실제 F5의 디버거/Output 경로에서 실행하고,
에디터 CPU 5초 표본과 Output RichTextLabel의 실제 line count를 수집했다. **F7 비교는 미완료/무효**다.
- v1(08:31~08:50)은 override가 편집기 설정에 적용되지 않아 플러그인이 꺼져 있었고 실제 F5 측정은 없었다.
  에디터 자체 임포트/문서 스캔에서 기존 목린·Void Phantom 스모크의 누락 API 오류도 발견했다. 정상 종료 exit 0.
- v2는 clean `project.godot`의 정확한 바이트를 보관하고 F7 설정만 임시 적용했다. Output 관찰 플러그인이 실제 작동했다.
  첫 F5는 `--wid` 내장 창으로 실행돼 760×750 조건에서 하네스가 중단했다. `game/`은 무효 준비 레그다.
  게임 패널의 '다음 플레이 시 게임 임베딩'을 끈 뒤 외부 F5에서 760×750과 120초 수집은 성립했다.
  그러나 시작 중 `scene_debugger.cpp:521`의 `SceneTree::get_singleton() is null` 10건이 있어 이 레그도 무효다.
  정적 초기화 당시 사용자 정의 SceneTree와 디버거의 순서는 후속 도구 진단 대상이며 아직 원인 확정/해소하지 않았다.
- 가림용 빈 브라우저 창을 선택하는 단계에서 Computer Use가 현재 URL을 확인할 수 없다며 이번 턴의 UI 입력을 중단했다.
  가림/최소화 비교와 S2~4 F5는 실행하지 못했다. 도구 제한을 우회하는 다른 UI 입력 수단은 사용하지 않았다.
- 미분류 S1 구간의 에디터 PID 28248 CPU 5초 표본 3개(09:03:33/38/43 KST):
  단일 코어 기준 2.150/4.289/2.757%, 16 논리 CPU 전체 기준 0.134/0.268/0.172%.
  Output의 실제 최종 line count 34,530. 이 값은 진단 참고이며 정상 레그 또는 관찰자 효과 부재의 증거가 아니다.
- 외부 게임 PID 40388은 자체 종료했다. UI 중단 뒤 소유권을 확인한 에디터 28248과 잔존 콘솔 28552만 강제 정리했다.
  v2 host exit -1은 정상 종료 증거가 아니다. 래퍼 finally의 `F7_PROJECT_CONFIG_RESTORED exact_bytes=true`와
  git diff 0으로 임시 설정 복원을 확인했다. 09:07 KST Godot 0에서 단독 행렬을 재개했다.

v2의 비정상 host exit를 관찰 래퍼가 PS exit 0으로 반환했던 결함도 보완했다.
에디터 종료 코드·표준 serious 분류기·실제 game.log 오류·CanonicalEnd/완료 표식·외부 companion으로
진단 유효성을 검사하고 실패하면 throw하되 기존 finally 설정 복원은 유지한다.
실제 후보 PowerShell AST의 판정문을 실행한 6개 fixture(정상, 강제 종료, host 오류, game 오류,
게임 미완료, 외부 프로세스)와 보존 game.log 오류 10건 분류는 통과했다(`f7_exit_guard_replay.log`).
이것은 판정문 검증이다. UI 제한 뒤 실제 에디터 전체 재실행은 하지 않았으며 F7 비교의 무효 판정은 그대로다.

F7 원본: `f7_editor_20260906_v1/`, `f7_editor_20260906_v2/`의 editor/game 로그,
observer.json, output_line_counts.jsonl, 설정 전/후 파일, 강제 정리 메타데이터.
도구 설정 근거: [Godot 4.6 ProjectSettings](https://docs.godotengine.org/en/4.6/classes/class_projectsettings.html#class-projectsettings-property-editor-run-main-run-args).
생산 `project.godot`에 F7 설정을 착지하지 않는다.

F8 참고 전 값은 9월 5일 다른 모집단: playfield 관측 n<100 창 177, 그 Boundary monitor proc max 233.83ms,
delta 제외 컴포넌트 >=250ms 262 라벨-창/37 서로 다른 창(전투 관측에 한정 69 라벨-창)이다.
현재 후 값과 같은 부하의 인과 비교로 표시하지 않는다. missing Boundary는 0으로 대체하지 않는다.

## 검증과 남은 조건

- 주사위 passive prewarm/RNG, 재생 물약 cached state, 부트 연결 정·역, 보상 상태/자격/강화 입력 집중 스모크 통과.
- S2 해제 제거: wrapper exit 1, `Smoke summary: PASS=0 FAIL=1 TOTAL=1`, 두 단언 RED.
  복원: exit 0, `stutter_f_stage2_web_retirement_smoke: ok`.
- 기존 `elixir_of_mastery_smoke`의 3개 카탈로그/설명/아이콘 기대값 RED는 별도 기준 실패다. 해당 카탈로그는 수정하지 않았다.
- 간헐적인 부트 `smasher_skill_orb_renderer.gd:9`의 `GDScript.new` 오류가 있는 실행은 무효로 분리했다.
  이번 F1 수정 원인이라고 확정하지 않았고 로딩 페이싱이나 `battle_resources.gd`를 우회하지 않았다.
- F7 보조 `StutterFEditorLoop`를 포함한 25개 단일 경고 스캔은 종료 리소스 332개/RID 누수와 access violation으로 RED.
  이를 제외한 23개 및 플러그인만 추가한 24개는 표준 래퍼 단일 호출로 GREEN이었다.
  보조 SceneTree 상속 스크립트를 제거하고 기존 프로브가 F7 case를 읽도록 합쳤다.
  전체 수정 24개 표준 래퍼 단일 호출은 07:53와 최종 추가 수정 후 07:57 KST에 종료까지 GREEN.
  파일별 분리 통과는 게이트 근거에서 철회했다. 성능 합격과 별개의 도구 종료 오류 해소다.
  투척 수정 후 08:57 KST에는 수정 27개를 표준 래퍼 한 호출로 다시 검사해 정상 종료했다
  (`warning_single_all_20260906_085727244.log`). F7의 별도 실행 실패를 이 경고 스캔 GREEN으로 덮지 않는다.
- 최종 다이너마이트 수정 포함 29개 `.gd`를 표준 경고 래퍼 한 호출로 검사했다.
  `warning_single_all_20260906_092954671.log`: `Godot warning scan passed with no GDScript warnings.`,
  `SINGLE_WARNING_OK variant=all count=29`, 정상 종료. 이어 집중 스모크는
  `Smoke summary: PASS=11 FAIL=0 TOTAL=11`, 헤드리스 로드는
  `[ApplicationQuitCoordinator] graceful headless shutdown complete`, `Godot headless load check passed.`.
  묶음 래퍼 exit 0, 최종 `F_REV2_FINAL_VALIDATION_OK single_warning_gate=true exact_mastery=true`.
  전체 nightly/전체 저장소 경고 스캔을 통과했다는 뜻은 아니다.
- 최종 CI/pre-push 목록 순서·건수 및 저장소 하네스 검증: wrapper exit 0,
  `interactive-play validation guard verification: ok`, `agent harness verification: ok`
  (`final_agent_harness.log`). PID 424242 출력은 검증기의 가짜 프로세스 fixture이며 실제 companion이 아니다.
- 07:51 KST 검증·측정 창 시작, 시작 전 Godot 0. 08:31 단독 측정 종료 후 F7 진단,
  09:07 Godot 0·설정 복원 확인 후 단독 재개, 09:32 최종 소스 고정 행렬 시작.
  마지막 자체 측정은 10:02:40 KST 종료, **10:03 KST Godot 0 확인 후 측정 레인 반환**.
  창 중 외부 Godot가 관찰된 실행은 위의 무효 목록에 남겼다. 최종 31종·정본 4종은 companion 0이다.

## 후보 커밋과 후속 경계

본 트리 착지·병합·푸시는 하지 않았다. 지시문의 반송 후보 보존 계약에 따라 다음처럼 나눴다.
트리 크기 스냅샷은 sparse 58,394,689바이트(약 55.7MiB), 게이트 26,605,399,202바이트(약 24.78GiB)다
(`final_tree_sizes.json`). 후보가 미착지이므로 지정 게이트를 보존했으며 새 풀 트리는 만들지 않았다.

- `1b35d68b9` — 첫 사용 입력/WAV 프리웜, 미사용 상태 생성 방지, 대성영단 정확 동일성, S2 거미줄 소유자 종료 수리와 스모크.
- `698ae4b2a` — 보상 카드 캐시/정적 좌표 준비 후보와 기능·픽셀 검증. **4ms 미달, 착지 유예**.
- 이 보고서가 포함된 후속 커밋 — 전투 프로브와 진단 도구. F7은 실제 전체 재실행 미검증인 보완 도구로 분류한다.

29개 경고·11개 집중 스모크·헤드리스 로드와 성능 수집은 두 runtime 후보를 합친 측정 소스에서 수행했다.
분리 커밋 하나만 착지한 조합의 전체 성능을 별도로 인증한 것은 아니다. 관제탑은 필요한 블롭을 고른 뒤 해당 조합을 검증해야 한다.

| 항목 | 이번 결론 | 남은 일 |
|---|---|---|
| F2-0 | 기본 3→4 serious 0 GREEN | 없음(이 종료 기준 범위) |
| F1 | 31종 첫 사용 ≤4ms, 정확 상태/RNG 비교 통과 | 역사적 6.833초 원인은 미재현·미확정 |
| F2 / S5 | 1~7 실제 클리어 ≤8ms, S5 비활성 볼 경로 반증 통과 | F-VIS-01 시각 잔여 별도 |
| F4 | 3→4 및 6→7 예산 통과 | 1→2·2→3·4→5·5→6 예산 FAIL |
| F5 / F6 | 기존 유효 링의 draw/콜백/tick 상관 진단 | 상위 3 draw/상위 2 콜백 최적화 미완 |
| (b) | 기능·픽셀 동일 | p95 6.130~7.073ms, 착지 유예 |
| F7 | 관찰 도구 종료 오류와 실패 판정문 보완 | 시작 오류·가림/최소화·F5 S1~4 비교 미완 |
| F8 / 정본 | F8 관측 정지 0, S1·S4 더블링 PASS | S2 22.0%·S3 15.3% FAIL |
| 별도 오류 | 실제 호출 주인 기록 | 부트 구슬 생성 오류, F-PROD-02 액체 폴리곤 오류 미수리 |

현재 우선순위는 실패한 S2·S3의 프레임별 원인 분리와 F-PROD-02 입력 재현이다.
F7은 UI 입력 제한이 해소된 후 정상 종료 가능한 도구 레그부터 재개한다. 사용자 체감 GREEN은 아직 없다.

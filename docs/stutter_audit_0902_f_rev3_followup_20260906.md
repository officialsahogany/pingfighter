# 끊김조사 0902 배치 F 수정3 — 진행 기록 (2026-09-06)

최신 토큰 독점 레인 결과는
[`stutter_audit_0902_f_rev3_guarded_measurement_20260906.md`](stutter_audit_0902_f_rev3_guarded_measurement_20260906.md)를 따른다.
아래 15:41까지의 RED/무효/대기 상태는 당시 기록으로 보존한다. 새 H2 단독 PASS와
16레그 정본 판정으로 갱신하되, 과거 실패 원인이 해소됐다고 소급해 바꾸지 않는다.

진행 중. 이 문서는 완료/합격 선언이 아니다. 계약은
`stutter_audit_0902_f_rev3_codex_handoff.md`와 관제탑의 HEAD `6eda3b726` 지시다.

2026-09-06 추가 승인 반영: 최종 S1~4는 **각 2개 이상 유효 레그 전부 <15%**,
개선 주장은 전/후 교차 반복이다. 단일 레그 PASS를 금지한다.
F8에 `process.frame.intro`를 명시하고 부트 포함 범위도 별도 재판정한다.
F-PROD-03은 별도 후보로 수리/역검증했다. F7 추가 1회는 소진했고 전체 레그 무효로 보류한다.

15:41 현재: 후보 커밋까지 진행했으며 **최종 S1~4 합격 없음**.
14:56/14:57 타 세션 스모크 진입으로 접촉 레그 2개 무효, 독점 레인 재조정 회신 대기.
표준 검증과 기능 렌더는 `-AllowDuringPlay` 정책으로 계속했다.
15:14의 H2 175단언 RED는 미해결이다. 당시 main editor 38680/game 16784가
실행 중이어서 독점 성능 레그를 보류했다. 소유 측정 Godot는 모두 종료했다.
15:29 레인 반환 후 새 창을 열었으나 H2 중 외부 QA가 진입하여 무효로 닫았다.
15:41 플래그 삭제 확인. 상세는 마지막 `15:29 반환 뒤 측정 창` 절을 따른다.

## 소스와 측정 레인

- 기준: `6eda3b7267e91773abff32da058788c2b2e83411`.
- 편집: `D:/codex_tmp/bosspong_stutter_f_rev3_6eda3b726`,
  `codex/stutter-f-rev3-6eda3b726-20260906`.
- 측정: `D:/codex_tmp/bosspong_g_gate_4e6817c99`.
- `698ae4b2a`는 수정2 후보 브랜치에 보존, 이번 소스에서 제외.
- 기준 수집 직전 기본 `git status --porcelain --untracked-files=all` 0,
  index tree `5929f88427317e10baea8e4f4fb8f9959c405cb6`, Godot 0.
- 기존 게이트의 추적 소스 오버레이 26개와 비추적 오버레이 87개는
  `gate_before_refresh/`에 바이트 보존 후 제거했다. 별도의 작업 트리나 캐시는 복제하지 않았다.
- 증거 루트: `D:/tmp/stutter_audit_0902/f_rev3_6eda3b726_20260906`.
  `head_gate_clean.json`, `gate_refresh_manifest.json`, `run_head_before.ps1`.
- 측정 창 시작: **2026-09-06 11:38 KST**. 단독 Mobile Vulkan, 실제 창 760×750,
  72fps/72 physics ticks, 동일 기본 스매셔 로드아웃. 첫 측정 창 종료는 **12:45 KST**, Godot 0이다.

## F3-1 — HEAD BEFORE (수집 완료)

정본은 LOG+SAMPLES, DETAIL/RING OFF, 각 120초다. 프레임 링 진단과 구분한다.
유효한 FAIL은 재시도하여 대체하지 않는다. 오류/오염 레그만 무효로 분리한다.

| 스테이지 | 정본 더블링 | 결과 | 증거 케이스 접미사 |
|---|---:|---|---|
| S1 | 9/58 = 15.5% | FAIL | `1348_20260906023859030` |
| S2 | 20/59 = 33.9% | FAIL | `12276_20260906031002584` |
| S3 | 10/59 = 16.9% | FAIL | `1348_20260906024435000` |
| S4 | 5/59 = 8.5% | 단일 레그 15% 미만, 합격 아님 | `1348_20260906024704149` |

케이스의 전체 이름은 `stutter_f_probe_battle_<접미사>`다.
S1~4 engine·wrapper 0, serious 0, companion 0.
**정본 120초 구간 안에서만** 컴포넌트 250ms 이상 0이다. 범위 없는 "정지 0"은 철회한다.
S1의 부분 창 1개는 Boundary proc 29.59ms, S2/S3/S4는 부분 창 없음이다.
부분 창 없음의 최대값은 `null`이며 관측값 0으로 바꾸지 않는다.

### F8 재판정

`head_before_f8_rejudged.json`은 원본 로그 SHA256을 보존하고 새 분석기로 다시 읽은 결과다.
기존 freeze 함수는 이미 모든 non-delta 라벨을 스캔했으므로 정본 구간 0 자체는 바뀌지 않는다.
빠졌던 intro를 컴포넌트 표에 추가하고 8ms 미만도 실제 관측 max를 기록한다.
단일 레그의 분석기 표기는 `BELOW_15_SINGLE_LEG`이며 최종 PASS와 구별한다.

| S | 정본 intro max ms | 정본 ≥250ms 창 | 부트 포함 intro max ms | 전체 ≥250ms 창 |
|---|---:|---:|---:|---:|
| 1 | 16.516 | 0 | 720.456 | 6 |
| 2 | 12.147 | 0 | 1088.416 | 5 |
| 3 | 0.579 | 0 | 721.943 | 1 |
| 4 | 10.774 | 0 | 1353.573 | 3 |

전체 창은 하나 이상의 non-delta 컴포넌트가 250ms를 넘은 2초 로그 창이다.
중첩 라벨 합계나 서로 독립된 정지 횟수가 아니다. 부트 포함 F8은 GREEN이 아니다.

같은 HEAD의 F1 31종은 모두 activation/전체 active_runtime ≤4ms다.
최대 3.336ms(대성영단). 2026-09-06 12:16 KST 수집 종료 후
`head_before_finished_clean.json`으로 HEAD/기본 status 0/동반 Godot 0을 재확인했다.

| item | activation max ms | active_runtime max ms | 케이스 접미사 |
|---|---:|---:|---|
| `gauge_charge` | 0.110 | 0.558 | `12276_20260906031304541` |
| `lingpet_spirit_water` | 0.425 | 1.185 | `1348_20260906025031828` |
| `lingpet_egg` | 0.478 | 0.856 | `1348_20260906025102939` |
| `life_elixir` | 0.164 | 0.764 | `1348_20260906025139940` |
| `vitamin_pill` | 0.156 | 0.576 | `1348_20260906025212869` |
| `aipill` | 0.147 | 0.765 | `1348_20260906025245230` |
| `pandora_box` | 0.087 | 2.092 | `1348_20260906025316075` |
| `mystic_dice` | 0.268 | 0.695 | `1348_20260906025347543` |
| `grenade` | 0.141 | 0.812 | `1348_20260906025417630` |
| `flare` | 0.138 | 2.377 | `1348_20260906025458800` |
| `tear_gas` | 0.178 | 0.761 | `1348_20260906025550197` |
| `dynamite` | 0.186 | 0.586 | `1348_20260906025655233` |
| `molotov` | 0.215 | 1.145 | `12276_20260906031431754` |
| `stopwatch` | 0.209 | 0.667 | `1348_20260906025803228` |
| `magnet_field` | 0.149 | 0.559 | `1348_20260906025833408` |
| `long_boost` | 0.172 | 0.812 | `1348_20260906025902893` |
| `regeneration_potion` | 0.228 | 2.171 | `1348_20260906025932374` |
| `holy_barrier` | 0.169 | 0.561 | `1348_20260906030001793` |
| `dash_boost` | 0.147 | 0.550 | `1348_20260906030031401` |
| `wall` | 0.154 | 0.585 | `1348_20260906030101074` |
| `trampoline` | 0.213 | 1.149 | `1348_20260906030130732` |
| `campfire` | 0.155 | 0.650 | `1348_20260906030202350` |
| `boomerang` | 0.249 | 0.781 | `1348_20260906030233159` |
| `banana` | 0.186 | 0.613 | `1348_20260906030305527` |
| `soap` | 0.198 | 0.697 | `1348_20260906030402157` |
| `spider_mine` | 0.117 | 0.675 | `1348_20260906030521363` |
| `elixir_of_mastery` | 2.877 | 3.336 | `1348_20260906030620026` |
| `milk_bottle` | 0.135 | 0.648 | `1348_20260906030653681` |
| `cheddar_cheese` | 0.178 | 0.638 | `1348_20260906030726194` |
| `camembert_cheese` | 0.203 | 0.607 | `1348_20260906030758110` |
| `emmental_cheese` | 0.156 | 0.664 | `1348_20260906030839224` |

### 무효 레그

| 케이스 접미사 | 무효 사유 | 처리 |
|---|---|---|
| `1348_20260906024157584` (S2) | F-PROD-03 serious 1, engine 0 / wrapper 1 | 수치 판정 제외, `12276_20260906031002584` 재수집 |
| `1348_20260906024949729` (gauge_charge) | F-PROD-02 serious 1, engine 0 / wrapper 1 | 수치 판정 제외, `12276_20260906031304541` 재수집 |
| `1348_20260906025733441` (molotov) | F-PROD-03 serious 1, engine 0 / wrapper 1 | 수치 판정 제외, `12276_20260906031431754` 재수집 |

## F-PROD-03 — 부트 구슬 생성 오류 (별도 수리 후보, 검증 대기)

오버레이 0 HEAD의 새 프로세스 S2 부트에서 재현했다. 전투 정본 구간 전 오류이며,
프로브 마지막 `ok`와 엔진 exit 0에도 표준 래퍼는 serious 1로 실패했다.

생산 호출 경로 (`godot.log:29`):

`battle_scene_intro_frame_controller._run_boot_warmup_step_with_perf`
→ `battle_boot_warmup_controller.run_boot_warmup_steps_budgeted`
→ `_run_independent_cache_work:595`
→ `gameplay_module_registry.get_instance`
→ `script_instance_cache.get_instance:224 / create_ref_counted:154`
→ `runtime_perk_state` 생성
→ `runtime_perk_unlock_pipeline_state:10`
→ `runtime_perk_active_unlock_flight:20`
→ `smasher_skill_orb_renderer:9`의 `SmasherSkillOrbSlotRenderer.new()`.

오류: `Invalid call. Nonexistent function 'new' in base 'GDScript'.`
구슬 슬롯 렌더러는 `const preload`이며 자체 하위 렌더러 3개와 아이콘 텍스처 5개를 preload한다.
동일 HEAD S1/S3에서는 재현되지 않았다. 관측한 재현 조건은 **새 프로세스의 부트 독립 캐시
준비 중 runtime_perk_state 생성**까지다. 공유 스크립트의 비동기 로드/컴파일과 생성 경합은
검증 전 가설이며, S2 전용 결함·F1 수리 원인·항상 재현으로 단정하지 않는다.
추가 승인에 따라 현재 수리 중이다. `runtime_perk_active_unlock_flight`의 구슬 소비는
`get_slot_positions()` 한 곳뿐이다. 기존 좌표/각도/바운드/캐시를
`smasher_skill_orb_layout.gd`로 그대로 이동하고 HUD가 이를 상속하며,
비행은 부트에서 position-only owner를 생성한다. 이 경로가 전체 렌더러와 슬롯 렌더러를
생성할 필요를 제거했다. HUD의 실제 렌더러 준비를 첫 draw로 미루지 않았다.
36 좌표 조합 및 실제 해금 비행 smoke, 기존 렌더러 생성 경로로 되돌리는 RED,
새 프로세스 부트와 실제 화면 확인은 아직 대기다. 엔진의 비동기 컴파일 경합 가설은
확정하지 않으며, 오류 숨김/null 폴백으로 유효화하지 않는다.

## F-PROD-02 — 실판 퇴화 입력 수리

후보 커밋 `54e7c832a76764201651253e72d166f49f112318` (착지 전).
오류 해소 씰만 GREEN이며 S2/S3 성능 씰과 분리한다.

실판 `stutter_f_probe_battle_42092_20260906033644199`의 S2에서 serious 3으로 재현했다.
이 레그는 무효이며 합격 표에 넣지 않는다. 실제 입력은 중심
`(-88.833320617675781, 1713.63330078125)`, 반경 `134.75166666666667`이다.
frame/fill/time = `3234/.11183851532165506/68.646`,
`3236/.13085745895496717/68.673`, `3237/.13904290927036503/68.687`.
기존 GRT-006의 반경 ≤58 가정은 실제 창/필러 배치에서 성립하지 않았다.

생산 gauge → orb → liquid 경로에서 기존 점을 그대로 삼각분할한다.
유효 인덱스는 RenderingServer triangle array에 전달하고, 퇴화 면은 제출하지 않는다.
기존 움직이는 수면 polyline은 유지해 폴백이 보인다. 기존 121,203개 sweep에 실판 3개를 추가했다.

`run_liquid_guard_gates.ps1`: 단일 warning(6개) PASS, graceful headless load PASS,
polygon smoke PASS=1/FAIL=0, 기존 unsafe RED=11,184, 실제 퇴화 입력의 reverse Vulkan은
`Invalid polygon`으로 래퍼 FAIL, 복구 Vulkan은 engine/wrapper 0·serious 0.
실제 폴백 843개 유색 픽셀, 정상 LOD 두 장 × 두 복구 비교의 RGBA 차이 모두 0이다.
`liquid_guard_pixel_equality.json`과 `liquid_guard_*` 디렉터리에 원본 보존.

## 프레임별 주인 및 잔여 작업 진단 (합격 근거 아님)

각 doubled frame을 같은 `frame_id`/`mono_usec`의 process·draw·physics ring에 연결한 표는
`stutter_f_probe_battle_40768_20260906034947157_owners.md` (S2),
`stutter_f_probe_battle_40768_20260906035253422_owners.md` (S3)에 있다.
JSON에는 ±3개 선행/후속 프레임의 wall/process/draw/physics/ticks도 보존했다.
표의 최대 주인 순위만으로 캐치업 시작 원인을 단정하지 않는다.

S2 전투 초반 frame 2의 process.intro 36.899ms 중 parallel overflow 36.617ms,
동일 interval wall 61.858ms/ticks 4다. 초기 진단의 983.362ms wall 정지는
process.intro 937.938ms가 먼저 발생했으며 engine delta는 107.829ms로 제한됐다.
player/ball의 여러 catch-up tick 합계를 그 정지의 선행 원인으로 잘못 부르지 않는다.
초기 29620 계열 표는 process 주인 누락 수정 전 산출물이므로 최종 판정에 쓰지 않는다.

### F4 중간 진단

LOG/SAMPLES/DETAIL/RING=1, liquid 수리 후의 첫 5초 결과다. 정본 전체 전투 판정과 다르다.

| 레그 | physics max ms | draw max ms | loading step.6 max ms | case suffix | 상태 |
|---|---:|---:|---:|---|---|
| 1→2 | 7.707 | 12.046 | 89.606 | `40768_20260906035536005` | draw 미달 |
| 4→5 | 11.376 | 11.912 | 13.831 | `40768_20260906035709291` | physics 미달 |
| 5→6 | 12.377 | 12.433 | 14.547 | `40768_20260906035753296` | 양쪽 미달 |

2→3 `40768_20260906035626134`는 F-PROD-03 serious 1로 무효다.
재수집 `26180_20260906040039018`은 유효이며 수치 정리는 후속 표에 합친다.
1→2 step.6의 대형 owner는 stage2 boss defeat idle/click sheet 준비다.
4→5 physics는 lingpet.ball_hit 6.758ms, 5→6은 ball callback 8.358ms까지 좁혔다.

### F5/F6 후보 검증 진행

S2/S3 타원 면의 점과 색을 유지한 사전 인덱스 후보는 고정 장면
2 stages × 3 caps × 3 poses의 Vulkan RGBA가 positive/reverse/restored 모두 완전히 같다.
그러나 이 18장에는 실제 내용이 약 286×282로 축소되어 그려졌다.
파일 크기 760×750만 검사한 도구 결함이므로 **수락 해상도 증거로 무효**다.
logical viewport도 760×750으로 고치고 교차 반복 재캡처를 대기한다.
p95 개선도 실행 순서/장면에 따라 일관되지 않아 성능 GREEN으로 부르지 않는다.
`draw_owner_comparison.json`, draw case `5752_20260906040325327 / 040353634 / 040421548`.

매 idle frame의 점수판 `get_method_list()`를 정본 5인자 인터페이스 호출로 대체한 후보는
실제 parent→child 활성/비활성/완료 경로에서 update/redraw/deferred result/logger/RNG 결과가
reverse와 정확히 같았다. 2,000회 호출 positive 6,941us / reverse 441,685us.
`reflection_dispatch_smoke.log`의 wrapper PASS=1/FAIL=0. 전체 전투 개선은 별도 재측정 대상이다.

점수판은 `80cb4bcb2`, ID 정규화는 `1af0b87d4`로 분리 커밋했다.
ID는 20 입력(정본/별칭/공백/Variant)의 config/controller/deps/movement/RNG 결과 동일성을
확인했다. 한 번의 2,000-call 진단 수치를 전투 개선 주장으로 쓰지 않는다.

### 파일 크기 실험과 intro 요청 소유자

12개 LOG/SAMPLES/DETAIL/RING 진단 모두 engine/wrapper 0, serious 0, companion 0.
`metadata_crossover_summary.json`. 파일 크기 metadata 후보의 2→3 loading step 6은
positive 83.817 / reverse READ 9.576 / restored 78.928ms다. 개선 확정 불가로 승격 보류했다.
입력 결과 동일성은 missing/empty/nonempty/mounted PCK에서 검증했고,
PCK에서 metadata 크기가 0인 비어 있지 않은 파일은 원래 READ fallback이 필요했다.
실험은 `codex/stutter-f-file-size-experiment-20260906`, `9b04085d7`에 보존하고
현재 F 후보는 원래 READ로 되돌렸다. 이 실험은 착지 대상이 아니다.

동일 S3 sheet의 두 번째 poll에서 availability 검사만 83.474ms였다.
이미 성공적으로 요청한 소유자는 같은 import sidecar/플랫폼 파일 검사를 반복할 필요가 없다.
이 반복만 생략하는 별도 후보는 terminal status/get, foreign owner, fallback 규칙을 유지한다.
스모크와 전/후 교차 반복은 대기 중이다. `battle_resources.gd`는 수정하지 않았다.

### F6 실제 첫 접촉

유효 `22376_20260906044920765`의 S6 첫 접촉은 companion 15.820ms이며,
release_control 15.507 / audio .082 / bounce .050 / gauge .014ms다.
정리 경로가 없는 Stage 1 채찍 상태를 `get_instance`로 새로 생성한다.
현재 후보는 존재하는 상태만 peek하여 해제하고, 실제 활성 채찍 처리와 공/게이지/RNG는
원래 경로와 비교하는 smoke 및 역검증을 준비했다. 검증/성능 합격은 대기다.

## F7 — 정상 종료와 진단 무효 분리

자동 창 배치는 하지 않았다. lifecycle 전용 플래그만 게임 실행/수집 뒤 소유 에디터를 정상 종료한다.
가림/최소화 각각 2분은 S2/S3 PASS 뒤 관제탑의 사용자 수동 배치 대기다.

- `f7_lifecycle_1`: 내장 창에서 760×750 크기 조건 실패 후 종료 프로세스 우선순위 설정 접근 거부.
  무효. 래퍼 조기 이탈을 고쳐 종료 중 사라진 PID를 구분하고, 실제 살아 있는 PID의
  우선순위 검증 실패는 끝까지 수집한 뒤 무효 처리한다.
- `f7_lifecycle_2`: game collected=true, NORMAL_QUIT marker 1, engine exit 0, 설정 byte-identical 복원,
  도구 게임/에디터 종료 후 Godot 0을 확인했다. 그러나 serious 13 / game serious 10 / foreign PID
  21588 한 표본으로 **전체 레그는 무효**다. 정상 종료 관측을 F7 비교 PASS로 승격하지 않는다.
- 게임의 SceneTree singleton 오류 10건: SceneTree 스크립트의 EntryPrewarm preload가
  SceneTree 생성 전 diagnostics static initializer를 실행하는 도구 경로.
  entry graph를 deferred `_run` 안에서 load하도록 후보 수리했다(후속 F7 검증 필요).
- 에디터 전역 스캔: HEAD의 `active_item_pokhwatan_rebrand_smoke.gd`와
  `active_item_throw_dynamite_renderer_smoke.gd`가 이미 이동/삭제된 renderer 상수 11개를 참조한다.
  baseline 전역 스캔 오류이며 touched-path warning PASS와 구분한다. 원문은 editor.log에 보존했다.
- 추가 1회는 아직 실행하지 않았다. 두 baseline smoke를 Script 상수 dictionary로 읽도록
  바꾸어 에디터 parsing과 해당 feature의 runtime RED를 분리했다. 없는 API는 계속 실패해야 한다.
  첫 통합 경고 스캔은 Script cast 누락으로 실패했고 수정했다. 단일 래퍼 재검증은 대기 중이다.
  14:00 원본 `orb_all_warning.log`는 보존했다. 원인 파일은
  `active_item_pokhwatan_rebrand_smoke.gd:26,27` 및
  `active_item_throw_dynamite_renderer_smoke.gd:13`이다. 새 진단 코드가 preload 상수에
  `get_script_constant_map()`을 바로 호출하여 발생한 Parse Error:
  `Cannot call non-static function "get_script_constant_map()" on the class ... directly. Make an instance instead.`
  이 3건과 종속 load 오류 2건 때문에 scanner 내부 done/engine 0 뒤 표준 래퍼가 실패했다.
  Script 리소스를 `(Renderer as Script)`로 명시해 호출 대상을 고쳤다.
  이는 후보 도구 수정의 결함이며 기존 VFX API 부재와 별개다. 재실행으로 원본 RED를 덮지 않는다.

### (b) 보상 카드

**유예**. 기존 후보는 p95 ≤4ms를 충족하지 못했고, 698ae4b2a는 재적용하지 않았다.
보상 카드 재설계와 결과 동일성/픽셀/교차 반복 증거 없이 GREEN으로 닫지 않는다.

## 측정 창

모두 KST, 종료 때 소유 Godot 잔존 0 확인. 진단은 성능 합격 근거가 아니다.

| 창 | 시간 | 내용 |
|---|---|---|
| 1 | 11:38–12:45 | HEAD before, 최초/네이티브/intro 진단, liquid 오류 씰 |
| 2 | 12:49:05–13:02 | S2/S3 하위 주인, F4 4개와 무효 2→3 재수집 |
| 3 | 13:03:25–13:05 | 고정 장면 Vulkan 타원 positive/reverse/restored |
| 도구 창 | 13:08–13:21 | F7 lifecycle 2회, 둘 다 전체 레그 무효 |
| 4 | 13:24–13:30 | 요청 시작·공/수호령 하위 주인 진단 |
| 5 | 13:32–13:36 | texture availability 하위 구간과 ID 후보 |
| 6 | 13:38–13:50 | 파일 크기 P/R/P 12개 진단; Godot 0 반환 |
| 검증 보류 | 14:00–14:01 | 통합 경고 스캔 RED 후 외부 에디터 PID 45500 등장, 순차 실행 계약으로 보류 |

14:19:31 기준 외부 에디터 45500과 자식 게임 50164가 실행 중이다. 종료하지 않았다.
레인 반환 시점을 비동기로 요청하고 코드/기록/검증된 관심사 커밋을 진행했다.

## 14:19 당시 대기열 — 아래 갱신 절로 대체됨

현재 후보 HEAD `0c24247d4` (liquid `54e7c832a`, scoreboard `80cb4bcb2`,
ID `1af0b87d4`, F8 tool `0c24247d4`). 부트 구슬/타원/intro 요청/수호령/추가 도구는
미커밋 후보이며 Godot 검증을 완료하지 않았다. `git diff --check`와 Python analyzer self-test는 통과했다.
메인 트리와 main/editor 프로세스는 변경하지 않았다.

1. 모든 Godot 0 확인 및 측정 창 시작 보고 후 증거 루트의
   `run_orb_f7_final_gates.ps1`: 모든 수정 `.gd`를 한 호출의 표준 warning wrapper로 검사,
   headless load, 실제 해금/로더/H2/수호령 스모크, 두 미래 VFX API 스모크의 명시적 baseline RED,
   F7 lifecycle 추가 1회. `f7_lifecycle_3` 출력 디렉터리는 아직 존재하지 않으며 추가 시도 미소진이다.
2. `orb_position_owner_reverse.patch`를 gate에만 적용해 기존 전체 렌더러 생성 경로로
   해금 smoke를 되돌린 RED를 수집하고 `orb_position_owner_restore.patch`로 회복.
   이는 생성 의존성 RED이며 비결정적 엔진 오류의 강제 재현이라고 부르지 않는다.
   수호령은 `STUTTER_F_COMPANION_COLD_CLEANUP_REVERSE=1`로 absent-owner 생성 요청 RED,
   복구 후 active whip/bounce/gauge/RNG 동일성 확인. 부트 구슬 새 프로세스/실제 HUD도 확인한다.
3. `run_draw_native_crossover.ps1`로 실제/논리 760×750 BEFORE/AFTER/BEFORE/AFTER 18장씩 재수집,
   픽셀 비교와 실제 이미지 검토. 옛 축소 캡처를 수락 해상도 증거로 재사용하지 않는다.
4. 소유 요청 availability와 첫 companion contact를 같은 진단 플래그로 교차 반복한 뒤
   F4 네 진입을 판정한다. `transition_samples`는 playable 이전 로딩, `samples`는 이후 첫 5초다.
5. 관심사별 후보 커밋 후 단독 LOG/SAMPLES 정본 S1~4 각각 최소 2개 유효 120초 레그,
   **모두** <15%일 때만 최종 스테이지 PASS. 전/후 개선 주장에는 교차 반복을 함께 남긴다.
   무효 레그는 별도 표이며 합격 표에서 제외한다. 사용자 체감은 별도 미검증이다.

## 14:36 레인 반환 이후 검증 갱신

이 절이 위의 14:19 대기 상태를 갱신한다. 14:36:45 KST Godot 0으로 창을 열었다.
14:00 `orb_all_warning.log` RED는 위 원인/원문과 함께 보존했다.

- `orb_all_warning_2.log`: 수정 29개 `.gd`를 **단일 표준 래퍼 호출**로 PASS.
  `orb_load.log`: headless load PASS, 정상 terminal 확인.
- `orb_positive_smokes.log`: orb/loader/companion PASS, H2 FAIL 139로 **전체 래퍼 RED**.
  주된 실패는 menu compiled script 중복 요청과 queue 완료/소비자 준비 단언이다.
  원인 미해결이며 baseline으로 단정하지 않는다. 제한 시간 45초/허용폭은 유지했다.
  다음 H2 단독 포함 실행은 PASS였고, 실패 시 queue 소유자 진단만 추가했다.
- `orb_all_warning_3.log`: 위 H2 진단 추가를 포함한 30개 `.gd` **단일 호출 PASS**.
  `orb_restored_h2_smokes.log`: orb + H2 PASS 2 / FAIL 0.
  이 재실행으로 앞선 H2 RED를 지우지 않는다.
- `orb_reverse_h2_smokes.log`: flight가 전체 renderer를 생성하도록 되돌리면
  `F-PROD-03: position-only flight must not construct the render graph` serious 1,
  engine 0이어도 **wrapper RED**. 원복 후 36개 좌표/기존 해금 동작 PASS.
  의존성 불변식의 역검증이며 비결정적 엔진 오류의 강제 재현이라고 주장하지 않는다.
- `companion_cleanup_reverse_smoke.log`: absent whip 생성 요청 1로 engine/wrapper RED.
  `companion_cleanup_restored_smoke.log`: absent 생성 0, 기존 활성 whip/공/게이지/RNG
  결과 동일성 PASS 1 / FAIL 0. 실제 첫 접촉 성능은 후속 교차 반복 대상이다.
- `f7_catalog_baseline_red.log`: HEAD의 두 미래 VFX API smoke는 engine 1씩,
  PASS 0 / FAIL 2를 유지했다. 에디터 parse 가능화가 feature 합격은 아니다.

### F7 마지막 추가 시도 소진 — 전체 무효, 비교 보류

14:44–14:47:51 KST `f7_lifecycle_3`: engine exit 0, normal quit marker 1,
game collected=true, game serious 0, companions 0, priority errors 0,
project 설정 exact bytes 복원, 종료 후 Godot 0. SceneTree 조기 preload 수리의
게임 경로와 정상 종료는 관측했다. 그러나 editor serious 4 때문에 **전체 레그 INVALID**다.

원인은 HEAD 추적 파일 `tests/lingpet_mokrin_transform_registration_smoke.gd:313,325,329`의
`Static function "is_mokrin_transform_engaged()" not found in base
"res://scripts/characters/smasher_player_controller.gd"` Parse Error 3건과 종속 load 오류 1건이다.
해당 파일과 project 설정은 gate에서 변경하지 않았다. 추가 1회 제한을 소진했으므로
F7을 더 재시도하지 않는다. 가림/최소화 2분 수동 비교 및 F7 성능 합격은 **보류**다.

## 14:51 이후 픽셀·도구·후보 갱신

### 픽셀과 우선순위

14:51:56–14:54:00 KST, `draw_native_before1 / after1 / before2 / after2.log`.
case prefix `41992`, suffix `055156095 / 055227008 / 055256245 / 055325573`.
각 18개 장면: S2/S3 × 72/90/144 cap × 3 pose, 각 120 표본.
실제 창과 논리 viewport 모두 **760×750**, 18장 × 3 비교 = **54쌍 RGBA 다른 픽셀 0**.
S2/S3 이미지를 실제 크기로 검토했으며 기존 축소 캡처를 대체한다.
before는 polygon 호출만, after는 미리 만든 triangle 인덱스 호출만 관측했다.
`draw_native_comparison.json`에 각 p95와 호출 횟수/픽셀 비교를 보존했다.

이 네 레그는 serious/companion 0이다. 다만 Windows console의 엔진 자식이 시작 직후
AboveNormal로 바뀌었다가 BelowNormal로 복구된 기록이 있다. 첫 표본과의 정확한
시간 관계가 없으므로 **이 p95는 성능 합격 근거로 쓰지 않는다**.
순서별 수치도 일관되게 개선되지는 않았다. 픽셀 동일성과 시간 판정을 분리한다.

도구에 PID 확인 절차를 추가했다. battle/draw는 main 로드/표본 수집 전에 자신의 PID를
기록하고, 표준 래퍼가 소유 프로세스·BelowNormal을 검증해 파일로 응답할 때까지 기다린다.
입장 뒤 우선순위 변경은 즉시 무효다. `priority_gate`/시작 전 drift는 run.json에 보존한다.
이 변경은 생산 로딩/프리웜을 지연시키는 런타임 변경이 아니라 측정 도구 실행 전 조건이다.
새 조건으로 성능 전/후를 모두 다시 수집해야 한다. F7은 추가 실행하지 않았다.

### 재개 중 오염과 기능 확인

- 14:55:25–14:56:10 `contact_native_1`, case `36484_20260906055524950`:
  main `fx_rain_arachne_boundary_audit_20260906.gd` 스모크 PID 17236/19584 진입으로 INVALID.
  최초 manifest의 gate HEAD 읽기는 safe.directory 경로 오류로 비어 있었다. 원문 보존;
  별도 확인한 gate HEAD는 6eda3b726이며 다음 runner부터 저장소 루트 경로로 고쳤다.
- 14:56:31 이후 `contact_native_2`, case `49220_20260906055631754`:
  타 세션 Godot 진입으로 다시 INVALID. 두 레그 모두 첫 접촉 결과/합격 표에서 제외했다.
  다른 세션 프로세스는 종료하지 않았다. 14:57에 실행 보류 조정 회신을 요청했다.
- `orb_standalone_render.log`, case `5140_20260906055919186`: engine/serious 0이나
  외부 경고 스캔·load 동시 실행이며 760×750 창은 pillar를 잘라낸다. 부트 경로 기능 관측만,
  HUD 전체 검토/성능 판정 근거 아님.
- `orb_standalone_native_render.log`, case `1692_20260906060045406`: engine/serious 0,
  companion 0, 우선순위 확인 후 새 프로세스의 실제 전체 3072×1670 Vulkan 캡처를 검토했다.
  Smasher 5개 구슬/HUD와 전투 진입 정상. 2초 기능 QA이며 120초 정본 PASS가 아니다.

### 추가 표준 게이트와 RED 보존

`priority_all_warning_1.log` 및 최종 `final_all_warning_1.log`는 각각 **31개 스크립트
단일 래퍼 호출 PASS**. `final_headless_load_1.log`는 graceful shutdown terminal 포함 PASS.
로더 외부 reverse를 실제 단언에 연결한 뒤 `loader_owned_reverse_smoke.log`는
첫 소유 요청 검사 횟수 3(기대 1)으로 engine/wrapper RED, 복구는 1회/원경로 3회,
terminal texture와 데이터 동일성 PASS 1 / FAIL 0이다. 허용폭/기한 변경 없음.

`ball_owner_label_smokes.log`: 공 이벤트·수호령 PASS, `ball_boss_skill_pause_context_smoke`
최루탄 alias 및 canonical boss-skill pause 플래그 두 단언 FAIL로 **전체 PASS 2 / FAIL 1**.
계측된 ball processor/update/egg 3개 파일만 정확한 6eda3b726 원본으로 돌린
`ball_label_baseline_red.log`에서도 같은 두 단언 RED를 확인했다. 계측 원복/복구 증거를
보존했으며 전체 트리가 원본 HEAD였다고 주장하지 않는다. 이 별도 정지 플래그 결함을
프레임 최적화 변경으로 고치거나 가리지 않는다.

### 관심사별 후보 커밋

브랜치 `codex/stutter-f-rev3-6eda3b726-20260906`; 착지/푸시하지 않았다.

| 관심사 | 후보 | 근거 / 한계 |
|---|---|---|
| liquid 생산 오류 | `54e7c832a` | live 입력·역검증·Vulkan, 성능은 별도 |
| 점수판 dispatch | `80cb4bcb2` | 결과/RNG 동일성, 전체 전투 대기 |
| ID 정규화 | `1af0b87d4` | 20 입력 동일성, 전체 전투 대기 |
| F8 분석기 | `0c24247d4` | intro 포함, 단일 레그 PASS 금지 |
| 수호령 기존 whip 정리 | `662641e90` | 역검증 RED/복구 GREEN, 첫 접촉 교차 미수집 |
| F-PROD-03 위치 주인 분리 | `ae9cbfc70` | 의존성 역검증 RED·좌표 동일·실제 HUD |
| 타원 topology | `b28ad042d` | 픽셀 동일, 성능 합격 보류 |
| intro 소유 요청 중복 검사 | `3a17d362a` | 역검증 RED/terminal 동일, 진입 교차 대기 |
| 계측·F7 수명·우선순위 도구 | `b1d483fd7` | 정상 종료 범위와 무효 레그 분리, 아래 미해결 RED |

파일 크기 실험 `9b04085d7`은 별도 실험 브랜치에 보존했고 현재 후보에는 없다.
`battle_resources.gd`는 6eda3b726과 동일하다. 프리웜을 첫 사용으로 미루지 않았다.

### 15:14 인계 상태

- `contact_functional_only.log`, case `31284_20260906060754533`: 실제 live serve 이후
  메인 physics의 첫 companion contact 1회, engine/serious/companion 0.
  release_control 8us, companion owner max 292us는 기능 QA의 단일 진단 관측이다.
  독점 강제/교차 반복이 없으므로 성능 합격이나 과거 15.507ms 대비 개선 주장에 쓰지 않는다.
- 원래 ball/egg 계측 소스를 복구한 뒤 `final_restored_all_warning.log`는
  **31개 단일 표준 래퍼 PASS**. `final_restored_positive_smokes.log`는 공 이벤트,
  orb, loader PASS 3 / **H2 FAIL 1**, 따라서 전체 RED다.
- H2 재현은 **175단언 실패**. 추가 진단은 45초 시점
  `active_script_root=res://scripts/stages/stage3/stage3_boss_variant_skill_state.gd`,
  `queued_roots=191`, `completed_unharvested=0`, pending=[]를 기록했다.
  이것은 활성 작업/잔여 큐를 지목한 관측이며 해당 스크립트 자체의 생산 결함이나
  외부 프로세스의 인과를 확정한 것이 아니다. 139단언 최초 RED와 175단언 재현을
  모두 보존하고, 중간 PASS를 최종 H2 GREEN으로 쓰지 않는다. 제한 시간 45초 그대로다.
- 마지막 headless load는 `final_headless_load_1.log`의 graceful shutdown PASS다.
  이후 임시 역검증은 원래 후보 바이트로 복구했으며 새 런타임 변경은 없다.
- `candidate_gate_final_source_manifest.json`: 후보 `b1d483fd7` / gate 6eda3b726,
  변경 Godot 38경로의 LF 정규화 내용 동일. analyzer와 PS wrapper 3개는
  CRLF/LF 바이트 차이만 있으며 양쪽 SHA256을 모두 기록했다. gate는 현재 후보 오버레이이며
  원본 HEAD/오버레이 0이라고 부르지 않는다. 최초 F3-1 원본 측정 증거와 분리한다.
- 15:14:15 main editor 38680 + game 16784 실행을 확인했다. 외부 세션을 종료하지 않았다.
  독점 창은 14:56/14:57 간섭으로 닫았고, 이후는 표준 기능 QA 창이었다.

### 레인 재조정 후 남은 정확한 실행

1. Godot 0 확인/창 시작 보고. `run_f3_crossover.ps1 -Kind contact -Stages 6 -Tag <new>`:
   첫 접촉 before/after/before/after. `contact_native_1/2`는 재사용하지 않는다.
2. 같은 runner `-Kind entry -Stages @(2,3,5,6)`으로 네 진입을 교차 수집한다.
   `samples`의 playable 이후 첫 5초 physics ≤8ms/draw ≤12ms와,
   `transition_samples`의 로딩 step 6을 별도로 판정한다.
3. 새 우선순위 조건으로 draw 교차 p95를 다시 수집할 경우 기존 로그를 덮지 않도록
   `run_draw_native_crossover.ps1`의 증거 이름을 새 태그로 만든다. 픽셀 54쌍은 이미 확인했다.
4. `run_f3_crossover.ps1 -Kind canonical -Stages @(1,2,3,4) -Tag <new>`:
   각 120초 before/after/before/after, LOG/SAMPLES=1 DETAIL/RING=0, companion 0.
   before는 correctness 수리를 유지하고 선언한 reverse 5개만 되돌린 대조군이며,
   원본 6eda3b726 BEFORE라고 부르지 않는다. 각 after 2개 **전부** <15% 필요.
5. 최종 소스에서 F1 31종 첫 사용 유지, F8 전체 범위 및 컴포넌트 max, 잔여 RED를 합쳐 판정.
   F7 마지막 시도는 소진했으므로 재실행하지 않는다. (b)와 파일 크기 실험은 유예 유지.

## 15:29 반환 뒤 측정 창 — 15:41 종료

사용자 지시: Godot 0 → `LANE_BUSY.flag` → H2 단독 1회 → 대기열 3/4/5.
공유 루트 `D:/main/bosspong/LANE_BUSY.flag`를 15:34에 예약 상태로 생성했다.
그때 이미 실행 중인 호란 QA는 종료하지 않고 기다렸다. **15:36:28.449 KST Godot 0**을
확인해 플래그를 측정 상태로 바꾸고 H2를 표준 `run_smoke_tests.ps1` 단일 호출로 실행했다.

- `lane1529_h2_stdout.log`: **H2 118단언 RED**, `Smoke summary: PASS=0 FAIL=1 TOTAL=1`.
  45초 시점 활성 루트는 `res://scripts/core/battle_scene_overlay_frame_controller.gd`,
  queued_roots=134, completed_unharvested=0, pending=[]다. 허용폭/45초 기한 변경 없음.
- 같은 시각부터 호란 Vulkan QA PID 35156/15464, 뒤이어 VFX QA PID 16284/11420 등이
  실행됐다. **외부 실행 겹침으로 단독 판정 INVALID**이며 이전 H2 RED를 대체하지 않는다.
  원본 `lane1529_h2_run.json`, 재분류 `lane1529_h2_audited.json`에 명령/시각을 보존했다.
- 새 외부 감시 스크립트가 표준 smoke의 중간 PowerShell helper를 추적하지 못해
  소유 엔진 22184/10124까지 companion으로 기록했다. 원본 222표본을 보존했다.
  유일한 H2 log 경로+script 경로로 분리하면 명령이 확인된 외부 표본은 134개/6 PID이고,
  명령을 읽지 못한 2표본은 미분류다. 오분류를 고쳐도 실제 외부 겹침은 남는다.
- 외부 PowerShell 프로세스의 native ExitCode가 null로 남았다. stderr의 표준 래퍼 throw와
  smoke FAIL terminal은 확인됐으나 **관측하지 못한 native 종료 코드를 1로 채우지 않는다**.
  모니터 후속본은 프로세스 handle을 유지하고 전체 부모 체인을 추적하도록 준비했다.
  비-Godot `exit 7` 프로세스에서 종료 코드 7 수집을 확인했으며 H2를 추가 실행하지 않았다.
- 단독 조건이 깨진 뒤 **대기열 3/4/5는 시작하지 않았다**. 플래그 확인 경로 및 다른 세션
  Godot 보류 적용 여부를 사용자에게 요청했다. 외부 프로세스 종료/메인 소스 수정 없음.

H2 실행 종료 **15:37:18.444**, 창 정리 종료 **15:41 KST**.
`lane1529_window_closed.json`에 종료 당시 외부 PID와 플래그 내용을 보존했고,
소유 gate Godot 0 확인 후 요청대로 `D:/main/bosspong/LANE_BUSY.flag`를 삭제했다.
`Test-Path=False` 확인. 현재 수락 결과가 추가된 레그는 **0개**다.
다른 세션의 실행 보류가 실제 적용된 레인에서 남은 교차 반복/정본 판정이 필요하다.

## 남은 계약

F3-2 S2/S3 원인 수리/정본, F3-3 진입 4개 최종표, F3-4 draw 3개·콜백 2개,
F3-5 보상 판단·F7 잔여 도구 검증, F3-6 최종 행렬이 남아 있다.
`battle_resources.gd`는 HEAD 그대로다. 698ae4b2a 재적용 없음.

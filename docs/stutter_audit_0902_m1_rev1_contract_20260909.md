# M1 수정1 — 표시 조건 비교와 전투 진입 스냅샷 계약

정본: 관제탑의 `docs/stutter_audit_0902_m1_rev1_confound_first_codex_handoff.md`와
2026-09-09 사용자 보충 지시. 원안의 실로드아웃 구현·최적화는 유예한다.
격리 브랜치는 `codex/m1-real-loadout-20260909`, 런타임 기준은
`9a1cdb4ec984d147cf509f0ecb434d18123a919e`, 선행 입력 감사는 `358253ab08`이다.
본 트리 착지는 관제탑 소관이다. 이 문서는 측정 절차와 씰 계약이며 성능 결과표는 별도 회신에 둔다.

## M1R-1 비교 조건

| 조건 | 렌더러 | 실제 프레임버퍼 | 표시 모드 | 층별 레그 |
|---|---|---|---|---|
| A | Mobile | 760×750 | 창 | 2 |
| B | Forward+ | 760×750 | 창 | 2 |
| C | Mobile | 3840×2160 | 전체화면 | 2 |
| D | Forward+ | 3840×2160 | 전체화면 | 2 |
| E 참고 | Forward+ | 2020×1246 | 창 | 1 |

S1·S5·S7 각각 `A1 B1 C1 D1 D2 C2 B2 A2 E1` 순서, 총 27레그다.
같은 기존 기본 시작 로드아웃(smasher, 반복 서브·점수 재무장)을 사용한다.
기존 프로브는 측정 중 자연 아이템 획득과 점수판 전환을 허용한다.
진입 스냅샷의 층별 일치는 전체 측정 구간의 고정 보유물을 뜻하지 않는다.
각 레그는 새 프로세스·격리 userdata, 72 FPS/72 physics ticks,
120초 LOG+SAMPLES, 링 OFF다. 모든 조건에서 부팅 후 표시 설정, 고정 12프레임 안정화,
프레임버퍼 readback 1회, 다시 12프레임 안정화가 `CanonicalBegin`보다 앞에 있다.
실제 렌더러·창·readback 이미지 크기·모드·화면·
VSync·FPS·physics ticks·canvas_items를 기록하며 하나라도 불일치하면 실패한다.
최종 PNG 저장용 readback/저장은 `CanonicalEnd` 이후다. 기본 프로브 호출의 760×750 계약은 유지한다.

첫 A 파일럿에서 창은 760×750인데 `ViewportTexture.get_size()`가 286×283을 반환해
표시 게이트가 실패했다. [Godot 4.6.2 소스](https://github.com/godotengine/godot/blob/4.6.2-stable/scene/main/viewport.cpp#L145-L173)에서
이 API가 stretch 변환을 반영함을 확인했다. 이 값은 `texture_reported_size`로만 보존하며,
수용은 실제 이미지 readback 크기로 판단한다. 실패한 파일럿은 정식 비교에 포함하지 않는다.

사용자가 확정한 실판 조건은 RTX 5070 출력, 주 모니터 네이티브 3840×2160 전체화면,
Forward+다. 보조 모니터는 2560×1600이다. C/D에서 화면 0의 네이티브 크기를 직접
확인한다. `stretch/mode="canvas_items"`이므로 실제 framebuffer 크기를 수용 근거로 삼는다.
VSync는 기존 진단 하네스의 OFF로 고정한다. 실판의 다른 표시·입력·플레이 차이가 모두
통제됐다는 주장은 하지 않는다. C/D와 A/B의 차이에는 창/전체화면 모드 차이도 들어간다.

`run_stutter_m1_stage.ps1`은 기존 레인 토큰·나이틀리 게이트·해제 후 10분 간격을 사용한다.
각 레그 전후 HEAD·index·Godot 소스 해시를 확인한다. `inspect_stutter_m1_source.py`는
추적 소스가 전부 커밋과 일치할 때만, 해당 소스에 대응하는 엔진 생성 `.gd.uid`,
`.gdshader.uid`, PNG/WAV의 native `.import`를 별도 메타데이터로 고정할 수 있다.
UID 구문과 import의 source_file/importer를 확인하고 목록·SHA256을 receipt/manifest에
보존한다. 엄격한 `source_exact=false` 판정은 그대로 남기며
`source_admitted_with_pinned_metadata`를 별도로 기록한다. 추적 소스 변경이나 다른
untracked 소스는 차단한다. 역검증 플래그는 모두 0으로 고정하고 복원한다.
기존 wrapper의 단독 프로세스·BelowNormal 실측·Git/LFS I/O 경합 게이트를 사용한다.
각 레그 시작 전에도 30초 연속 I/O 정상 관측을 요구하며, 최대 180초 동안 확보되지
않으면 새 프로세스를 시작하지 않는다. 측정 중 원래 게이트는 그대로 유지된다.
I/O 게이트는 모든 외부 부하를 포괄하는 검출기가 아니며, 관측된 Git/LFS 경합을 검출한다.
사용자 실플레이 중에는 측정·커밋·대용량 I/O를 하지 않는다.

후속 레그가 경합으로 중단되면 이미 완주한 레그를 보존하고 `-LegNames`로 남은 레그만
원래 순서대로 재개할 수 있다. 수용은 레그별 120초 완주·wrapper/engine exit 0·소스 전후
일치·경합 없음 및 소유 측정 창의 정상 해제 영수증을 모두 요구한다. 실패·부분 레그는
표에 남기되 대비 계산에서 제외한다. 각 조건은 서로 다른 case의 1/2번 레그가 정확히
하나씩 있어야 한다. 재개 전후 커밋에서 실행기·분석기·문서만 바뀌어도 Godot 실행 소스,
리소스, 고정 생성 메타데이터 전체의 경로/SHA256 합성 해시는 동일해야 한다.
소스 영수증 자체의 SHA256과 해당 candidate HEAD를 먼저 확인하며, 실행 소스 해시가
다르거나 같은 case를 재사용하면 층별 대비를 완성으로 판정하지 않는다.

2026-09-09 15:59 사용자 재개 지시에 따라 S5·S7의 D 조건을 우선 수집한다.
첫 창은 S5 D1/D2 → S7 D1/D2 → S1 A2/E1, 이후 S5·S7의 남은 조건을 수집한다.
`-ReuseOwnedWindow -KeepOwnedWindow`는 이미 소유한 토큰으로 다음 층 묶음을 이어갈 때만
사용한다. 성공한 중간 묶음은 토큰을 유지하고, 실패한 묶음과 마지막 묶음은 해제한다.
외부 배치 소유자도 finally에서 남은 자기 토큰을 해제해야 한다. 재사용 없이 유지 옵션을
주면 레인 취득 전에 거부한다. 모든 묶음의 manifest는 실제 `window_tag`를 보존하고,
분석기는 그 창의 정상 해제 영수증을 확인한 뒤 개별 레그를 수용한다.

분모는 CanonicalBegin~CanonicalEnd 안에서 `00.playfield_frame_total n>=100`이고
메타 비용 라벨의 `max_us > 1000` 제외 규칙을 통과한 창이다. 제외 라벨은
`draw.scene.tower_reward_pick`, `draw.scene.tower_fullscreen_map`,
`physics.update_driver.scoreboard_result`, `physics.frame_flow.victory_highlight`,
`draw.scene.reward_external_modal`, `process.frame.stage_transition_loading`, `process.frame.intro`다.
n<100 제외가 먼저다. 제공 실판 CSV의 841행 전 필드·분류·사유와 일치하는 재구성 규칙이며,
원 생성기나 모든 UI 상태의 직접 관측을 확보했다는 뜻은 아니다.
초기 n 조건만의 집계는 메타 화면을 포함했으므로 `legacy_n_only`로 보존하고 주 수용에서 교체한다.
예를 들어 S1 D1/D2의 초기 1.69%/1.69%는 2.56%/2.63%로 정정한다.
`process.shell.delta max>=27776us`인 창을 더블링으로 센다. 이는 더블링 **창 비율**이며
프레임 비율이나 FPS가 아니다. 4K가 느려져 n<100인 창이 늘면 표본 검열이 생기므로
제외 수·n·delta max를 함께 기록한다. 유효 창 0개는 통과가 아니다.
flow_update/playfield의 주 수치는 각 라벨이 존재하는 **창 평균의 산술평균**이다.
라벨 누락 수와 호출 수 가중 평균도 별도로 보존한다.

실판 CSV의 INCLUDED 369창과 INCLUDED_CONTAMINATED 10창은 구별한다.
보고된 379창 기준과 경합 표시 10창을 제외한 369창 기준을 모두 계산한다.
CSV 경합 표시는 delta/draw/physics의 서로 다른 최대값을 뺀 >20ms 프록시이며,
실제 외부 경합의 원인을 입증하지 않는다. 하네스에도 동일한 `csv_clean_proxy`를 별도로
적용하고 원래 Git/LFS 실행 게이트와 구별한다.
교란 대비는 B−A, D−C(렌더러), C−A, D−B(해상도/창 모드),
D−B−C+A(상호작용), D−A(결합)로 제시한다.
실판−D 잔차를 로드아웃 비용으로 단정하지 않는다.

사용자의 후속 지시로 `b4f994eb7` 기준 전량 재수집은 철회했다. 재개 20레그는
`3ecfbcbf8fd3dbd136ec7b37079e6e7417f07c49`에 고정했고 선행 7레그와 런타임 합성 해시가 같다.
게임 종료 통보 뒤 남은 8레그만 이어가며 실제 플래그 경로·토큰·시작과 종료를 보고했다.
반복된 I/O 계수기 오류 후 외부 조정기에 레그별 새 PowerShell, 최초 180초 안정 대기,
약 966초 관측 주기에 따른 시작 지연을 추가했다. Godot 0 상태에서도 시간 초과를 관측했다.
시작 지연은 입장 휴리스틱이며 원인 규명이나 계수기 수정이 아니다. 원래 계수기 호출,
3초 제한·32MiB/s 임계값·실행 중 관측과 실패 판정은 유지했다. 알려진 GetAmped나
Robocopy가 있으면 입장을 거부하며 타 세션의 프로세스를 종료하지 않는다.
원래 레그별 30초 안정 대기·예약 길이·해제 후 10분 간격도 유지했다.
실행 순서와 대기 방식의 차이를 결과에 남기고 계수기 실패 레그는 수용하지 않는다.

## M1R-2 출력과 소유 경로

운영 소유 경로는 `battle_scene_stage_intro_flow_lifecycle.begin_ball_spawn_intro` →
`battle_perf_logger.log_battle_entry_loadout` → `battle_perf_loadout_snapshot.build`다.
기존 `_ball_spawn_intro_started` 진입 래치가 설정된 직후, 공 소환 인트로 전에 호출한다.
일반 서브나 반복 idle 호출은 다시 직렬화하지 않는다. 같은 층에 재진입해도 래치가
재설정되므로 별도 entry_sequence를 기록한다. 성능 LOG가 꺼지면 스냅샷 로거는 즉시 반환한다.

로그 형식은 `[BattlePerf-Loadout] {한 줄 JSON}`이며 schema=1이다.

| 필드 | 내용 |
|---|---|
| entry_sequence, phase, stage, character | 진입 순번, before_ball_spawn_intro, 현재 층, 런타임 캐릭터 ID |
| inventory_count, inventory | 보유 아이템 수와 ID·장착 여부·장착 슬롯 |
| active_slot_count, active_slots | 액티브 슬롯 수, 각 ID·수량 |
| perks | 런타임 퍽 ID/레벨, 신체 수련, 가방 확장 등 기존 저장 스냅샷 |
| fusion | 기존 퍽 융합 스냅샷 |
| guardian | 보유/활성 수호령 ID, 배치, 스킬 로드아웃/레벨, 성장·강화·기간 등 기존 저장 스냅샷 |
| equipped_player_skills | 캐릭터 장착 스킬 ID |
| growth | 누적 샘 기도 횟수, 아이템 퍽 레벨 보너스 |
| missing_owners, complete | 미생성 소유자 명시; 누락을 빈 로드아웃으로 위장하지 않음 |

캐시된 운영 소유자만 조회한다. `get_instance`를 통한 생성, 이미지 처리, 리소스 로드,
게임 RNG, 저장 파일 쓰기는 하지 않는다. Soldier는 Commando 소유자의 읽기 전용
장착 스킬 accessor를 사용한다. 새 실로드아웃 fixture나 아이템 부여 경로는 추가하지 않는다.

## 상시 프레임 예산 씰

씰의 단언은 **전투 상시 프레임에서 스냅샷 수집·직렬화·출력 추가 호출 0회**다.
`_process`, `_physics_process`, `_draw`, periodic logger, sample/ring 경로에는
스냅샷 호출이나 확인 분기를 추가하지 않는다. 진입 시 한 번의 비용이 0이라는 뜻은 아니다.
진입 수집+JSON 직렬화와 print 시간을 각각 마이크로초로 보존한다.

`battle_perf_loadout_entry_smoke.gd`는 운영 진입 함수를 사용해 1회 진입 후 1,000회 반복,
같은 층 재진입, LOG OFF의 소유자 조회 0회, 누락 소유자, 실제 Commando accessor를 확인한다.
중복 방지 조건을 임시 제거한 역검증은 `M1_ENTRY_SEAL_FAILED: expected one entry,
emitted 1001 lines`, 엔진/래퍼 exit 1, PASS=0 FAIL=1로 실패했다. 조건 복원 후 기존 로거
스모크와 함께 PASS=2 FAIL=0, wrapper exit 0을 확인했다.
수정 `.gd` 6개 경고 스캔과 전체 headless load의 graceful shutdown도 통과했다.

추가 운영 증거는 모든 정식 레그의 `m1_loadout_before.entries=1`,
`m1_loadout_after_entries=1`, complete=true, `CanonicalBegin` 전 로그 1행이다.
이 조건을 만족하지 않는 레그는 분석기가 수용하지 않는다. 실제 레그의 결과와 진입 비용은
측정 회신에 기록한다. 실제 사용자 로드아웃 재현 및 성능 최적화 수용은 본 배치 범위 밖이다.

## 구현 검증 영수증

M1R-2 커밋: `ff9259703b524ccbe6f0c4b63d18b28d346e00bd`.
증거 루트는 `D:\tmp\stutter_audit_0902\m1_rev1_20260909`이다.
`snapshot_red_guard.log`, `snapshot_final2_green.log`, `warning_final.log`,
`headless_load.log`에 실제 래퍼 종료와 말단 판정을 보존했다.
분석기 8개 검사는 평균 정의, 부족/중복/오염 레그, 구간 밖 스파이크와 메타 화면 제외,
n<100 제외, 잘못된 표시 크기와 재출력 거부, 생성 메타데이터의 좁은 허용,
실행 소스·초기 로드아웃 혼합과 case 재사용 거부를 검증한다. 분류기 5개 검사는
메타 제외 제거 반증, n 우선순위, 엄격한 경계값, 경합 프록시 구별, CSV 변조 거부를 포함한다.
이 13개와 선행 입력 감사 5개를 합친 최종 18개 검사·wrapper exit 0,
실판 841/841행 일치는 결과 영수증에 기록한다.
Windows PowerShell Tee-Object의 UTF-16 로그와 엔진/JSON의 UTF-8을 모두 읽는다.

2026-09-09 13:59~14:02 표시 기능 QA는 noncanonical/SAMPLES ONLY/1초이며
성능 정본 레그가 아니다. 외부 I/O가 있는 동안 성능 수치 수집을 계속 차단하고,
표시 크기·캡처·진입 횟수의 기능 계약만 먼저 검증한 것이다.

| 기능 QA | 실제 렌더러/창/이미지 | entry 전→후 | 결과 |
|---|---|---|---|
| `stutter_f_probe_battle_31156_20260909045940129` | Mobile, 창 760×750, PNG 760×750 | 1→1, complete=true | wrapper exit 0, probe ok, 캡처 확인 |
| `stutter_f_probe_battle_36392_20260909050106231` | Forward+, 전체화면 3840×2160, PNG 3840×2160 | 1→1, complete=true | wrapper exit 0, probe ok, 캡처 확인 |

두 case는 격리 프로젝트의 `.godot/codex_captures/` 아래 있다. A는 좁은 창에서
좌우 HUD 일부가 잘리고 D는 넓은 화면에 전체 HUD가 보였다. 따라서 해상도 대비에는
종횡비·화면 배치·보이는 HUD 영역 변화도 포함된다. 이 결과를 순수 픽셀 수만의 효과로
해석하지 않는다. 기능 QA의 진입 시간은 성능 수용 근거로 사용하지 않는다.

캐시 준비는 donor/target 소스 SHA256과 import 설정이 일치하는 2,612개 산출물
(12,142,356,492바이트) 및 소스 MD5를 검증한 2,331개 import 메타데이터만 복사했다.
불일치 import는 격리 트리에서 생성했다. 준비 wrapper는 Windows Process.ExitCode가
빈 값으로 돌아와 exit 1을 냈으므로 import wrapper 자체를 GREEN으로 보고하지 않는다.
엔진 import 로그에는 오류가 없으며 이후 정식 headless load와 A/D Vulkan 기능 QA가 통과했다.
엔진이 정규화한 무관한 import UID 2개는 원래 값으로 좁게 복원했고, 무관한 생성 UID는 보존했다.
80GiB 잔여 공간 기준을 낮추거나 캐시를 링크하지 않았다.

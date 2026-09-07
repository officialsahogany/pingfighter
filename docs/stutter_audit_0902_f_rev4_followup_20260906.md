# 배치 F 수정4 — 독립 측정 및 원인 수리 보고

지정 대기열의 입력·overflow·로그 교차, 진입 두 경로, 링 OFF 정본 S1~4 각 3레그 및 두 방식 비교를 수집했다. **정본 모든 레그는 15% 미만이지만, S4 라운드 재시작에서 1.9초 정지가 남았다.** S4는 실제 유효 창이 176개여서 177창 조건을 충족하지 못한다. 최종 수용이나 정지 0을 선언하지 않는다.

| 항목 | 증거로 확정한 범위 | 남은 제한 |
|---|---|---|
| 계측기 | display 부트 조회 1회, 주기 설정 파일·모니터 조회 0, 역옵션 RED | 과거 정본의 계측기 비용과 D: 오염을 새 게임 BEFORE로 사용 금지 |
| 입력·overflow·로그 | 각 생산 경로의 역검증 RED와 B1/A1/B2/A2 비용 교차 완료 | 전체 게임 이벤트 동일성 및 전체 프레임드랍 감소로 확대 금지 |
| 4→5 첫 overlay | 실제 반경 프리웜, 픽셀/RNG 동일성, gauge 10.586→2.735 / 10.178→2.718ms | 옛 playable 이후 UI 6.921ms 사건은 같은 원인인지 미확정 |
| 5→6 catch-up | 옛 최초 발생은 frame 225의 tick 249/250으로 정정, 새 네 레그 미재현 | 옛 tick별 하위 라벨 결측으로 최초 tick 내부 주인 미확정 |
| 링 OFF 정본 | S1~4 각 3레그 수집·환경 대조, 모든 레그 <15% | S4 2/176으로 177창 조건 불충족, 재시작 의존성 준비 1,900.350ms 미수리 RED |
| 오류·별건 | serious 오류와 WARNING을 따로 기록, 무효 원본·14:00 RED 보존 | ObjectDB 종료 경고, F-PROD-04, 타세션 WIP, F7/(b) 및 사용자 체감은 별도 |

이벤트 가설 (a)는 최초 입력의 모듈 생성과 첫 overlay의 반경 캐시 생성에 한해 두 교차쌍으로 지목했다. 주기성 가설 (b)는 2초 로그 flush의 display 조회 및 중복 노드 조사에 연결했다. 오디오·자동 저장·GC·셰이더 컴파일의 주기적 원인이나 잔여를 무작위 잡음 (c)으로 분류할 증거는 없다. 계측기 결함과 저용량 환경이 있었던 옛 레그의 편차 전부를 게임 자체나 한 원인으로 설명했다고 선언하지 않는다.

**기존 정본 수치는 계측기 자체 비용 포함.** display 진단이 주기 로그에서 설정 파일과 모니터 정보를 다시 조회하여 실제 정지를 만들었다. 기존 18레그와 보강 수집 18레그는 주인 귀속 및 계측기 결함의 증거로만 사용하고, 게임 수리의 BEFORE나 합격 근거로 사용하지 않는다. display 조회를 부트 한 번으로 고친 상태에서 스테이지별 새 기준 2레그를 수집한 뒤 입력·overflow·로그 수리를 각각 두 쌍씩 교차했다. 사용자 F5 체감 판은 관제탑이 모든 계측 플래그 OFF로 별도 요청한다.

## 소스와 증거 경계

- 관제탑 기준은 사용자 지정 `b13911a97fb20f962f0ef096c914c9474fbeb0ef`이다. 런타임 `b46ccd525`, 도구 `df0c396a3`를 포함하고 타원 후보 및 `698ae4b2a`는 포함하지 않는다.
- 후보 브랜치: `codex/stutter-f-rev4-b13911a97-20260906`. 본 트리에는 편집·스테이징·착지·푸시하지 않았다.
- 게이트: `D:/codex_tmp/bosspong_g_gate_4e6817c99`. 최초 17,931개 실체 파일 대조 결과는 정확한 Git blob 14,291개, 정확한 LFS 실체 2,160개, 줄바꿈만 다른 파일 1,480개, 소스 불일치 0개다. 일부 자산의 Git M 표시는 raw binary blob과 LFS clean-filter의 저장 형식 차이이며, 이를 깨끗하게 보이도록 자산을 덮어쓰지 않았다.
- 증거 루트: `D:/tmp/stutter_audit_0902/f_rev4_b13911a97_20260906`. `gate_exact_head_receipt.json`, 각 `*_manifest.json`, `source_verified_*.json`에 소스·플래그·실행 경로를 기록했다.
- 매 레그는 새 Vulkan Mobile 프로세스, 760×750, 72 FPS / 72 physics, 기본 Smasher 로드아웃, 표준 래퍼, BelowNormal, 별도 userdata/log를 사용한다. 반복 서브와 매치 종료 직전 점수 초기화가 있는 하네스이며 사용자 실플레이의 합격 근거로 바꾸지 않는다.
- 정본 후보 자료의 LOG+SAMPLES와 추가 메모리 계측은 진단이다. 시스템 PageReads는 Godot 고유 페이지 폴트를 입증하지 않는다. 링 ON/OFF 및 교차쌍의 플래그를 맞춘다.

## 측정 창

- 20:37:27 KST 토큰 예약, 첫 실제 측정 시작 21:09:06 KST.
- 23:48:15 KST Godot 0 확인 후 첫 창 종료 및 자기 플래그 삭제. 4시간 예약 만료 전에 같은 시각 새 무작위 토큰으로 두 번째 창을 열었다.
- 두 번째 창은 9월 7일 00:48:52.412 KST Godot 0에서 종료하고 플래그를 삭제했다. 사용자 조정 이후 각 스테이지 세트마다 플래그를 삭제하고 최소 10분을 해제한다. 첫 재확보 가능 시각은 00:58:52.412였으나 다른 세션 Godot가 있어 재확보하지 않았다.
- 매 실행 셸은 `lane_owner.json`의 자기 토큰을 `PINGFIGHTER_MEASUREMENT_LANE_TOKEN`에 설정한다. 토큰 값은 보고서에 싣지 않는다.
- 새 S1 첫 창은 01:30:15 KST Godot 0에서 시작했으나 실행 세션이 사라졌다. 마지막 엔진 로그는 01:32:32, 확인 시 Godot 0이며 래퍼 종료값 null, `run.json`/`battle.json`/TSV/종료 영수증이 없었다. `instrument_fixed_baseline_s1_01_invalid.json`에 무효 처리했고 게임 BEFORE 및 합격 표에서 제외했다. 플래그는 01:39:09 KST 삭제, 다음 확보는 01:49:09 이후다. 종료 원인을 사용자 조작이나 런타임 결함으로 단정하지 않는다. 재시도는 별도 숨김 실행기의 PID·상태·로그를 파일에 남기며 새 `_02` 태그를 사용한다.

## F4-1: 링 허용과 전량 표

초기 같은 S2 ON/OFF 교차는 OFF1 47/50, ON1 42/56, OFF2 35/52, ON2 36/44 더블링 창이었다. 창 수 차이가 5개와 1개여서 두 쌍 모두 차이 ≤1인 계약을 충족하지 못했다. 따라서 링 ON 자료에는 정본 수용 판정을 부여하지 않는다. 이후 늘어난 진단 라벨에도 이 실패를 뒤집는 허용을 부여하지 않았다.

최초 18레그 `f0c4f9a7c` 자료는 관측된 더블링 215행을 보존했다. 그러나 수집 시작 직후의 입력 구간과 종료 직전 프레임이 빠질 수 있어 전량 표를 완성했다고 닫지 않았다. 이 자료는 `f4_1_baseline_all_doubling_frames.csv`, `f4_1_baseline_combined.json`에 남긴 제한된 진단이다.

수집기는 입력보다 앞서 최초 부분 구간을 열고, 마지막 요청 구간을 닫은 뒤 덤프한다. 이벤트는 프레임 ID뿐 아니라 실제 단조시각 구간으로 연결한다. TSV의 프레임·틱·이벤트 행 수를 헤더와 대조하고 덮어쓴 이벤트 0, 구간 내 미연결 이벤트 0, 시작·끝 경계를 검사한다. 최초 구간을 없애는 스모크 RED와 마지막 프레임 대기를 없애는 실제 실행 RED를 각각 확인했다. 실패한 역검증 레그는 합격 표에 들어가지 않는다.

입력 준비 원복은 초기 스크립트 요청과 객체 생성에 모두 적용해야 한다. 첫 역픽스처는 객체 생성만 제외하여 새 입력 스크립트가 이미 컴파일되는 결함이 있었다. `35b3c744b`가 공통 계획 접근자로 두 경로를 통일했다. 측정 직전에도 네 입력 캐시가 모두 비었고 사전 입력 샘플이 없음을 별도 기록한다. 수정 후 S1 첫 레그에서 입력 생성/처리 171.654ms, 뒤따른 물리 8틱과 다음 프레임 3틱을 포착했다. 후속 공 물리 라벨을 최초 정지의 원인으로 혼동하지 않는다.

### 보강 18레그의 귀속 자료 (게임 BEFORE 사용 금지)

`2ebd9f50d`에서 입력·overflow·로그 재사용 역옵션을 모두 1로 둔 18레그는 더블링 프레임 893행을 남겼다. 프레임·틱·이벤트 전량 표는 `f4_1_covered_all_doubling_frames.csv`, 구간 검증 및 레그별 provenance는 `f4_1_covered_combined.json`, 시각화는 `f4_1_covered_timeline.png`다. 래퍼/엔진 오류 0, serious 0, companion 0이나, 이 사실은 계측기 비용이나 저장 공간 오염을 해소하지 않는다.

| 스테이지 | 더블링/기록된 유효 창 (실행 순서) | 더블링 프레임 | 처음 20초 프레임 |
|---|---|---:|---:|
| S1 | 4/59, 10/58, 36/57, 34/58 | 196 | 78 |
| S2 | 22/59, 28/44, 10/59, 7/59, 7/59, 42/59 | 236 | 40 |
| S3 | 54/58, 15/59, 3/59, 10/59 | 117 | 24 |
| S4 | 15/58, 35/56, 48/52, 33/50 | 344 | 116 |

관측한 최대 라벨은 원인 확정과 다르다. S3 첫 레그의 더블링 81프레임 중 54개가 로그 flush와 겹쳤고 52개는 display가 최대 라벨이었다. S2 두 번째 레그에는 wall 13,538.805ms, display 13,470.292ms가 있었다. FPS delta의 clamp나 44개만 남은 창의 분모로 실제 정지를 축소하지 않는다. 최초 입력과 준비되지 않은 overflow는 초기 이벤트에 연결되며, display는 약 2초 로그 주기에 연결된다. 반면 효과 물리의 큰 프레임 합계는 여러 catch-up tick의 합인 경우가 있어 앞 프레임의 정지와 분리한다. 보스·오디오·autosave·GC·shader의 결정적/주기적 원인이나 잔여가 순수 잡음이라는 판정은 아직 증명하지 않았다.

### D: 환경 표와 오염

과거 18레그에는 실행 중 D: 표본이 없었다. 아래는 이미 남긴 아카이브 종료 출력에서 복원한 경계 값이며 실행 중 최솟값이 아니다. 바이트 전량 표는 `f4_1_covered_environment.csv/json`이다. GB는 10억 바이트다.

| 스테이지 | 레그별 아카이브 뒤 D: 여유 GB | 환경 표시 |
|---|---|---|
| S1 | 0.969, 0.945, 0.907, 0.885 | 4개 모두 5GB 미만 경계: 오염 |
| S2 | 0.861, 0.822, 0.813, 0.786, 0.758, 14.407 | 1–5 오염. 6도 직전 경계 0.758GB여서 오염 표시 |
| S3 | 40.336, 40.313, 40.289, 40.245 | 기록 경계는 5GB 이상, 실행 중 최솟값 미기록 |
| S4 | 40.182, 149.775, 149.743, 149.707 | 기록 경계는 5GB 이상, 실행 중 최솟값 미기록 |

새 래퍼는 각 레그의 시작·종료와 약 1초 간격 D: 여유 공간 및 조회 시간을 기록한다. 표본 중 한 번이라도 5,000,000,000바이트 미만이면 환경 오염으로 표시하며 성능 수용에서 제외한다. 5GB 미만이면 다음 레그도 시작하지 않는다. 과거 미기록 값을 새 실행으로 덮거나 안전했다고 추정하지 않는다.

## F4-2: 관심사별 후보와 역검증

### 계측기 수리 뒤 첫 S1 세트의 입력 조건 차이

`instrument_fixed_baseline_s1_02` 두 레그는 3/59(5.0847%), 2/59(3.3898%), 래퍼/엔진 0, serious 0, companion 0이었다. display는 양쪽 부트 1회/주기 0회, 구성 비용 p95 0.059/0.056ms다. D: 최소 관측값은 149.813/149.917GB로 5GB 미만 표본은 없었다. 전량 표에는 더블링 14프레임이 있으며 이벤트 덮어쓰기·구간 내 미연결 이벤트는 0이다.

그러나 첫 레그는 `battle_scene_input_controller`만 부트 완료 전에 이미 생성돼 있었다. 나머지 입력 모듈 3개는 비어 있었고 두 번째 레그는 4개 모두 비어 있었다. 처음 레그를 최초 입력 생성 수리의 BEFORE로 쓰지 않는다. `battle_scene_shell._unhandled_input()`은 컨트롤러를 가져온 뒤 그 컨트롤러 내부에서 부트 게이트를 검사하므로, 부트 입력이 바깥 컨트롤러만 생성하는 경로가 존재한다. 해당 레그의 입력 원문은 기록하지 않아 실제 이벤트 종류/발생 주체는 단정하지 않는다.

S1 첫 레그의 input 최대 416.004ms와 overflow 최대 60.347ms, 둘째 레그의 146.494ms와 0.675ms도 보존한다. outer controller가 먼저 생성됐다고 나머지 입력 그래프 비용까지 사라진 것은 아니다. 첫 레그 wall 최대 441.388ms, 둘째 169.790ms여서 더블링 비율만 보고 정지 0이라 선언할 수 없다. 부트 입력 차단을 재현·검증한 동일 하네스로 새 기준을 다시 고정한다. 게임 런타임의 입력 분기를 고쳐 이 차이를 숨기지 않는다.

하네스 후보 `3a8bf4683`은 부트와 창 크기 준비 중의 입력만 차단하고 측정 경계 전에 노드를 제거한다. `boot_input_guard_positive_01`은 실제 부트 중 마우스 입력 주입 1건을 차단해 입력 캐시 4개가 모두 비어 있는 채 수집을 마쳤다. `boot_input_guard_reverse_01`은 차단을 해제하여 주입 전 false였던 바깥 컨트롤러가 부트 완료 때 true가 되고, `cold input fixture was prewarmed before the measurement boundary`로 엔진/래퍼 1의 의도한 RED가 됐다. 둘 다 진단 주입 플래그 1이며 다른 세션이 있는 기능 검증이라 성능 근거는 아니다. 통합 경고 `boot_input_guard_warning_all_01`은 단일 래퍼 38파일 통과, `boot_input_guard_load_01`은 정상 종료 및 래퍼 0이다.

최종 새 기준 소스는 `3a8bf4683b613a98f94c538eba01699b67348239`, 관련 40파일 불일치 0이다. 유효 태그는 S1·S2 `_03`, S3 `_04`, S4 재수집 `_05`이며 `fixed_baseline_selected_tags.json`으로 명시한다. 진단 입력 주입은 OFF, 부트 차단은 ON이며 게임 수리 역옵션 3개는 모두 ON이다. 앞선 S1 `_02`, 무효 S3 `_03` 및 S4 `_04`를 새 기준에 섞지 않는다.

### 확정된 계측기 상태의 새 기준 (진단, 수용 선언 아님)

| 스테이지/레그 | 더블링/유효 창 | 비율 | D: 시작/종료/최소 관측 GB | D: 실행 표본 | 입력 최대 ms | overflow 최대 ms | display p95 ms |
|---|---:|---:|---|---:|---:|---:|---:|
| S1/1 | 5/58 | 8.6207% | 130.530 / 130.378 / 130.378 | 149 | 266.139 | 12.836 | 0.075 |
| S1/2 | 2/59 | 3.3898% | 130.506 / 130.356 / 130.356 | 138 | 155.725 | 0.444 | 0.067 |
| S2/1 | 2/59 | 3.3898% | 158.785 / 182.816 / 158.785 | 179 | 323.012 | 13.377 | 0.059 |
| S2/2 | 1/59 | 1.6949% | 182.946 / 182.795 / 182.795 | 137 | 155.135 | 0.059 | 0.060 |
| S3/1 | 3/59 | 5.0847% | 218.665 / 218.514 / 218.514 | 141 | 363.655 | 0.009 | 0.062 |
| S3/2 | 0/58 | 0.0000% | 218.642 / 241.648 / 218.623 | 138 | 740.729 | 0.094 | 0.073 |
| S4/1 | 1/59 | 1.6949% | 200.684 / 198.586 / 198.586 | 146 | 229.095 | 9.524 | 0.055 |
| S4/2 | 3/59 | 5.0847% | 198.678 / 197.597 / 197.597 | 138 | 156.833 | 0.319 | 0.073 |

S1 두 레그는 입력 캐시 4개 모두 빈 상태, 부트 display 1회/주기 0회, serious 0, companion 0, D: 5GB 미만 표본 0을 확인했다. 더블링 프레임은 13/4개이며 처음 20초에 12/2개가 집중됐다. wall 최대는 290.863/183.892ms로 ≥250ms 프레임이 1/0개다. 이벤트 덮어쓰기와 구간 내 미연결 이벤트는 모두 0이다. 유효 창 58개인 첫 레그를 59개로 채우지 않는다. 링의 새 정본 허용은 아직 없으므로 이 표는 수리 교차를 위한 진단 기준이다.

S1 창은 02:08:43.975 KST 시작, 02:14:15.436 종료(Godot 0, 플래그 삭제), S2 재확보 가능 시각은 02:24:15.436이다. 단계별 환경 표는 각 `*_manifest.json`, `run.json`, `instrument_fixed_baseline_*_03.csv/json`에 보존한다.

S2 두 레그도 입력 캐시 4개 모두 빈 상태, 부트 display 1회/주기 0회, serious 0, companion 0, D: 5GB 미만 표본 0이다. 더블링 4/2프레임 중 처음 20초는 3/2개, wall 최대 351.528/182.786ms, ≥250ms 프레임 1/0개다. 전량 표 `instrument_fixed_baseline_s2_03_all_doubling_frames.csv`는 6행이며 이벤트 덮어쓰기·구간 내 미연결 이벤트는 0이다. 첫 레그 D: 경계가 158.785→182.816GB로 늘었으나 이 작업은 해당 증가를 일으킬 파일 삭제를 수행하지 않았다. 증가의 주체나 성능 영향은 미확인이다. 부트 playable 시간 75.053/25.677초도 보존하며 이 진단 하네스 값을 사용자 F5 로딩 판정으로 대체하지 않는다.

S2 최초 입력의 하위 비용은 controller lookup 127.376/61.636ms, dispatch 195.608/93.480ms다. 전체 323.012/155.135ms를 바깥 컨트롤러 조회 하나로 전부 귀속하지 않는다. 두 레그의 첫 입력 프레임에는 물리 8틱, 다음 프레임에는 3틱이 있으며, 최초 정지와 뒤따른 catch-up을 구분한다. 입력 경로의 구체적 수리 효과는 아래의 동일 플래그 교차 결과로 판정한다.

S2 창은 02:24:18.657 시작, 02:30:24.327 종료(Godot 0, 플래그 삭제), S3 재확보는 02:40:24.327 이후다. 비용 집계는 측정 begin/end 사이에 닫힌 프레임을 사용하여 최초 입력 구간은 유지하고 종료 뒤 저장·정리 프레임은 제외한다. `input_dispatch_samples`는 `Input.parse_input_event` 호출 시간이지 실제 입력 핸들러의 동기 비용이 아니므로 입력 수리 비교에는 링의 `input.shell.total`을 사용한다.

무효 시도를 제외한 S3 `_04` 창은 02:57:15.932 시작, 03:02:41.649 종료(Godot 0, 플래그 삭제), S4 재확보는 03:12:41.649 이후다. 입력 캐시 4개는 모두 비어 있었고 display 부트 1회/주기 0회, serious 0, companion 관측 0, D: 5GB 미만 표본 0이다. 더블링 7/2프레임 중 첫 20초는 4/2개, wall 최대는 409.693/766.758ms이며 각 레그에 ≥250ms 프레임이 1개씩 있다. 전량 표 `instrument_fixed_baseline_s3_04_all_doubling_frames.csv`의 9행은 이벤트 덮어쓰기·구간 내 미연결 이벤트 0으로 대조했다.

**S3/2의 0%는 정지 0이 아니다.** 최초 로그 창은 playfield n=91, engine delta max=118.793ms여서 기존 n≥100 분모에서 제외됐다. 그 구간의 링에는 입력 740.729ms 및 wall 766.758ms가 남아 있다. 기록된 58창을 59창으로 채우지 않으며 제외 창과 실제 wall 정지를 별도로 보고한다. S3/1의 logger 전체 p95는 11.763ms, S3/2는 10.037ms다. S3의 입력 lookup/dispatch 최대는 120.012/243.611ms 및 294.411/446.286ms다.

S3/1의 외부 메모리 진단 조회 최대는 5,113.417ms였고, S3/2의 시스템 PageReads 최대는 초당 3,173회였다. 이 조회는 Godot 콜백 라벨 밖의 계측이며 긴 조회 동안 프로세스 폴링 간격도 늘어난다. 이를 특정 Godot 페이지 폴트나 관측하지 않은 침입의 증거로 단정하지 않는다. 진단 플래그 및 쿼리 시간을 교차 양쪽에 동일하게 보존하고, 환경 기록과 런타임 소유 라벨을 구분한다. S3/2의 D: 여유 공간 증가 역시 외부 환경 변화로 남기며 주체·성능 영향은 미확인이다.

S4 `_05` 창은 03:25:35.622 시작, 03:31:04.555 종료(Godot 0, 플래그 삭제), 다음 재확보는 03:41:04.555 이후다. 반환 간격 뒤 Godot 0·플래그 없음 30초 연속 조건을 추가했고, 두 레그 모두 입력 캐시 4개가 비어 있음, display 부트 1회/주기 0회, serious 0, companion 관측 0, D: 5GB 미만 표본 0을 확인했다. 더블링 2/8프레임 중 처음 20초는 2/2개, wall 최대 259.803/182.512ms, ≥250ms 프레임은 1/0개다. logger 전체 p95는 10.374/12.149ms다.

새 기준 8레그는 같은 HEAD와 관련 40파일 해시를 대조했다. 선택 태그 전량은 `instrument_fixed_baseline_1_2_3_4_selected.csv/json`, 더블링 전량은 `instrument_fixed_baseline_all_doubling_frames.csv` 42행, 검증/주인은 `instrument_fixed_baseline_combined.json`, 시각화는 `instrument_fixed_baseline_timeline.png/svg`다. 그림도 직접 확인했다. 처음 20초의 더블링은 29/42개이고, 입력 최대 라벨은 8레그 모두 첫 프레임에 있다. wall ≥250ms는 5레그에 남았다. 8레그의 관측 비율이 모두 15% 미만인 사실은 링 허용·최종 3레그 자료·사용자 체감의 수용을 대신하지 않는다.

### 선행 계측기 수리: display 부트 스냅샷

관심사별 후보는 display/전환 계측 `cf4b4f05a`, display 부트 캐시 수리 `f43646855`, D: 환경 기록 도구 `213353118`이다. 최초 기준 시도 소스는 `213353118b8ca32eb8c0ebb5eecc47479e158d96`였으며, 위에서 설명한 입력 조건 수리 후 새 기준은 `3a8bf4683`으로 고정했다. 두 소스 모두 관련 40파일 대조 불일치 0이다. 기존 입력·overflow·로그 재사용 후보는 새 기준에서 모두 역옵션 1로 비활성화한다.

`BattleSceneLifecycle.initialize()`의 실제 `configure_window()` 직후 `BattlePerfLogger.prewarm_display_metadata()`를 한 번 호출한다. 주기 boundary/gap 로그는 부트의 display 스냅샷을 공유한다. `_format_display_summary()`는 설정 파일·DisplayServer·Window 조회를 하지 않는다. FPS, physics tick, 보간, LOD는 메모리 값을 계속 갱신한다. 캐시가 준비되지 않은 상태도 `boot_pending`으로 표기하며 첫 로그에서 늦게 조회하지 않는다. 저장 설정과 창/모니터 정보는 `display_snapshot=boot_once`와 캡처 시각을 붙인 부트 관측값이다.

실제 Vulkan 생산 경로 `display_boot_production_positive_01`은 부트/종료 모두 `boot_queries=1, periodic_queries=0`, 래퍼·엔진 exit 0, serious 0이었다. `display_boot_production_reverse_01`은 같은 경로의 캐시를 역옵션으로 해제하여 `periodic_queries=42`, collected false, 엔진 exit 1/serious 1의 의도한 RED를 확인했다. 양쪽은 각각 companion 6/8이 있던 기능 검증이므로 성능 표에서 제외한다. 양쪽 모두 LOG+SAMPLES+링 플래그가 같으며 캐시 역옵션만 비교 대상이다. 760×750 Vulkan PNG의 실제 S1 렌더도 확인했다.

스모크는 `display_boot_cache_smoke_02` 통과, 역스모크 `display_boot_cache_reverse_01`은 5개 캐시 단언에서 실패했다. 통합 경고는 `display_boot_cache_warning_all_02` 단일 래퍼 38파일 통과, 헤드리스 로드는 `display_boot_cache_load_02`의 graceful shutdown 및 래퍼 exit 0이다. diff check도 통과했다. `display_boot_cache_production_receipt.json`에 생산 경로의 소스 해시, 동등한 플래그, 양쪽 조회 횟수, companion 명령줄을 보존했다. 이 검증은 새 스테이지 기준의 더블링 감소를 대신하지 않는다.

| 관심사 | 후보 | 동작 | 기능 검증 |
|---|---|---|---|
| 로그 flush 반복 조회 | `bf9be62c6` | 동일 flush의 display 조회 재사용, 동일 Script의 콜백 선언을 노드 순회 한 번 동안 재사용 | 실제 노드 결과 동일성, 다음 flush 및 외부 호출의 갱신, 중복 조회 역검증 RED |
| 수호령 overflow 준비 시점 | `af066a32d` | 공통 부트 단계 10에서 선택 화면 자산 준비를 끝낸 뒤 입력 게이트 개방 | 32/32 자산, 실제 준비 단계마다 권위 RNG 동일성, 준비 장벽 역검증 RED |
| 최초 입력 모듈 준비 | `2b80bdbd5`, 보정 `35b3c744b` | 입력 컨트롤러·오버레이·인트로·공유 commando reader를 부트 중 생성 | 실제 레지스트리의 캐시 4개, 생성 전후 권위 RNG 동일성, 초기 요청과 객체 캐시 역검증 RED |

허용폭, 연출, FPS, 물리 틱은 변경하지 않았다. 준비 작업을 첫 사용으로 미루지 않았다. 입력 수정은 공통 초기 요청 계획을 사용하며 `battle_resources.gd`의 사용자 지정 기준을 유지한다.

로그 수리의 S3 교차 2쌍(`cross_logger_01`, 다른 두 수리 활성화)은 아래와 같다. 단위는 ms이며 flush가 있었던 프레임의 p95다.

| 레그 | 노드 조회 p95 | display p95 | logger 전체 p95 | 더블링/유효 창 |
|---|---:|---:|---:|---:|
| B1 | 4.743 | 2.816 | 12.456 | 0/59 |
| A1 | 3.197 | 1.863 | 9.534 | 0/59 |
| B2 | 5.850 | 3.181 | 13.717 | 1/59 |
| A2 | 2.986 | 1.910 | 10.518 | 2/59 |

위 수치는 계측기 수리 전 관측이다. 더블링 창 감소는 입증하지 못했으며, 끝 프레임 경계 보강 전이므로 완전 프레임 수집의 근거도 아니다. 사용자 조정에 따라 게임 수리의 BEFORE로 쓰지 않았다. 새 캐시 기준의 재교차 결과는 아래 `cross_logger_fixed_01` 절에 기록했다.

## 제외·별건·기존 RED

- 원래 S3 세 번째 레그는 D: 용량 고갈로 `run.json`과 TSV가 잘렸고 래퍼가 실패했다. 무효 원본은 보존하며 재실행으로 덮지 않았다. `disk_incident.md` 참조.
- 자체 TSV 및 동일한 종료 덤프는 C: gzip으로 옮겨 해시와 바이트 수를 역검증했다. `trace_archive_receipt.json`이 원래 경로와 압축 파일을 연결한다. 자체 userdata의 Vulkan 캐시도 복원 검증 ZIP과 `gpu_cache_archive_receipt.json`을 남겼다. 타세션 파일은 제거하지 않았다.
- 초기 OFF2에서 다른 세션 Git 작업이 관측됐고, 이전 S3 복구 4레그 끝부분에는 1.7초 Python 분석이 겹쳤다. Godot 침입 여부와 별도로 기록했으며 이를 확인된 성능 원인으로 단정하지 않는다.
- 9월 7일 00:20:37 S2 6레그 종료 시 D: 여유 공간이 이전 758,120,448바이트에서 14,407,303,168바이트로 늘었다. 자체 추적 정리는 논리 크기 120,619,368바이트였으므로 나머지 공간 변화의 주체·시각은 확인하지 못했다. 외부 환경 변화로 기록하며 Godot 침입이나 특정 정지 원인으로 단정하지 않는다.
- 14:00 통합 경고 스캔 RED: `active_item_pokhwatan_rebrand_smoke.gd:26,27`, `active_item_throw_dynamite_renderer_smoke.gd:13`의 Script cast 누락. 원문은 `Cannot call non-static function "get_script_constant_map()" on the class ... directly. Make an instance instead.`이며 parse 3건·load 2건으로 표준 래퍼가 실패했다. scanner의 done/engine 0은 통과가 아니었다. 이후 수리가 이 역사적 실패를 지우지 않는다.
- F-PROD-04: 기준 `lingpet_mokrin_transform_registration_smoke.gd:313,325,329`가 부재 API `SmasherPlayerController.is_mokrin_transform_engaged`를 참조한다. 이 배치의 수리 대상에 포함하지 않았다.
- 본 트리 `battle_field_fx_scope.gd:30`은 타세션 WIP로 기록만 한다.
- 별도 런타임 경고: `WritheEmberMaterial`의 미등록 `smasher_void_phantom_writhe` preset, 최초 입력의 미등록 `active_item_hud_interaction` 키. serious 오류 분류와 별개이며, 전체 런타임 무경고라고 보고하지 않는다.
- F7 수동 창 배치 및 보상 (b) 유예는 이전 계약 그대로다. 클리어 시각 잔여를 전체 픽셀 합격으로 닫지 않는다.

## S3 새 기준 첫 시도의 레인 침입

9월 7일 02:43:30.967 KST에 Godot 0과 토큰 확보 뒤 첫 레그를 시작했으나 02:43:41.174에 다른 세션 Godot를 검출해 래퍼 1로 중단했다. 창은 02:43:41.488에 자기 플래그를 삭제하고 종료했다. 당시 남은 Godot 2개는 침입한 경고 스캔이었다. 엔진 종료값/serious 집계는 null이며 이를 오류 0으로 간주하지 않는다. `instrument_fixed_baseline_s3_03_invalid.json`에 무효 원본을 보존하고 기준·합격 표에서 제외한다. 다음 재확보는 02:53:41.488 이후다. 원시 명령줄만으로 외부 래퍼의 가드 생략·시작 전 통과 여부를 확정하지 않는다.

관측한 침입 명령줄 전량:

PID 17444, UTC 2026-09-06T17:43:41.1735831Z

```text
"C:\Users\woduq\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe" --headless --path D:\codex_tmp\bosspong_fb23_a_b13911a97\godot --log-file D:\codex_tmp\bosspong_fb23_a_b13911a97\godot\.godot\codex_logs\warning_scan_47056_0_20260906174340508.log --script res://tools/gd_warning_scan.gd -- --start-index=0 --max-count=450 --include-path=res://scripts/core/mobile_touch_controls.gd --include-path=res://scripts/hud/stage1_pillar_ui_layout.gd --include-path=res://scripts/stages/common/lingpet_rail_card.gd --include-path=res://scripts/tower_ascent/tower_campfire_presentation_state.gd --include-path=res://scripts/tower_ascent/tower_rpg_dialogue_state.gd --include-path=res://scripts/tower_ascent/tower_scripted_event_presentation_state.gd --include-path=res://scripts/tower_ascent/tower_taiji_elder_presentation_state.gd --include-path=res://scripts/ui/character_live_preview.gd --include-path=res://scripts/ui/character_select_layout.gd --include-path=res://scripts/ui/character_select_screen.gd --include-path=res://tests/backlog_ei2_dash_orb_state_atlas_smoke.gd --include-path=res://tests/feedback23_a_character_text_smoke.gd --include-path=res://tests/feedback23_a_dialogue_pointer_smoke.gd --include-path=res://tests/feedback23_a_pillar_and_badge_smoke.gd --include-path=res://tools/feedback23_a_visual_qa.gd
```

PID 24068, UTC 2026-09-06T17:43:41.1755841Z

```text
C:\Users\woduq\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64.exe --headless --path D:\codex_tmp\bosspong_fb23_a_b13911a97\godot --log-file D:\codex_tmp\bosspong_fb23_a_b13911a97\godot\.godot\codex_logs\warning_scan_47056_0_20260906174340508.log --script res://tools/gd_warning_scan.gd -- --start-index=0 --max-count=450 --include-path=res://scripts/core/mobile_touch_controls.gd --include-path=res://scripts/hud/stage1_pillar_ui_layout.gd --include-path=res://scripts/stages/common/lingpet_rail_card.gd --include-path=res://scripts/tower_ascent/tower_campfire_presentation_state.gd --include-path=res://scripts/tower_ascent/tower_rpg_dialogue_state.gd --include-path=res://scripts/tower_ascent/tower_scripted_event_presentation_state.gd --include-path=res://scripts/tower_ascent/tower_taiji_elder_presentation_state.gd --include-path=res://scripts/ui/character_live_preview.gd --include-path=res://scripts/ui/character_select_layout.gd --include-path=res://scripts/ui/character_select_screen.gd --include-path=res://tests/backlog_ei2_dash_orb_state_atlas_smoke.gd --include-path=res://tests/feedback23_a_character_text_smoke.gd --include-path=res://tests/feedback23_a_dialogue_pointer_smoke.gd --include-path=res://tests/feedback23_a_pillar_and_badge_smoke.gd --include-path=res://tools/feedback23_a_visual_qa.gd
```

재수집은 같은 소스/플래그의 S3·S4 `_04` 태그로 진행한다. 유효한 S1·S2 `_03`과 명시적으로 연결하며 무효 S3 `_03`을 덮어쓰지 않는다.

## S4 레인 침입: instrument_fixed_baseline_s4_04

창 시작 2026-09-07T03:14:50.2665219+09:00, 종료 2026-09-07T03:15:04.8848838+09:00, 다음 확보 가능 시각 2026-09-07T03:25:04.8848838+09:00. 시작 시 Godot 0과 토큰 확보 직후 companion 0을 확인했지만 실행 중 외부 Godot가 들어와 래퍼 1로 중단했다. 자기 플래그는 삭제했다. 엔진 종료값과 serious 집계는 null이며 오류 0으로 계산하지 않는다. `instrument_fixed_baseline_s4_04_invalid.json`에 원본을 보존하고 기준·수용 표에서 제외한다.

관측한 침입 명령줄 전량:

PID 16748, UTC 2026-09-06T18:15:04.5851810Z

```text
"C:\Users\woduq\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64_console.exe" --headless --path "D:\claude_tmp\bosspong_fb23_e_20260906\godot" --log-file "D:\claude_tmp\bosspong_fb23_e_20260906\godot\.godot\codex_logs\smoke_floor_reveal_presentation_smoke_27948_20260906181503620.log" -s "res://tests/floor_reveal_presentation_smoke.gd"
```

PID 12592, UTC 2026-09-06T18:15:04.5861835Z

```text
C:\Users\woduq\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64.exe --headless --path "D:\claude_tmp\bosspong_fb23_e_20260906\godot" --log-file "D:\claude_tmp\bosspong_fb23_e_20260906\godot\.godot\codex_logs\smoke_floor_reveal_presentation_smoke_27948_20260906181503620.log" -s "res://tests/floor_reveal_presentation_smoke.gd"
```

S4 재수집은 `_05` 태그로 진행하며, 10분 반환 후 Godot 0과 플래그 없음이 30초 연속 유지될 때 재확보한다. 이 대기는 실행 전 레인 조정이며 게임 소스·측정 길이·계측 플래그는 바꾸지 않는다.

침입 뒤 확인한 `D:/claude_tmp/bosspong_fb23_e_20260906/godot/tools/run_smoke_tests.ps1`은 14행에서 래퍼 시작 시 가드를 한 번 호출하고, 101행의 테스트별 자식 실행 직전에는 레인을 재검사하지 않았다. 후보 기준의 `invoke_smoke_process.ps1`도 `Process.Start()` 직전에 레인을 검사하지 않으며, `run_warning_scan.ps1`은 초기 가드 뒤 각 청크의 네이티브 실행 직전 재검사가 없다. 시작 검사를 통과한 긴 래퍼가 나중에 확보된 플래그를 확인하지 않고 새 Godot를 시작할 수 있는 구조다. 관측한 외부 실행 시점의 모든 셸 내부 상태까지 포착한 것은 아니므로 각 침입의 유일한 경로라고 단정하지 않는다. 실행 직전 가드 수리는 게임 수리와 분리된 도구 후보로 검증하며 기존 무효 레그를 되살리지 않는다.

### 실행 직전 레인 가드 후보

`a95615b2fd6dc0f192700d8c1de9b5b14aab9a8f`는 PowerShell 5파일만 바꾼 별도 후보다. 스모크 부모와 자식 실행기, 경고 스캔 청크, 헤드리스 로드에서 실제 프로세스 생성 직전에 `Assert-MeasurementLaneFree()`를 다시 호출한다. 최초 래퍼 검사 뒤 다른 세션이 레인을 확보한 경우를 차단한다. 외부의 원시 실행이나 프로세스 생성 순간의 모든 경쟁을 없앤다는 주장은 하지 않으며 companion 관측 및 무효 처리는 유지한다. 타세션 트리에는 직접 착지하지 않았다.

`lane_launch_guard_positive_03`은 레인 없음·타 세션 토큰·자기 토큰·빈 플래그를 검증해 exit 0이었다. `lane_launch_guard_smoke_reverse_02`와 `lane_launch_guard_warning_reverse_02`는 실제 자식 실행기/청크 함수의 마지막 가드를 제거하면 각각 `Late smoke launch guard failed to block...`, `Late warning launch guard failed to block...`에서 exit 1의 RED가 된다. 이 단위 검증은 실제 Godot 대신 Godot 인자를 거부하는 네이티브 PowerShell을 실행 표식으로 사용하므로, 자식이 시작됐는지와 가드가 막았는지를 검증한다. 게임 성능 자료는 아니다. 첫 `positive_01`은 본문 단언이 모두 끝나도 표식 프로세스의 종료값 1이 검증기 밖으로 남아 래퍼 1이 됐다. 이를 통과로 세지 않고 성공 시 명시적 exit 0으로 수리했다.

실제 Godot 경로는 `lane_launch_guard_smoke_actual_01`의 `battle_perf_logger_smoke: ok`, PASS=1/FAIL=0, 래퍼 0으로 확인했다. `lane_launch_guard_warning_all_01`은 분리 호출 없이 38파일 통합 스캔 및 래퍼 0, `lane_launch_guard_load_01`은 graceful headless shutdown과 래퍼 0이다. `lane_launch_guard_harness_candidate_05`는 전체 하네스 검증 및 래퍼 0이다. 앞선 하네스 103건 RED 및 문서 4개 복원 뒤 14건 RED는 편집용 sparse 구성에서 추적 문서가 빠진 환경 실패다. 고정 게이트의 같은 HEAD 검사에는 0건이었으며, 나머지 README·프롬프트·sprites 문서·copilot 지침을 같은 HEAD에서 materialize한 뒤 0건이 됐다. 실패 로그를 보존하고 검사 규칙은 완화하지 않았다.

게이트는 `a95615b2f`로 갱신했고 관련 45파일의 커밋 텍스트 불일치 0을 확인했다. 이전 새 기준 `3a8bf4683`과의 변경은 위 PowerShell 5파일뿐이며 게임/프로브 GDScript, 자원, FPS 및 물리 설정은 동일하다. 따라서 8레그는 계측기 수리 뒤 게임 코드의 기준으로 유지하며, 후속 각 전·후 교차쌍은 모두 새 HEAD와 같은 도구 조건을 사용한다. 이 판단으로 계측기 비용이 포함된 옛 18레그를 게임 BEFORE로 되살리지 않는다.

### 후속 교차의 레인 대기 (9월 7일 04:11 관측)

`cross_input_fixed_01`은 03:50:05 KST부터 PID 8220의 별도 숨김 셸에서 대기 중이며, 이 시점까지 측정 창이나 레그를 시작하지 않았다. 기존 S4 창 종료 03:31:04 이후 10분 반환은 이미 지났지만 다른 작업이 계속 실행됐다. 세린 임포트의 PID 52536/37716은 System.Diagnostics와 CIM 양쪽에서 생존을 확인했고 CPU 시간도 증가했다. 이후 임포트는 종료됐으나 야간 스모크가 실행 중이다. 타세션 프로세스는 종료하거나 변경하지 않았다.

야간 호스트 PID 35648의 명령은 `powershell.exe -NoProfile -ExecutionPolicy Bypass -File D:\main\bosspong\godot\tools\run_nightly_smoke.ps1 -Source snapshot`이며, `C:/Users/woduq/AppData/Local/LingpiaNightlySmoke/snapshot/godot`의 전체 `*_smoke.gd`를 한 래퍼에서 순차 실행한다. 확인한 스냅샷의 `run_smoke_tests.ps1:14`에는 최초 가드가 있고 `:101`의 테스트별 실행 직전에는 없다. `invoke_smoke_process.ps1:34`에도 마지막 가드가 없다. 그러므로 짧은 프로세스 공백을 잡아 측정을 시작하면 다음 스모크가 침입할 수 있다. 현재 드라이버는 Godot 0 및 플래그 없음이 30초 연속일 때만 재확보하며, 04:06 관제탑의 레인 반환 예정 시각을 확인 요청했다. 이 대기를 엔진 오류나 성능 실패 레그로 세지 않는다.

후속 설정은 입력 S2 30초 B1/A1/B2/A2, overflow S1 30초 4레그, 로그 S3 120초 4레그, 진입 목표 S5·S6 각 4레그, 링 OFF 정본 S1~4 각 3레그다. 각 세트는 별도 토큰 창과 10분 반환을 사용한다. 메모리 계측 설정은 새 기준·교차와 동일하게 유지하며, 최종 두 방식 비교기는 모든 스테이지의 HEAD·파일 해시·계측 설정 동일성을 요구한다. 진입 수리로 소스가 바뀌면 정본 실행 전 설정의 HEAD도 명시적으로 갱신한다.

05:25에도 입력 교차는 대기 상태다. 05:21:38.3574908부터 05:25:14.0537241까지 대기 로그 기록 간격 약 215.7초가 관측됐고, 같은 시점의 50초 대기 도구도 실제 235.9초 뒤 반환됐다. 시스템 일시 정지·부하·도구 지연 중 어느 원인인지 단정하지 않는다. 이 구간 전후 모두 외부 Godot가 있었고 측정 창/레그는 없었다. 05:12의 측정 밖 사전 확인은 C: 39,750,541,312바이트, D: 191,411,388,416바이트이며 레그별 D: 최소값의 대체 증거로 사용하지 않는다.

## F4-2 입력 모듈 이관: 새 계측기에서 교차 2쌍

`cross_input_fixed_01` 창은 **05:34:21.8067332 → 05:39:09.7725048 KST**다. Godot 0 확인, 토큰 확보 직후 companion 0, 종료 Godot 0 및 플래그 삭제를 기록했다. 다음 확보는 05:49:09.7725048 이후다. 03:50부터의 긴 대기는 이 창의 게임 실행 시간에 포함하지 않는다.

소스 `a95615b2f`, S2 30초, B1/A1/B2/A2, LOG+SAMPLES+RING 및 메모리 계측 동일 조건이다. display 부트 캐시는 ON이며 시작/끝 모두 boot_queries=1, periodic_queries=0이다. overflow와 logger 수리는 네 레그 모두 역옵션 1로 고정하고 입력 이관만 B=1/A=0으로 교차했다. B는 측정 직전 네 입력 객체가 모두 미생성, A는 모두 준비됨을 확인했다. 네 레그의 래퍼/엔진 exit=0, serious=0, companion 관측 0, BelowNormal, D: 표본 및 경계 검사가 유효했다. 링의 정본 허용 문제는 그대로 남는다.

| S2 레그 | 최초 입력 total ms | 최초 controller lookup ms | 최초 dispatch ms | 입력 전체 최대 ms | wall 최대 ms | 더블링/유효 창 |
|---|---:|---:|---:|---:|---:|---:|
| B1 | 232.764 | 106.503 | 126.238 | 232.764 | 259.232 | 1/14 (7.14%) |
| A1 | 0.963 | 0.005 | 0.946 | 0.963 | 21.834 | 0/14 (0%) |
| B2 | 180.105 | 73.795 | 106.293 | 180.105 | 204.234 | 1/14 (7.14%) |
| A2 | 0.897 | 0.005 | 0.881 | 1.075 | 46.649 | 2/14 (14.29%) |

두 B의 최초 입력은 frame 0이며 8 physics tick이 뒤따랐다. A 두 레그에서 첫 입력의 객체 조회 및 내부 dispatch 비용이 함께 줄었다. 생산 부트 경로의 네 모듈 이관(`2b80bdbd5` 및 완전한 역옵션 `35b3c744b`)과 기능 스모크 `input_fixture_smoke_01`의 PASS=1/FAIL=0, 역옵션 `input_fixture_reverse_01`의 네 `first-input module must exist behind the boot gate` 단언 RED가 같은 원인을 지목한다. 이로써 **첫 입력 모듈 생성 비용의 부트 이관은 두 교차쌍에서 검증**됐다. authoritative RNG와 주인의 스테이지·캐릭터 선택 보존은 기존 생산 경로 기능 검증과 연결하며 프리웜을 첫 사용으로 미루지 않았다.

전체 게임 프레임 개선으로 확대하지 않는다. A2의 25.899초/26.114초/26.138초 더블링 3프레임에는 effects 물리, logger gap, post-pillar HUD가 각각 최대 하위 라벨이었다. 입력 정지는 사라졌어도 A2의 창 비율은 B2보다 높다. 서브 대기에서 하네스가 보낸 키 pulse 수는 74/39/198/98이고 입력을 포함한 프레임 수는 그 두 배인 148/78/396/196이었다. 후반 랠리 길이와 서브 대기 시간이 달라 전체 평균/p95의 표본 수도 같지 않으므로, 입력 이관 주장의 핵심은 같은 최초 입력 frame 0의 두 교차쌍이다. 게임 이벤트 전체가 결정적으로 같다는 주장은 하지 않는다.

전량 더블링 표는 `cross_input_fixed_01_all_doubling_frames.csv`의 7행이며, 프레임·틱·이벤트 헤더 수, 앞뒤 경계, 이벤트 덮어쓰기 0 및 미연결 0을 확인했다. `cross_input_fixed_01_paired_components.json`에는 최초/최대/p95/평균의 전후 값을 모두 보존했다. A2 logger p95는 14.753ms였고 display p95는 0.082ms여서, 남은 주기 비용은 부트 캐시 전의 display 조회 비용과 구분한다. 메모리 표본 쿼리 최대는 네 레그 모두 290ms 미만이었고, PageReads는 시스템 관측으로만 기록한다.

| S2 레그 | D: 시작 GB | 종료 GB | 관측 최소 GB | 표본 수 | 5GB 미만 |
|---|---:|---:|---:|---:|---|
| B1 | 217.903661056 | 244.032995328 | 217.884524544 | 91 | 없음 |
| A1 | 244.064452608 | 244.012941312 | 244.012548096 | 55 | 없음 |
| B2 | 244.044922880 | 243.994198016 | 243.994066944 | 56 | 없음 |
| A2 | 244.025393152 | 243.972833280 | 243.970211840 | 56 | 없음 |

B1의 저장 공간 증가 원인은 특정하지 않았고 외부 활동이 전혀 없었다는 증거로 쓰지 않는다. 부트 playable 시간은 64,619.042/25,285.987/26,556.749/25,863.368ms다. B1에는 부트 `stage1_pillar_ui_renderer` first-fetch 755.8ms 경고가 있었으며, 이 부트 값은 사용자 F5 로딩 수용 결과가 아니다.

### 오류 집계와 종료 경고는 별도

입력 네 레그 모두 `ObjectDB instances leaked at exit` 경고 1건이 있다. 고정 계측기 새 기준 8레그를 다시 읽어도 모두 같은 경고 1건이 있었다. `Test-GodotSeriousErrorLine`은 SCRIPT ERROR/ERROR/FATAL을 집계하고 이 WARNING을 포함하지 않으므로 **serious=0은 누수 경고 0을 뜻하지 않는다**. 누수의 구체적 객체 주인은 이 자료만으로 확정하지 않으며 해소됐다고 닫지 않는다. 공통 경고인 `smasher_void_phantom_writhe` preset 부재, `baekrin_mount_skill_pillar_renderer` 및 `active_item_hud_interaction` 모듈 키 부재도 기록한다. 입력 수리의 전후 성능 실증, 표준 래퍼 오류 집계, 미해소 종료 경고를 분리한다.

## 관제탑 착지 및 03:00 나이틀리 예약 규칙

관제탑은 레인 재검사 후보를 `b64c5eab9fddcc81e53cfb43f52851f92c604e14`에 착지했다. 원본 후보 `a95615b2f`에 더해 자식 실행기의 차단 사유를 `<ExitCodePath>.reason.txt`로 보존하고 검증기가 그 파일을 우선 읽어 Windows PowerShell stderr 조각화에 의존하지 않도록 조정했다. 후속 착지에서 이 조정을 원본 후보로 덮어쓰지 않는다. 이 통보 당시 성능 게이트는 `a95615b2f`를 유지했고 다른 런타임이 포함된 본 트리 HEAD로 교체하지 않았다. 이후 진입 수리와 정본은 아래에 명시한 별도 후보 `b4b0cf4ff`를 사용했다.

새 규칙은 03:00부터 당일 나이틀리 종료까지 측정 창을 열지 않는 것이다. `LAST_RESULT.txt`와 `nightly_smoke_20260907_030002.log`의 일치하는 최종 요약, 파일 종료 기록 **05:33:50.4166385 KST**를 확인했다. 나이틀리 결과는 FAIL이지만 종료된 사실과 합격 여부를 구분한다. 입력 창 시작 **05:34:21.8067332**는 이 종료 기록 뒤다. 해당 로그 해시와 원본 요약, 비교 결과는 `nightly_end_evidence_20260907.json`에 보존했다.

외부 실행기 `nightly_measurement_gate.ps1`은 활성 나이틀리 호스트를 막으며, 03:00 이후에는 당일 완료 요약과 실제 로그의 일치하는 종료 줄을 요구한다. `manage_stage_lane.ps1`은 토큰 생성 직전에 이 조건을 다시 확인하고 `<tag>_nightly_gate.json`을 남긴다. 이후 새 실행기들은 대기 루프에서도 확인한다. 이미 대기 중이던 overflow 실행기도 새 `manage_stage_lane.ps1`을 확보 시점에 읽으므로 같은 차단을 받는다. `nightly_gate_verification_01.log`는 03:00 이전, 이후 기록 없음, INCOMPLETE, PASS, FAIL, 종료 줄 없음, 오래된 기록, 활성 호스트의 8경우를 확인해 exit 0이었다. 나이틀리 예약 구간의 차단은 성능 레그가 아니라 실행 전 정책 검사다.

## F4-2 수호령 overflow 준비 이관: 새 계측기에서 교차 2쌍

`cross_overflow_fixed_01` 창은 **05:49:45.7094742 → 05:54:07.7441000 KST**다. 앞 창 종료 뒤 10분 반환, 당일 나이틀리 종료 기록, Godot 0 및 토큰 확보 직후 companion 0을 확인했다. 종료 Godot 0에서 플래그를 삭제했으며 다음 확보는 06:04:07.7441000 이후다. 소스 `a95615b2f`, S1 30초 B1/A1/B2/A2에서 입력 수리 ON, logger 역옵션 1, display 부트 캐시 ON을 고정하고 overflow 역옵션만 교차했다. 네 레그 모두 래퍼/엔진 exit=0, serious=0, companion 관측 0, BelowNormal, 입력 캐시 준비 및 D: 표본 검사가 유효했다. display는 시작/끝 모두 boot_queries=1, periodic_queries=0이다.

| S1 레그 | overflow 최대 ms | p95 ms | 평균 ms | wall 최대 ms | 더블링/유효 창 |
|---|---:|---:|---:|---:|---:|
| B1 | 13.371 | 0.021 | 0.135075 | 32.318 | 1/14 (7.14%) |
| A1 | 0.006 | 0.002 | 0.001021 | 18.708 | 0/14 (0%) |
| B2 | 0.367 | 0.002 | 0.004027 | 21.789 | 0/14 (0%) |
| A2 | 0.005 | 0.001 | 0.000964 | 16.865 | 0/14 (0%) |

`process.intro.parallel_prewarm.overflow` 비용은 두 쌍 모두 감소했다. 다만 **13ms급 피크는 B1 한 레그에서만 재현**됐고 B2는 0.367ms였으므로, 큰 끊김 제거를 두 콜드 교차쌍에서 재현했다고 쓰지 않는다. B1의 유일한 더블링 프레임은 1.531443초/frame 109이며 overflow 13.371ms, wall 32.318ms, physics 2tick이었다. A 두 레그에서는 준비가 끝난 뒤의 작은 확인 비용만 남았다. 초기 실행과 재실행 간 비용 차이의 GPU/OS 캐시 원인은 별도 제어 실험 없이 확정하지 않는다.

기능 증거는 후보 `af066a32d`의 생산 부트 경로와 연결한다. `overflow_entry_smoke_01`은 실제 host=1, icons=32/32, PASS=1/FAIL=0 및 최종 ok를 확인했다. `overflow_entry_reverse_01`은 `production entry must finish overflow art before the playable/intro consumer`에서 exit 1의 RED다. 실제 호스트 생성 및 매 자산 준비 호출 전후의 authoritative RNG 다음 값이 정확히 같은지 검사한 기능 검증을 유지하며, 첫 사용으로 준비를 미루지 않았다. 이 자료는 부트 이관과 해당 주인 비용 감소의 증거이며 정본 수용이나 보상 카드 (b)의 수용 자료는 아니다.

전량 표 `cross_overflow_fixed_01_all_doubling_frames.csv`는 1행이다. 네 레그 모두 프레임·틱·이벤트 전량 및 시작/끝 경계를 확인했고 이벤트 덮어쓰기와 미연결은 0이다. 최초 30초 wall≥250ms 프레임은 네 레그 모두 0이지만 부트나 다른 스테이지의 정지 0으로 확대하지 않는다. 서브 pulse 수는 11/64/50/9이며 게임 이벤트 전량이 같지는 않다.

| S1 레그 | D: 시작 GB | 종료 GB | 관측 최소 GB | 표본 수 | 5GB 미만 |
|---|---:|---:|---:|---:|---|
| B1 | 300.209799168 | 304.608444416 | 300.209799168 | 65 | 없음 |
| A1 | 304.640163840 | 304.589176832 | 304.589176832 | 54 | 없음 |
| B2 | 304.620896256 | 304.569909248 | 304.569909248 | 53 | 없음 |
| A2 | 304.601366528 | 304.549724160 | 304.549724160 | 54 | 없음 |

입력 교차 종료 이후와 B1 중 D: 여유 공간이 증가했으나 원인은 특정하지 않았다. 부트 playable 시간은 37,662.610/25,203.854/24,022.445/25,381.948ms다. 네 레그 모두 기존 ObjectDB 종료 경고와 preset/모듈 키 경고가 있으며 S1은 `floor1_identity rejected: authoritative map_seed is missing` 경고도 기록됐다. serious=0과 경고 해소를 구분한다.

## F4-2 로그 조회 재사용: 새 계측기에서 교차 2쌍

`cross_logger_fixed_01` 창은 **06:04:40.3395853 → 06:14:57.0802769 KST**다. 10분 반환 및 당일 나이틀리 종료, Godot 0, 토큰 확보 직후 companion 0을 확인했다. 종료 Godot 0에서 플래그를 삭제했고 다음 확보는 06:24:57.0802769 이후다. 소스 `a95615b2f`, S3 120초 B1/A1/B2/A2에서 입력·overflow·display 부트 캐시 ON을 고정하고 logger 역옵션만 교차했다. LOG+SAMPLES+RING, detail OFF, 메모리 계측 및 엔진 설정은 동일하다. 네 레그 모두 래퍼/엔진 exit=0, serious=0, companion 관측 0, BelowNormal, 입력 캐시 및 D: 표본 검사가 유효했다. display의 boot_queries=1, periodic_queries=0도 네 레그 시작/끝에서 유지됐다.

| S3 레그 | logger p95 ms | 최대 ms | 평균 ms | nodes p95 ms | display p95 ms | wall 최대 ms | 더블링/유효 창 |
|---|---:|---:|---:|---:|---:|---:|---:|
| B1 | 8.741 | 9.028 | 7.522305 | 4.118 | 0.054 | 22.383 | 0/59 |
| A1 | 7.264 | 7.885 | 6.005119 | 2.693 | 0.032 | 17.492 | 0/59 |
| B2 | 9.345 | 13.910 | 7.789847 | 4.339 | 0.066 | 26.256 | 0/59 |
| A2 | 7.270 | 7.786 | 5.817203 | 2.538 | 0.038 | 20.542 | 0/59 |

각 레그의 logger flush 표본은 59개다. 같은 flush 안의 조회 재사용과 Script별 callback 선언 캐시를 적용한 후보 `bf9be62c6`는 두 쌍에서 logger 전체 및 Node 조사 p95·최대·평균을 줄였다. 기능 증거 `logger_reuse_smoke_01`은 출력 동일성 및 다음 flush의 새 관측을 확인하고, `logger_reuse_reverse_01`은 재사용을 제거해 RED가 된다. **검증된 효과는 2초 주기 로그 처리 비용의 감소**다. 전후 네 레그 모두 더블링 창과 프레임이 0이어서 이 실험으로 더블링 비율 개선까지 주장하지 않는다. 게임 이벤트 전량은 같지 않으며 링의 정본 허용 판정도 별개다.

네 레그 각각 8,643프레임의 앞뒤 경계와 프레임·틱·이벤트 헤더 수를 검사했다. 이벤트 덮어쓰기 및 미연결 0, 측정 중 wall≥250ms 0이며 전량 더블링 CSV는 헤더만 있는 0행이다. 이 120초 관측을 부트나 전체 게임의 정지 0으로 확대하지 않는다. B1의 메모리 CIM 쿼리 최대는 5,146.682ms였고 A1/B2/A2는 290.209/289.795/291.158ms다. 해당 쿼리 지연은 외부 관측기의 표본 공백이며 게임 프레임 정지 또는 게임의 page fault 원인으로 단정하지 않는다.

| S3 레그 | D: 시작 GB | 종료 GB | 관측 최소 GB | 표본 수 | 5GB 미만 |
|---|---:|---:|---:|---:|---|
| B1 | 304.580263936 | 304.431104000 | 304.431104000 | 132 | 없음 |
| A1 | 304.557195264 | 304.406462464 | 304.405938176 | 136 | 없음 |
| B2 | 304.534126592 | 304.384966656 | 304.384966656 | 136 | 없음 |
| A2 | 304.511320064 | 304.361373696 | 304.361373696 | 135 | 없음 |

각 레그에는 기존 ObjectDB 종료 누수, `smasher_void_phantom_writhe` preset 및 `active_item_hud_interaction` 키 경고가 남는다. 엔진 로그와 stdout의 동일 메시지를 중복 오류 건수로 세지 않는다. `cross_logger_fixed_01_summary.json`, `_subowners.json`, `_paired_components.json` 및 `_all_doubling_frames.csv`에 근거를 보존한다.

## F4-4 4→5 진입: 첫 overlay의 gauge orb 비용 재현

`entry_fixed_s5_01` 창은 **06:25:29.7575360 → 06:28:40.3701524 KST**다. Godot 0, 나이틀리 종료, 10분 반환 및 토큰 확보 직후 companion 0을 확인했다. 네 레그 모두 래퍼/엔진 exit=0, serious=0, companion 관측 0, BelowNormal, D: 기록 및 입력 캐시 검사가 유효하다. 종료 Godot 0에서 플래그를 삭제했으며 다음 확보는 06:38:40.3701524 이후다. 소스 `a95615b2f`에서 입력·overflow·logger·display 수리는 모두 ON이다. 진입 진단은 **LOG+DETAIL+SAMPLES+RING**이며 앞 전투 교차의 DETAIL OFF와 구분한다.

`transition`은 생산 `begin_tower_boss_transition` 호출부터 전환 로딩 및 인트로를 지나 playable이 될 때까지다. `entry`는 그 이후 첫 5초다. 따라서 transition의 비용을 모두 숨겨진 로딩 비용이라고 부르지 않는다. 연속 링을 유지하고 두 TSV 기록은 관측 종료 이후로 미뤘다. 표의 main draw는 프레임의 `draw_usec`이며 별도 Node2D의 pillar overlay 전체를 포함하는 총 화면 비용이라고 해석하지 않는다. 부분 경계 프레임의 집계는 그대로 보존하고 틱은 시간 경계 안의 종료 시각으로 분류했다.

| 레그 | 전환+인트로 s | 첫 overlay UI 합계 ms | 그 중 gauge 합계 / 호출 최대 ms | 첫 5초 UI 최대 ms | 첫 5초 main draw 최대 ms | 첫 5초 physics 프레임 최대 ms |
|---|---:|---:|---:|---:|---:|---:|
| 1 | 9.271853 | 12.324 | 9.835 / 9.757 | 0.825 | 7.234 | 5.381 |
| 2 | 8.758801 | 12.522 | 9.927 / 9.837 | 0.713 | 8.307 | 5.975 |
| 3 | 8.752976 | 12.503 | 9.997 / 9.913 | 0.701 | 5.779 | 4.707 |
| 4 | 8.742389 | 12.340 | 9.820 / 9.733 | 0.777 | 7.766 | 6.093 |

첫 overlay 피크는 transition 기준 frame 346/322/323/322, 시각 5.281880/4.768868/4.763052/4.752512초다. 같은 프레임의 UI 호출은 두 번이며 첫 호출이 지배한다. 레그 1은 `draw.pillar_overlay.hud` 12.176ms, UI 최대 호출 11.646ms, gauge 최대 호출 9.757ms였다. main draw 6.616ms만 읽으면 별도 overlay 비용을 놓친다. `stage1.pillar.gold_hud`도 이 프레임에 5.665ms(최대 호출 5.337ms)가 있지만 UI 내부 gauge와는 별도 주인이다.

프레임·틱·이벤트 전량 수, 시작/끝 경계, 덮어쓰기 0 및 이벤트 연결을 확인했다. 첫 5초 안에서 동일 프레임에 두 개 이상 틱 종료 시각이 있는 경우는 네 레그 모두 없었다. 전환 최초 경계 frame 0의 catch-up은 별도로 보존하며 이를 전투 진입의 catch-up과 혼동하지 않는다. 산출물은 `entry_fixed_s5_01_frames.csv`, `_ticks.csv`, `_entry_analysis.json`, `_entry_compact.json`이다. 760×750 Vulkan `entry_5sec.png` 네 장이 생성됐으며 레그 1을 직접 열어 S5 홍련 화면과 동반 수호령의 렌더를 확인했다. 이는 새 수리의 픽셀 동일성 검증이 아니다.

| 레그 | D: 시작 GB | 종료 GB | 관측 최소 GB | 표본 수 | 5GB 미만 |
|---|---:|---:|---:|---:|---|
| 1 | 304.487071744 | 304.447356928 | 304.447356928 | 49 | 없음 |
| 2 | 304.467017728 | 304.428089344 | 304.427171840 | 39 | 없음 |
| 3 | 304.447356928 | 304.408559616 | 304.408559616 | 39 | 없음 |
| 4 | 304.427827200 | 304.388898816 | 304.388898816 | 39 | 없음 |

네 레그 모두 display boot_queries=1/periodic_queries=0이다. ObjectDB 종료 경고, 미등록 preset 및 `baekrin_mount_skill_pillar_renderer` 키 경고는 남는다. 레그 1 부트에는 pillar UI 모듈 first-fetch 75.1ms 경고도 있었다. 실제 화면 여백을 반영한 반경과 기본 프리웜 반경의 캐시 키 불일치를 후속 생산 경로 검증으로 확인했다. 결과 동일성·역검증·교차 실증은 아래 실제 반경 수리 절에 기록했다.

## F4-4 5→6 진입 및 옛 catch-up 기록의 정정

`entry_fixed_s6_01` 창은 **06:58:10.1169626 → 07:01:08.6189051 KST**다. 토큰 확보 전후 Godot/companion 0, 종료 Godot 0 및 플래그 삭제, 다음 확보 07:11:08.6189051 이후를 기록했다. 직전 대기 로그에는 06:35:15.9646724 → 06:57:38.9606195의 **1,342.996초 공백**이 있었다. 이 구간에는 측정 창이 없었다. 재개 후 30초 연속 Godot 0 및 나이틀리 종료 조건을 새로 확인했다.

후속 Windows 이벤트 확인으로 이 공백의 원인을 특정했다. Power-Troubleshooter 이벤트 1(RecordId 52798)은 **06:35:12.6745599 절전 → 06:57:32.9622546 복귀**, 해제 원본 Power Button을 기록했고 Kernel-Power 이벤트 42의 절전 이유는 System Idle이다. 원본 XML 및 메시지는 `sleep_resume_evidence_20260907_0635.json`에 보존했다. 이후 링 OFF 정본 네 세트 동안만 전용 숨김 셸 PID 23912가 `SetThreadExecutionState(ES_CONTINUOUS | ES_SYSTEM_REQUIRED)`를 요청한다. API 성공과 `measurement_awake_01.json`의 held 상태를 확인했다. `powercfg /requests` 조회는 관리자 권한 부족으로 실패했으므로 조회 검증 성공으로 쓰지 않는다. 전원 정책을 저장 변경하지 않는 프로세스 수명 요청이며 마지막 정본 창 종료 또는 명시적 stop 파일에서 해제한다. 이 요청은 네 정본 세트에 공통으로 적용하며 이전 교차 레그에 소급하지 않는다.

소스 `a95615b2f`, 네 레그 모두 수리 ON 및 LOG+DETAIL+SAMPLES+RING, 메모리 계측 동일 조건이다. 네 레그 모두 래퍼/엔진 exit=0, serious=0, companion 관측 0, BelowNormal, 입력 캐시 및 D: 기록이 유효하다. 프레임·틱·이벤트 경계와 전량을 확인했다.

| 레그 | 전환+인트로 s | 진입 첫 tick ms | 첫 5초 tick 최대 ms | 첫 5초 main draw 최대 ms | 첫 5초 UI 최대 ms | 첫 5초 catch-up 프레임 |
|---|---:|---:|---:|---:|---:|---|
| 1 | 8.519278 | 3.496 | 6.820 | 11.135 | 5.997 | 없음 |
| 2 | 8.303465 | 3.310 | 6.679 | 8.015 | 0.872 | 없음 |
| 3 | 8.314841 | 3.784 | 6.217 | 7.461 | 0.954 | 없음 |
| 4 | 8.309211 | 3.873 | 4.651 | 5.699 | 0.697 | 없음 |

현재 네 레그에서는 옛 8.283ms tick 및 연속 catch-up이 재현되지 않았다. 새 계측기와 연속 링을 쓴 자료이므로, 이 수치를 옛 초과 레그에 덮어쓰거나 특정 게임 수리의 두 교차쌍으로 세지 않는다. 레그 1의 4.678681초/frame 937에는 UI 5.997ms 중 **combo 5.243ms**가 관측됐다. gauge 0.234ms와는 다른 주인이다. 이 한 프레임만으로 글리프 생성·GC·OS 선점을 원인으로 확정하지 않는다.

| 레그 | D: 시작 GB | 종료 GB | 관측 최소 GB | 표본 수 | 5GB 미만 |
|---|---:|---:|---:|---:|---|
| 1 | 304.391651328 | 304.353771520 | 304.352854016 | 39 | 없음 |
| 2 | 304.373039104 | 304.335814656 | 304.335814656 | 38 | 없음 |
| 3 | 304.354689024 | 304.317333504 | 304.317333504 | 38 | 없음 |
| 4 | 304.336207872 | 304.298983424 | 304.297410560 | 39 | 없음 |

옛 원본 `stutter_f_probe_battle_17092_20260906072325015/frames.tsv`를 frame 218부터 다시 읽었다. 수정3의 "frame 227부터 2tick"은 시작을 너무 늦게 잡았다. **frame 225에 이미 tick 249/250, 4.484/5.289ms의 2tick**이 있었다. 직전 frame 224의 단일 tick 248은 6.815ms, 그 프레임의 flow_update는 6.021ms이며 lingpet 1.535/player 1.316/ball 1.139ms다. frame 226은 단일 tick 251(6.941ms), frame 227~231은 다시 2tick, frame 232에서 1tick이다. 기존 최대 tick 256(8.283ms)은 이 시퀀스의 중간이다.

옛 TSV에는 **`[tick_components]` 절 자체가 없다**. 따라서 최초 tick 249의 내부 주인별 비용은 복원할 수 없으며 frame 225의 두 tick 합계를 한 tick에 배당하지 않는다. `legacy_stage6_first_catchup_tick.json`은 원본의 시간순 tick/프레임 및 하위 프레임 합계를 보존하고 이 결측을 표시한다. 새 네 레그에는 틱별 하위 라벨이 있지만 해당 사건은 미재현이므로, 옛 최초 tick 내부 주인과 누적 지연의 단일 원인은 **미확정**으로 남긴다.

## F4-4 실제 반경 캐시 수리와 두 교차쌍

후보 **`b4b0cf4ff973b8ec102b4ea619e3e7adaba3043d`**는 S5 로딩의 기본 반경 프리웜 뒤에 실제 viewport 레이아웃 반경을 준비한다. `pillar_hud_live_cache_prewarm.gd`가 기존 battle/UI 레이아웃 주인을 사용하고, 원래 status orb의 세 단계 준비를 완료한 뒤 첫 overlay에 넘긴다. 텍스처 생성·그리기 알고리즘, FPS, 물리 tick 및 gameplay 상태는 바꾸지 않는다. 이 수리는 S5 로딩 경로에 한정되며 다른 스테이지의 resize 준비를 전부 해결한다는 주장은 하지 않는다.

`live_pillar_old_route_red_01`은 수리 전 실제 S5 로딩 dispatch와 공유 pillar/orb 주인을 호출해 **반경 47.96의 첫 조회가 새 텍스처를 생성**한다는 단언에서 래퍼 1의 RED였다. 새 수리의 `live_pillar_positive_01` 및 `live_pillar_regression_01`은 3단계 로딩 뒤 추가 생성 없음, 원본과 RGBA 픽셀 바이트 완전 동일, authoritative RNG 다음 값 완전 동일, stage/character와 gauge 표시 상태 불변을 확인했다. 후자는 기존 status orb 단계 및 전체 부트 프리웜 스모크를 포함해 PASS=3/FAIL=0, 래퍼 0이다. `live_pillar_reverse_01`은 이관만 끄면 같은 추가 생성 단언에서 래퍼 1로 RED가 된다. `live_pillar_warning_all_01`은 **40파일 단일 통합 경고 래퍼 0**, `live_pillar_load_01`은 graceful headless shutdown 및 래퍼 0이다. diff check도 0이다.

게이트를 후보와 같은 HEAD로 맞췄고 관련 **49파일 커밋 텍스트 불일치 0**을 확인했다. `cross_pillar_entry_s5_01` 창 **07:11:40.2455104 → 07:14:37.0088914 KST**, 종료 Godot 0/플래그 삭제, 다음 확보 07:24:37.0088914 이후다. 네 레그는 같은 소스와 LOG+DETAIL+SAMPLES+RING이며 실제 반경 이관만 B=역옵션 1/A=0으로 교차했다. 다른 수리/프로브 역옵션은 전부 0이다. 래퍼/엔진 exit=0, serious=0, companion 관측 0, BelowNormal, 입력 및 D: 검사가 네 레그 모두 유효하다.

| 레그 | 첫 overlay gauge 호출 최대 ms | 같은 프레임 UI 합계 ms | 첫 5초 main draw 최대 ms | 첫 5초 physics tick 최대 ms |
|---|---:|---:|---:|---:|
| B1 | 10.586 | 13.245 | 12.042 | 6.425 |
| A1 | 2.735 | 5.158 | 8.994 | 6.440 |
| B2 | 10.178 | 12.824 | 10.413 | 5.771 |
| A2 | 2.718 | 5.151 | 6.726 | 5.017 |

**첫 overlay의 gauge 콜드 생성 비용 이관은 두 교차쌍에서 확인**됐다. 2.7ms의 호출 잔여와 UI의 다른 하위 비용은 남는다. B1 진입 마지막 구간에는 main draw 12.042ms와 catch-up frame 954가 있으므로 수리 전 초과를 삭제하지 않는다. 또한 이 실험은 수정3의 **playable 이후** frame 341 UI 6.921ms 사건과 시점이 다르다. 옛 사건의 하위 주인이 같은 gauge였다는 증거가 없으므로 그 사건 자체를 수리 완료로 닫지 않는다.

| 레그 | D: 시작 GB | 종료 GB | 관측 최소 GB | 표본 수 | 5GB 미만 |
|---|---:|---:|---:|---:|---|
| B1 | 304.298065920 | 304.259006464 | 304.258088960 | 40 | 없음 |
| A1 | 304.278274048 | 304.239345664 | 304.237772800 | 40 | 없음 |
| B2 | 304.258613248 | 304.219684864 | 304.218505216 | 40 | 없음 |
| A2 | 304.238952448 | 304.200155136 | 304.198582272 | 36 | 없음 |

`cross_pillar_entry_s5_01_paired_components.json`에 플래그 동일성 및 쌍별 값을 보존했다. 프레임/틱 CSV, 연속 링 및 760×750 Vulkan 캡처 네 장도 보존했다. 네 캡처를 직접 열어 기존 S5 프레임/오브/캐릭터 렌더를 확인했다. B1/A1/B2는 관측 끝에 득점판이 열렸고 A2는 전투 화면이어서 **전체 화면 픽셀 일치의 근거로 쓰지 않는다**. 정확한 픽셀 동일성 증거는 위 기능 검증의 동일 반경·색상 텍스처 바이트 비교다. ObjectDB/preset/모듈 키 경고 해소도 별도다.

## F4-3 링 OFF 정본: 두 방식의 수치 비교

고정 소스는 **`b4b0cf4ff973b8ec102b4ea619e3e7adaba3043d`**다. LOG+SAMPLES ON, DETAIL/RING OFF, 메모리 계측 ON, 760×750 Vulkan Mobile, 72 FPS/physics, 새 단독 프로세스, BelowNormal, 기본 Smasher 반복 서브의 120초 레그다. 실제 반경 이관을 포함한 모든 수리 역옵션은 0이다. 시스템 자동 절전 방지 요청도 이 정본 네 세트의 공통 환경으로 유지한다. `read_f4_canonical_profile.py`는 실제 측정 플래그, 창 크기, 프로브 모드, 입력 캐시, display 부트 1회/주기 0회 및 우선순위 게이트를 확인한다.

표의 분모는 CanonicalBegin/End 사이에 출력된 playfield n≥100의 유효 2초 창이다. 미기록/부분 창을 추가해 177을 맞추지 않는다. `battle.json.samples`는 마지막 로그 구간만 남을 수 있으므로 그 최대값을 120초 전체의 최대라고 쓰지 않는다. 링 OFF에는 전량 프레임/틱 귀속 증거가 없으며 **더블링 창 0을 모든 구간의 정지 0으로 확대하지 않는다**.

| 스테이지 | 레그 1 | 레그 2 | 레그 3 | 실제 합산 | (가) 모든 레그 <15% | (나) 177창 합산 <15%, 각 ≤25% |
|---|---:|---:|---:|---:|---|---|
| S1 | 0/59 (0%) | 0/59 (0%) | 0/59 (0%) | 0/177 (0%) | 수치 조건 충족 | 수치 조건 충족 |
| S2 | 0/59 (0%) | 0/59 (0%) | 0/59 (0%) | 0/177 (0%) | 수치 조건 충족 | 수치 조건 충족 |
| S3 | 0/59 (0%) | 0/59 (0%) | 0/59 (0%) | 0/177 (0%) | 수치 조건 충족 | 수치 조건 충족 |
| S4 | 1/59 (1.6949%) | 1/58 (1.7241%) | 0/59 (0%) | 2/176 (1.1364%) | 수치 조건 충족 | **177창 미충족** |

이 표는 관제탑이 수용 방식을 선택할 비교 자료다. 어느 방식에도 최종 수용 선언을 부여하지 않는다. 무효 레그는 표에 넣지 않는다. S4/2는 정상 종료한 유효 레그이지만 기록된 59개 Samples 창 중 하나가 n=63이어서 기존 n≥100 분모에서 제외됐다. 이를 환경 무효로 버리거나 대체 레그로 교환하지 않는다. 네 세트의 HEAD, 관련 49파일 해시 및 계측 설정 동일성은 `f4_3_acceptance_comparison.json` 생성 시 함께 대조했다.

### 정본 창 및 환경

S1 `canonical_fixed_s1_01`: **07:25:09.8443242 → 07:33:15.6324110 KST**, 시작 companion 0 및 토큰, 종료 Godot 0 및 플래그 삭제, 다음 확보 07:43:15.6324110 이후다. 세 레그 모두 래퍼/엔진 exit=0, serious=0, companion 관측 0 및 유효 환경이다. 엔진 시작 직후 AboveNormal 관측은 부트의 우선순위 대기 게이트를 풀기 전에 BelowNormal로 고쳤으며, 이후 이탈은 없었다. 세 레그의 입력 캐시는 모두 준비됐고 실제 플래그는 LOG/SAMPLES 두 개뿐이다.

| S1 레그 | D: 시작 GB | 종료 GB | 관측 최소 GB | 표본 수 | 5GB 미만 |
|---|---:|---:|---:|---:|---|
| 1 | 304.201859072 | 304.179445760 | 304.064364544 | 136 | 없음 |
| 2 | 304.179445760 | 304.089923584 | 304.065675264 | 143 | 없음 |
| 3 | 304.089923584 | 304.135274496 | 304.035790848 | 148 | 없음 |

세 레그 모두 ObjectDB 종료 누수, 미등록 preset, baekrin/active-item 모듈 키, S1 map_seed 경고가 있었다. serious=0과 경고 해소를 구분한다. 근거는 `canonical_fixed_s1_01_summary.json`, `_profile.json`, 각 원본 run/battle JSON 및 로그다.

S2 `canonical_fixed_s2_01`: **07:43:48.9518646 → 07:51:48.0321728 KST**, 시작 companion 0 및 토큰, 종료 Godot 0 및 플래그 삭제, 다음 확보 08:01:48.0321728 이후다. 세 레그 모두 래퍼/엔진 exit=0, serious=0, companion 관측 0, BelowNormal 게이트 이후 우선순위 이탈 0 및 유효 환경이다. 입력 캐시 4개, 실제 LOG/SAMPLES 플래그, display 부트 1회/주기 0회를 모두 확인했다.

| S2 레그 | D: 시작 GB | 종료 GB | 관측 최소 GB | 표본 수 | 5GB 미만 |
|---|---:|---:|---:|---:|---|
| 1 | 304.130949120 | 304.111681536 | 303.996469248 | 145 | 없음 |
| 2 | 304.111681536 | 304.089661440 | 304.089661440 | 141 | 없음 |
| 3 | 304.089661440 | 304.067641344 | 304.067641344 | 135 | 없음 |

세 레그 모두 ObjectDB/preset/baekrin/active-item 키 경고가 있다. 레그 1의 부트에는 stage1 pillar UI 80.9ms 및 Dalji skill HUD 61.6ms first-fetch 경고도 있다. 외부 메모리 CIM 쿼리 최대는 5,155.574/289.005/287.850ms이며 첫 레그의 긴 조회를 Godot 프레임 정지나 특정 페이지 폴트로 귀속하지 않는다. 근거는 `canonical_fixed_s2_01_summary.json`, `_profile.json` 및 원본 run/battle/log다.

S3 `canonical_fixed_s3_01`: **08:08:32.9725858 → 08:16:09.7775131 KST**, 시작 companion 0 및 토큰, 종료 Godot 0 및 플래그 삭제, 다음 확보 08:26:09.7775131 이후다. 세 레그 모두 래퍼/엔진 exit=0, serious=0, companion 관측 0, BelowNormal 게이트 이후 우선순위 이탈 0 및 유효 환경이다. 입력 캐시 4개, 실제 LOG/SAMPLES 플래그, display 부트 1회/주기 0회도 모두 확인했다.

| S3 레그 | D: 시작 GB | 종료 GB | 관측 최소 GB | 표본 수 | 5GB 미만 |
|---|---:|---:|---:|---:|---|
| 1 | 304.064364544 | 304.041033728 | 304.041033728 | 134 | 없음 |
| 2 | 304.041033728 | 304.017965056 | 304.017965056 | 134 | 없음 |
| 3 | 304.017965056 | 303.994634240 | 303.991095296 | 133 | 없음 |

세 레그 모두 ObjectDB/preset/active-item 키 경고가 있다. 외부 메모리 CIM 쿼리 최대는 5,297.014/289.609/292.026ms다. 긴 외부 조회의 관측 공백은 동일하게 별도 기록한다. 근거는 `canonical_fixed_s3_01_summary.json`, `_profile.json` 및 원본 run/battle/log다.

S4 `canonical_fixed_s4_01`: **08:26:44.8393342 → 08:34:21.5138434 KST**, 시작 companion 0 및 토큰, 종료 Godot 0 및 플래그 삭제다. 다음 확보 가능 시각은 08:44:21.5138434 이후지만 이 대기열의 측정은 종료했다. 세 레그 모두 래퍼/엔진 exit=0, serious=0, companion 관측 0, BelowNormal 게이트 이후 우선순위 이탈 0 및 유효 환경이다. 입력 캐시 4개, 실제 LOG/SAMPLES 플래그, display 부트 1회/주기 0회도 모두 확인했다.

| S4 레그 | D: 시작 GB | 종료 GB | 관측 최소 GB | 표본 수 | 5GB 미만 |
|---|---:|---:|---:|---:|---|
| 1 | 303.993192448 | 303.970254848 | 303.970254848 | 134 | 없음 |
| 2 | 303.970254848 | 303.947579392 | 303.947579392 | 133 | 없음 |
| 3 | 303.947579392 | 303.924903936 | 303.924903936 | 133 | 없음 |

세 레그 모두 ObjectDB/preset/active-item 키 경고가 있다. 외부 메모리 CIM 쿼리 최대는 5,426.956/290.210/290.105ms다. 자동 절전 방지 요청은 **08:34:23.2567937 KST**에 해제됐고 `measurement_awake_01.json`은 released 상태다. 플래그 없음도 재확인했다.

### S4 정본에서 드러난 미수리 RED: 라운드 재시작 의존성 준비

S4/2 원본 `stutter_f_probe_battle_24088_20260906232922018/godot.log:336`은 측정 안의 **53번째 Samples 창**이다. playfield n=63, process delta 최대 14.187ms지만 물리 전체 최대 **1,905.638ms**, `physics.round_restart.match_flow.build_deps`는 **1,900.350ms, n=1**이다. 이 창은 n≥100 분모에서 제외된다. 다음 54번째 창(`godot.log:340`)은 n=144와 process delta 최대 101.745ms로 더블링 1건이다. S4/1의 다른 더블링은 14번째 창(`godot.log:175`), delta 최대 32.585ms다. 이 창별 최대값을 같은 프레임의 비용이나 정확한 tick 시퀀스로 합치지 않는다.

생산 소스 `battle_scene_match_event_driver.gd:60` → `battle_scene_match_flow_driver.gd:58`의 `handle_round_restart()` → `_get_match_flow_deps(registry)` 호출을 확인했다. 이 호출은 stage=1, owner=null, include_all_stage_deps=true 기본값으로 의존성을 요청한다. 반면 `battle_scene_update_prewarm_driver.gd:268` 및 `battle_scene_update_prewarm_plan.gd:118`의 부트 준비는 현재 stage·character에 한정된다. 런타임 `battle_update_match_flow_context.gd:23,26`은 캐릭터 및 스테이지 의존성 그룹을 실제로 조회한다. **준비 범위가 다른 생산 경로는 확인**했으나, 해당 원본은 하위 perf prefix 없이 호출되어 개별 모듈별 콜드 비용을 기록하지 않았다. 1.9초 전부를 특정 모듈 생성이나 OS 선점 하나로 확정하지 않는다.

이 사건은 계측기 수정 후 링 OFF 정본에서 새로 확보한 미수리 증거다. 하네스에서 round restart를 생략하거나 더블링 분모를 바꿔 숨기지 않았다. 원문·상위/하위 라벨·소스 경로를 `f4_3_canonical_window_audit.json`에 보존한다. 다음 생산 수리의 우선 대상은 현재 owner/stage 전달 및 재시작 소비자가 요구하는 의존성 범위의 일치이며, 역검증 RED와 두 교차쌍 없이 수리 완료로 닫을 수 없다.

### 부트·인트로 포함 정지 지표

`process.frame.intro`를 포함한 전체 로그도 따로 집계했다. 아래 수는 ≥250ms 라벨이 하나 이상 있는 **고유 로그 창**이지 겹치지 않는 정지 프레임 수가 아니다. 부모·자식 라벨을 중복 정지로 합산하지 않는다. 링 OFF이므로 기록이 없는 프레임의 정지 0은 증명하지 못한다.

| 스테이지 | 120초 측정 안 ≥250ms 창 (레그 1/2/3) | 부트·종료 포함 전체 로그 ≥250ms 창 | 전체 로그 intro 최대 ms (레그 1/2/3) |
|---|---|---|---|
| S1 | 0 / 0 / 0 | 1 / 4 / 4 | 531.535 / 593.382 / 647.341 |
| S2 | 0 / 0 / 0 | 4 / 3 / 2 | 656.153 / 568.575 / 506.041 |
| S3 | 0 / 0 / 0 | 1 / 1 / 0 | 432.526 / 303.467 / 217.573 |
| S4 | 0 / 1 / 0 | 0 / 2 / 0 | 229.241 / 445.725 / 188.486 |

부트의 modules_draw_runtime, battle_frame_flow_controller 및 S2 stage2_playfield 준비가 큰 관측 라벨에 포함된다. 준비를 최초 전투 사용으로 옮겨 이 수치를 낮추지 않는다. 이 자료로 **부트 포함 정지 지표 0도 성립하지 않음**을 명시한다. 원본 라벨 전량 및 제외 창은 `f4_3_canonical_window_audit.json`에 보존했다.

## 후보와 착지 경계

최종 측정 런타임은 `b4b0cf4ff973b8ec102b4ea619e3e7adaba3043d`, 후보 브랜치는 `codex/stutter-f-rev4-b13911a97-20260906`이다. 아래 커밋은 모두 이 후보 브랜치에 있으며 본 트리 착지·푸시는 관제탑 소관이다. 레인 가드 `a95615b2f`는 이미 관제탑 조정본 `b64c5eab9`로 착지했으므로 재적용 대상으로 삼지 않는다. `.reason.txt` 보존 및 검증기 파일 매치를 유지해야 한다.

| 관심사 | 후보 커밋 |
|---|---|
| 프레임·틱·이벤트 및 주기 주인 계측 | `647e7162d`, `f0c4f9a7c`, `01266746b`, `436c69b13` |
| 로그 flush 조회 재사용 | `bf9be62c6` |
| overflow 부트 준비 | `af066a32d` |
| 최초 입력 부트 준비 및 완전한 역옵션 | `2b80bdbd5`, `35b3c744b` |
| 종료 프레임 경계·입력 조건 계측 | `a5e599b92`, `2ebd9f50d`, `3a8bf4683` |
| display 하위 계측·전환 덤프 분리 | `cf4b4f05a` |
| display 부트 캐시 수리 | `f43646855` |
| 레그별 D: 표본 및 오염 표시 | `213353118` |
| 실행 직전 레인 재검사 | `a95615b2f` — 본 트리 `b64c5eab9` 조정본 유지 |
| S5 실제 반경 캐시 로딩 준비 | `b4b0cf4ff` |

기능 검증, 단일 통합 경고 스캔, headless load, 실제 Vulkan 캡처 및 역검증은 각 수리 절의 태그로 연결한다. 마지막 런타임 변경 뒤 `live_pillar_regression_01`의 3스모크, `live_pillar_warning_all_01`의 40파일 단일 래퍼, `live_pillar_load_01`은 모두 래퍼 exit 0이다. 이 좁은 검증을 전체 나이틀리 완료나 모든 런타임 오류 해소로 대체하지 않는다. 이후 보고서만 바뀌는 커밋은 측정 소스의 런타임을 바꾸지 않는다.

최종 정본 측정 라인: `SOURCE=b4b0cf4ff973b8ec102b4ea619e3e7adaba3043d; SOURCE_FILES=49; SOURCE_MISMATCH=0; RUNTIME_OVERLAY=0; LEGS=12; LEGWISE_UNDER_15=12/12; S1_S2_S3_WINDOWS=177/177/177; S4_WINDOWS=176; S4_ROUND_RESTART_DEPS_MAX_US=1900350; ACCEPTANCE=NOT_DECLARED; FREEZE=RED; LANE_RELEASED=2026-09-07T08:34:21.5138434+09:00`.

보고서 커밋 뒤에는 문서만 게이트에 동기화하고 후보/게이트 HEAD 및 커밋 텍스트를 다시 대조한다. 이 사후 문서 동기화는 위 원본 manifest의 측정 HEAD나 수치를 바꾸지 않는다. 관련 최종 대조 영수증은 증거 루트의 `final_gate_receipt.json`이다.

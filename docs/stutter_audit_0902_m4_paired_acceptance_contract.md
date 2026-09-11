# M4 수용 측정 — 세 쌍 교대 계약

## 2026-09-11 경합 관측 변경과 최종 상태

사용자가 P2/P3의 단독 실행·32MiB/s 입장 제한·30초 안정 입장을 해제하고,
두 레그의 경합 균등으로 교란을 통제하도록 변경했다. 같은 창·연속 실행과
아래 통계 판정은 유지했다. 운영 기준은 측정 전 고정한
`D:/tmp/stutter_audit_0902/m4_acceptance_20260911_0119/contention_harness_v1/contention_contract.json`이다.
기존 `godot/tools`와 런타임 소스는 P1 소스 씰을 보존하기 위해 수정하지 않고
별도 동결 하니스에서 입장·관측·판정을 변경했다.

현재 유효 3쌍, 분석 exit 0, 판정 ACCEPT다. P2 경합 불균형 세 쌍과 앞선
대기·준비 실패는 모두 보존했다. [최종 보고서](stutter_audit_0902_m4_contention_acceptance_report.md)를
현재 실행·판정의 기준으로 사용한다. 아래 배타 입장 절차는 P1 당시 이력이며
P2/P3에 재적용하지 않는다.

## 최초 짝비교 설계 이력

2026-09-11 사용자 수정 지시를 반영한다. 기존 조건별 3레그 평균 비교와 단일 비교의
0.424481379ms 예외를 대체한다. **이 최초 설계 작성 당시 실제 수용 측정은 0쌍이었다.**
이 문서와 도구 검증은 성능 수용 증거가 아니다. 기존 20초 D/GI 진단 차이
0.408952ms 및 M3 O1/O2 편차는 원본과 함께 보존한다.

## 순서와 판정

| 쌍 | 같은 창의 첫 레그 | 같은 창의 둘째 레그 | 차이 |
|---|---|---|---|
| P1 | BEFORE | AFTER | BEFORE − AFTER |
| P2 | AFTER | BEFORE | BEFORE − AFTER |
| P3 | BEFORE | AFTER | BEFORE − AFTER |

각 레그는 새 Godot 프로세스 하나로 실행한다. 같은 쌍의 두 레그 사이에는 레인을
반납하거나 600초 양보 대기를 넣지 않는다. 둘째 레그가 끝나면 기존 관리 도구로 반납한다.
쌍 사이의 창 배정과 기존 600초 재취득 제한은 그대로다. 세 쌍이므로 시작 순서의 비율은
2:1이다. 완전한 순서 효과 제거를 증명했다고 주장하지 않는다.

레그 값은 기존 분석기의 유효 playfield 창별
`physics.update_driver.flow_update.window_mean_ms` 평균이다. 프레임을 두 조건별로
합쳐 다시 가중하지 않는다. 세 쌍에 같은 가중치를 둔다.

```text
d_i = BEFORE_i − AFTER_i                  (ms, i = 1, 2, 3)
mean_d = (d_1 + d_2 + d_3) / 3
s_d = sqrt(sum((d_i − mean_d)^2) / 2)    (표본 표준편차, n−1)
수용 = 세 d_i 모두 > 0 이고 mean_d > s_d
```

사용자의 ‘쌍 내 산포’는 위 세 차이의 **표본 표준편차**로 명시한다. 표준오차
`s_d / sqrt(3)`나 여섯 원시 레그의 표준편차로 바꾸지 않는다. 0 또는 음수 차이가
하나라도 있거나 평균이 표준편차와 같으면 수용하지 않는다. 이는 요청한 판정 규칙이며
별도 유의수준의 통계 검정으로 이름 붙이지 않는다.

기존 owner ≤ 0.24ms 목표도 D/GI의 AFTER 각 레그 및 평균으로 별도 보고한다.
guardian 순증 < 0.9ms 보조 목표를 update 부모 라벨로 대체하지 않는다.
이번 GI 짝비교만으로 G−O 순증의 새 값을 얻었다고 주장하지 않는다.

## 고정 조건과 실패 처리

- M1 D: S7, Forward+, 3840×2160 fullscreen, 72fps/72physics, vsync off.
- M3 GI: 기존 canonical source row/hash, 아이템 슬롯과 수호령의 실제 부여 경로,
  지속 소환 및 content 관찰을 유지한다. 원본 contract의 예측 상수도 유지한다.
- 기존 33,554,432 B/s 외부 Git I/O 기준, 매 레그 30초 연속 안정 구간,
  120초 canonical 구간, 더블링 `delta_usec >= 27776`, 메타 제외와 유효 창 정의는 그대로다.
- 소스 검증 → 30초 연속 안정 → 기존 F canonical wrapper → 소스 재검증 순서다.
  각 레그마다 소유 토큰, nightly 예약, 80GiB reserve, 동반 Godot 부재를 확인한다.
- 한 레그의 실패는 **쌍 전체 무효**다. 첫 레그 실패 후 둘째 레그를 계속 실행하지 않는다.
  첫째 레그가 유효해도 실패한 둘째 레그만 교체하지 않는다. 관제탑이 새 창을 지정하면
  같은 Pair 번호와 순서로 Attempt를 올리고 고유 Tag를 사용해 두 레그 모두 새로 잰다.
- 원시 로그, 측정된 모든 레그 값, 부분 시도, 무효 사유, 창 영수증을 전부 보존한다.
  ‘폐기’는 판정에서 무효 쌍을 제외한다는 뜻이며 파일 삭제가 아니다.
  유효한 이상치는 그대로 포함한다. 유효한 같은 Pair를 추가 측정해 유리한 결과를
  선택할 수 없다. 분석기는 중복 case, 중복 시도, 추가 유효 Pair를 거부한다.

## 동일 트리 전환과 I/O 영수증

트리는 `E:/codex_tmp/bosspong_m4_guardian_03d23dc9d`, 브랜치는
`codex/m4-guardian-cost-20260910`, base HEAD는
`03d23dc9d5c1e8c77f8b8ec7539ffe2d73af6d28`이다. 미커밋 후보이며 base가 수리 커밋은 아니다.
모든 레그가 같은 source receipt와 runtime hash를 써야 한다.

BEFORE는 `STUTTER_M4_BASELINE=1`, AFTER는 `=0`으로 같은 코드의 기존 두 경로를
선택한다. 두 조건 모두 `STUTTER_M4_PROFILE=1`이다. 소스 파일 교체, Git checkout,
worktree 생성, 캐시 복사 없이 프로세스 환경변수만 전환한다. 두 M4 reverse 변수는
기존 fixture reverse 변수들과 함께 매 레그 0으로 고정하고 종료 시 원래 값으로 복원한다.

`stutter_m4_pair_core.ps1`은 전환 직전/직후 Windows `GetProcessIoCounters`를 읽는다.
native 초기화와 프로세스 핸들 준비는 구간 앞에서 끝내며 영수증 쓰기는 구간 밖이다.
오프라인 실제 토글 여섯 번은 **각각 read=0 B, write=0 B**였고 cost policy 파일 SHA도 같았다.
증거: `D:/tmp/stutter_audit_0902/m4_paired_design_20260911/final_tests/switch_audit.json`.
초기 검사 영수증도 상위 디렉터리에 보존한다.
이는 환경변수 전환 구간의 드라이버 논리 I/O이며 전체 레그 간격의 물리 디스크 I/O는 아니다.

기존 소스 해시 검증은 파일을 읽으므로 이를 전환 비용과 섞어 숨기지 않는다.
`stutter_m4_source_audit.py`가 원래 verifier를 그대로 호출하며 자체 프로세스의
read/write 바이트, 경과 시간, 논리 B/s, 32MiB/s 이상 여부를 각 레그 전후에 기록한다.
세 유효 쌍에 최소 12개 검증 영수증이 남는다. 검증 중 Git 자식 프로세스 I/O는
이 숫자에 포함되지 않는다. 기존 외부 Git I/O guard는 admission/probe 중 관찰하며,
그 전에 종료된 검증 자식의 I/O를 소급 집계하지 않는다.
검증 완료 후 기존 30초 안정 구간을 다시 거친다. 큰 검증 I/O가 있으면 그대로
보고하며, 이 자체 프로세스 수치를 기존 외부 I/O 규칙의 새 무효 임계값으로 바꾸지 않는다.
실제 레그의 소스 검증·부팅을 포함한 전체 간격이 0 I/O였다는 증거는 아직 없다.

## 관제탑 실행 절차

이 작업에서는 acquire나 실제 canonical probe를 실행하지 않았다. 아래는 관제탑이
조용한 창을 배정한 뒤 실행할 명령 형태다. 기존 M3 contract 경로를 `$m3Contract`에
지정하고 그 파일의 fixture/source row를 수정하지 않는다.

1. 최종 코드와 캐시 준비 후 M4 전체의 source freeze를 한 번 새로 만든다.
   freeze도 I/O 작업이므로 관제탑이 허용한 준비 시점에 한다. M3 donor의 영수증을
   M4 트리 영수증으로 재사용하지 않는다. 세 쌍 사이에 소스/도구를 바꾸지 않는다.
2. 같은 evidence root에 각 Pair/Attempt의 고유 Tag로 기존 lane manager의 acquire를
   실행한다. `$env:PINGFIGHTER_MEASUREMENT_LANE_TOKEN`은 이 창의 `lane_owner.json` 값이다.
   pair runner는 스스로 창을 잡거나 외부 토큰을 지우지 않는다.
3. P1, P2, P3의 승인된 각 창에서 다음을 실행한다. `-Pair`와 `-Attempt`, `-Tag`만
   해당 창 값으로 지정한다. 기존 개별 M3 runner 대신 이 wrapper를 사용해야 두 레그가
   같은 소유 창을 유지한다.

```powershell
$m4Repo = 'E:\codex_tmp\bosspong_m4_guardian_03d23dc9d'
$m4Tools = Join-Path $m4Repo 'godot\tools'
# $acceptanceRoot, $sourceReceipt, $m3Contract는 관제탑이 고정한 절대 경로다.
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $m4Tools 'run_stutter_m4_pair.ps1') `
    -Pair 1 -Attempt 1 -EvidenceRoot $acceptanceRoot -SourceReceipt $sourceReceipt `
    -ContractPath $m3Contract -Tag M4_P1_A1
if ($LASTEXITCODE -ne 0) { throw 'Pair failed; preserve evidence and return to control tower' }
```

성공 terminal은 `M4_PAIR_COLLECTED ... acceptance=unjudged`다. 쌍 안의 각 레그는 기존
`STUTTER_F_PROBE_OK exit=0 companion_processes=0 ...` terminal과 영수증까지 필요하다.
실패하면 가능한 레그/쌍 영수증을 남기고 소유한 창만 반납한다. standalone M3 호출의
기존 레그별 반납은 유지되며, 명시적인 M4 pair plan의 성공 레그만 잠시 반납을 미룬다.

```powershell
# 실패/부분 시도를 포함한 모든 pair manifest를 넘긴다. 유효 결과만 골라 넘기지 않는다.
$allPairAttempts = @(Get-ChildItem -LiteralPath $acceptanceRoot -Filter '*_pair_manifest.json' |
    Sort-Object Name | ForEach-Object FullName)
& py -3.12 (Join-Path $m4Tools 'analyze_stutter_m4_pairs.py') @allPairAttempts `
    --contract $m3Contract --output (Join-Path $acceptanceRoot 'paired_decision_01.json')
```

출력 파일을 덮어쓰지 않는다. JSON의 `judgment.status`가 판정이며 CLI 실행 성공을
성능 수용으로 읽지 않는다. 원래 M1/M3 분석기의 레그 유효성 검사를 그대로 호출한다.
모든 입력 시도와 각 레그 분석, 소스 검증 I/O, 쌍별 차이 세 개, 평균, 표본 표준편차를 보존한다.

## 이번 변경의 검증과 인계

- Python 짝비교/영수증/I/O 테스트: 10개, exit 0. 기존 M3 분석기 회귀: 7개, exit 0.
- 실제 환경변수 전환 core: 여섯 전환의 순서/환경 전달/복원과 소스 SHA 불변 확인,
  첫 레그 고의 실패 시 둘째 레그 중단 반증 포함. wrapper exit 0, `M4_PAIR_CORE_OK`.
- 실제 M3 leg CLI에 잘못된 mode 및 source hash를 준 두 음성 검증은 각각 exit 1이었다.
  예상한 M4 경계 오류를 확인했으며 실제 레인 flag 접근이나 Godot 실행에 도달하지 않았다.
- PowerShell 구문 검사 및 변경분 whitespace/apply 검사는 인계 증거의 최종 로그를 따른다.
- `.gd`, 리소스, gameplay 씰을 바꾸지 않았다. 이전 M4 동작 씰/경고/load/render 증거는
  기존 보고서에 남아 있다. 이번에는 Godot를 실행하지 않았으며 paired CLI 전체의
  canonical 실행과 실제 I/O/수용 판정은 관제탑 측정 때 검증한다.

새 증거 루트는 `D:/tmp/stutter_audit_0902/m4_paired_design_20260911`이다.
`paired_design_owned.patch`는 기존 M4 후보에 더하는 변경분이고
`paired_design_manifest.json`은 이전 영수증/수정 전 스냅샷/수정 후 해시를 연결한다.
기존 M4 패키지는 보존한다. 본 트리 편집·스테이징·커밋·착지는 하지 않았다.

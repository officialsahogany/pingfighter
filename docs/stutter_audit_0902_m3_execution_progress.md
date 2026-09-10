# M3 실행 이력 — 종료

2026-09-10 최종 사용자 지시로 **배치 종료**. 유효 5레그로 비용 예측은 기각,
더블링 증상은 재현으로 확정했다. GI2/G2/I2는 더 기다리거나 실행하지 않는다.
최종 보고·전체 무효 보존 목록은 [최종 보고서](stutter_audit_0902_m3_final_report.md)를 따른다.
현행 동결 후보는 source_freeze_v5_dedicated_window.json이며 게임 런타임은 이전 레그와 동일하다.
GI2 대기 스크립트는 그대로 보존해 관제탑의 추후 부록 수집에 맡기고 자율 실행하지 않는다.
아래는 16:17부터 쌓인 중간 이력으로, 당시의 미완료·대기 상태를 현재 지시로 해석하지 않는다.

2026-09-10 16:17 KST. **배치 미완료, 유효 정식 레그 3개(O1/G1/I1). 추가 획득 중단, 외부 경합 조율 대기.**
관제탑 착지 전의 격리 후보이며 본 트리는 편집하지 않았다.

- 후보: `E:/codex_tmp/bosspong_m3_loadout_03d23dc9d`
- 브랜치: `codex/m3-loadout-20260910`
- 기준: `03d23dc9d5c1e8c77f8b8ec7539ffe2d73af6d28`
- 증거: `D:/tmp/stutter_audit_0902/m3_loadout_20260910`
- 현행 소스: `source_freeze_v2.json`, SHA256
  `184B3E876DC390AFEFD603ABDCFC28D11C750C403C68184018E2D9E36D48AA60`
- 이후 분석기 전용 고정: `source_freeze_v3_analysis_only.json`, SHA256
  `b8f4c905af67ae38cecdb86624cfd0886e149b838ef67029d2474804c1967117`.
  v2/v3 게임 런타임 해시는 모두
  `9fab4df3f9dcbd30773d82c74f29e67393586786e2e7c3bb1816a1ffd24aa355`.
- 사전 계약: `m3_preregistered_before_measurement.json`, SHA256
  `34316509E41420D72435A2A2193D13B892FF7D77C53B9371020E5A5BB5A7D85D`

예측 **3.881 ± 0.190ms**, 더블링 27.42% 방향 증가는 그대로 고정한다.
현재 판정은 **UNTESTED**다. 최적화는 하지 않았다.

## 정식 시도와 레인

| 태그 | 획득 KST | 반납 KST | 상태 |
|---|---|---|---|
| m3_prepare_w1 | 12:05:02.851 | 12:25:53.881 | 준비 창, 측정 없음 |
| m3_O1_w1 | 13:10:17.568 | 13:20:44.081 | v1. 자연 long_boost 획득으로 슬롯 요인 변화, 무효 |
| m3_O1_retry_w2 | 13:31:18.658 | 13:34:11.104 | v2. 13:34:09 Git/LFS 약 96MB/s, I/O 무효 |
| m3_O1_retry2_w3 | 13:49:11.069 | 13:56:54.195 | v2. 13:56:52 Git 144/LFS 140MB/s, I/O 무효 |
| m3_O1_retry3_w4 | 14:07:29.947 | 14:12:52.256 | v2. O1 유효 |
| m3_G1_w5 | 14:23:26.833 | 14:32:33.800 | v2. G1 유효 |
| m3_I1_w6 | 14:43:08.752 | 14:47:33.411 | v2. 14:47:31 git-lfs 56.4MB/s, I/O 무효; canonical 시작 전 중단 |
| m3_I1_retry_w7 | 14:58:39.061 | 15:00:59.564 | v2. 15:00:57 Git/LFS 각각 약 78MB/s, I/O 무효; canonical 시작 전 중단 |
| m3_I1_retry2_w8 | 15:12:39.951 | 15:16:38.848 | 실행 연결 소실 후 드라이버 부재 확인; 측정 미실행, 무효 |
| m3_I1_retry3_w9 | 15:27:11.439 | 15:31:28.907 | 중간 턴 없는 단일 호출도 15:31:27 Git 139.88/LFS 139.84MB/s로 무효; canonical 시작 전 |
| m3_I1_retry4_w10 | 15:42:03.746 | 15:47:35.066 | 대기까지 단일 호출, I/O 통과; 분석기 비전투 대조 창 오류 수정 후 I1 유효 |
| m3_GI1_w11 | 15:58:09.182 | 16:00:55.293 | 대기 포함 494.2초 단일 호출도 I/O 무효; 16:00:53 Git 55.30/LFS 54.96MB/s |
| m3_GI1_retry_w12 | 16:11:27.667 | 16:15:10.469 | 대기 포함 703.4초 단일 호출도 I/O 무효; 16:15:08 LFS 35.99MB/s |

모든 창은 Godot 0개·본인 토큰 확인 뒤 반납했다. 다음 획득 가능 시각은
16:25:10.469 KST다. 현재 새 획득 드라이버는 시작하지 않았다.
각 레그 실패 로그/manifest/시작·종료 영수증은 보존한다.
`analysis_after_w8_interruption.json`은 w8까지 여섯 무효 시도를 보존하고 O1/G1을 채택한 집계다.
w9도 유효 레그에 포함하지 않는다.
w8은 재개 메시지 뒤 실행 셀과 드라이버가 모두 사라졌고 I/O admission/래퍼 로그도
없었다. 소스 검증 완료를 관측하지 못한 시도이며, 부분 manifest는 그대로 보존했다.
`m3_I1_retry2_w8_interruption_receipt.json`에 확인 상태를 기록하고, 실제 Godot 0개 및
자기 토큰을 대조한 뒤 직접 release했다. 다음 실행은 숨김 독립 드라이버와 종료
영수증으로 추적한다.
첫 O1의 2.050ms/7.407%는 무효 기록의 수치이며 대조군 추정에 쓰지 않는다.

w3 진입 중 경합 프로세스의 부모는 VS Code였다.
`git add --sparse --pathspec-from-file=- --pathspec-file-nul` 및
`git-lfs filter-process`가 32MiB/s 기준을 초과했다.
`w3_competing_io_processes.json`과 각 run.json에 증거가 있다.
이들 프로세스는 종료하거나 우회하지 않았다.

쿨다운의 별도 읽기 전용 관측 `git_origin_cooldown_watch.jsonl`에서는
15:02:32에 Codex 앱 `ChatGPT.exe`가 `git diff --raw --numstat`를 호출하고
그 아래 `git-lfs filter-process`가 실행되는 다른 경로도 확인했다.
그 프로세스가 w6/w7 실패 순간의 PID였다는 증거는 없으므로 동일 소유자라고
단정하지 않는다. 다음 창은 본 에이전트의 중간 파일/Git 조회 없이 실행하고
기존 런타임 게이트는 그대로 유지한다.

관제탑은 확장 로그 `openai.chatgpt/Codex.log`의
`source=turn_diff_analytics`, `requestKind=turn-diff-capture-start`와
본 트리 `git add --sparse` 82.5초 실행을 근거로, 중간 폴링 턴 자체가
측정을 오염했을 가능성이 높다고 정정했다(관제탑 제공 증거; 이 로그는
본 에이전트가 직접 읽은 증거와 구분한다).
요청에 따라 w9는 엔진 실행부터 종료까지 148.8초 동안 단일 외부 호출에서
기다렸고 중간 모델 턴·로그 조회·상태 확인을 하지 않았다. 그럼에도 동일 I/O
게이트가 무효를 냈으므로, 관제탑이 고정한 판단 기준에 따라 이 회피 가설은
기각한다. M3 성능 예측의 수치·판정 규칙은 바뀌지 않는다.
숨김 프로세스 외곽의 ExitCode 속성은 비어 있었으나, 자식 M3 manifest의
`exit_code=1`, `wrapper_exit=1`과 실제 실패 메시지를 기준으로 무효 판정했다.
후속 실행기는 Start-Process의 -Wait 반환 뒤 자식 종료 코드를 받는다.
w10은 대기까지 묶은 단일 호출에서 환경 및 정식 측정을 통과했으나,
w11은 동일 방식 494.2초 단일 호출 중 canonical 진입 후 I/O로 무효가 됐다.
따라서 단일 호출만으로 경합이 제거된다는 결론을 내리지 않는다.
최신 전체 집계는 `analysis_after_GI1_invalid.json`, CSV는 `tables_after_I1/`,
요약은 `report_metrics_after_w11.json`이며 유효 레그는 3개다.
w12도 703.4초 동안 중간 턴·로그 조회·상태 확인 없이 실행했지만 canonical
진입 후 LFS 35,987,240.55 bytes/s로 무효가 됐다. 32MiB/s 게이트를 넘겼다.
새 창을 반복 개설하지 않고 관제탑의 다른 세션 턴 diff 조율을 기다린다.
현재 정본은 `analysis_w12_blocked.json`, `tables_w12_blocked/`,
`report_metrics_w12_blocked.json`이다. 총 시도 12개 중 유효 3개, 무효/미실행 9개를 보존한다.

## 유효 레그 중간 집계

아직 팔당 최소 2레그를 충족하지 않아 사전 예측은 UNTESTED다.

| 레그 | 전투 창 | flow_update ms | playfield ms | 더블링 |
|---|---:|---:|---:|---:|
| O1 | 29 | 1.773459 | 2.141617 | 1/29 = 3.4483% |
| G1 | 40 | 3.179610 | 2.457070 | 5/40 = 12.5000% |
| I1 | 32 | 1.971016 | 1.928869 | 1/32 = 3.1250% |

첫 쌍의 flow 차이는 +1.406151ms지만 G1 절대값은 고정 목표 [3.691,4.071] 밖이다.
O1도 인계서의 기본 2.4ms 예상보다 낮다. 어느 예측도 결과에 맞춰 바꾸지 않는다.
G1 전투 창 update/소환/가시=4639/4639/4639, 잘못된 수호령=0이다.
전체 관측도 6104/6104/6104이며 실제 active_pet_id는 orosha다.
O1 전투 창 update=2515, 소환/가시=0이다. 두 레그 모두 슬롯 및 스폰 보존을 통과했다.
창별 계수와 기존 라벨은 `tables_after_G1/`의 CSV에 보존한다.

I1의 최초 분석 `analysis_after_I1_valid.json`은 파일명과 달리 eligible=false다.
line 465의 playfield_n=92 창은 기존 M1 분류에서 이미 제외되지만, M3 분석기가
수호령 없는 대조 팔의 그 창에도 양수 update를 요구해 전체 레그를 잘못 제외했다.
수정 후 `analysis_after_I1_control_gap_fix.json`은 이 창을 제외 상태로 보존하고
`guardian_observed=false`로 표시한다. 전투 창은 대조 팔도 양수 update를 요구하며,
G/GI는 모든 창의 양수 갱신·완전 소환·가시·정확한 ID 요구를 그대로 유지한다.
오염된 대조 창과 갱신 없는 전투/G 창을 거절하는 역검사를 포함해 Python 6개가 통과했다.
예측 수치·M1 창 분류·더블링 기준·분모·실행 환경 게이트는 변경하지 않았다.
v3 변경 경로는 분석기와 해당 Python 검사뿐이며, 모든 게임 런타임 파일은 v2와 같다.
`source_v2_v3_runtime_equivalence.json`이 경로 및 해시 대응 증거다.

## 주입 검증

정본 로그의 마지막 행을 매 실행 파일에서 읽는다. SHA256
`948F3105B23CEAA356A84D7D6A5B325E58D5D5A17631D0D734CC1F74432CACD8`.
생산 guardian restore/grant, active item grant 경로를 거치며, 소환 지속을 위해
진입 1회 생산 vitality 200초 부여를 사용한다. 재현 경계는 구현 계약을 참조한다.

| 실행 | 결과 | 증거 |
|---|---|---|
| GI 30초 정상 | exit 0; 소환/가시/update 998/998/998, 오수호령 0; 슬롯·스킬 일치 | functional_GI_positive_attempt2.log |
| G 수납 reverse 8초 | 기대 exit 1; update 323, 소환/가시 0; uptime 거절 | functional_G_reverse_stowed.log |
| GI 슬롯 안정 8초 | exit 0; 소환/가시/update 324/324/324, 슬롯/타이머/예산 유지 | functional_GI_slot_stability.log |

정상 캡처에서 실제 3840×2160 Forward+, 전체화면,72FPS/72틱,VSync OFF와
수호령/아이템 HUD를 확인했다. 기능 검증에 동시 headless 검사가 있었으므로
이 실행들의 성능 수치는 채택하지 않는다.

## 검증과 선행 실패

- 접촉 GDScript 경고 검사 통과. 이후 수정 파일의 집중 재검사도 통과.
- M3 계수/JSON 동등성, M2 콘텐츠/생산 경로, 로드아웃 진입, 필드 스폰 스모크 통과.
- S7 afterimage 및 재귀 PSO 커버리지 씰 통과.
- 마지막 headless load 정상 종료 표식/exit 0. diff --check 통과.
- Python 분석기 검사 5개 통과.
- 오래된 `battle_pso_prewarmer_smoke` 최상위 셰이더 목록 비교는 기존 실패.
  HEAD와 동일한 테스트/목록이 하위 폴더 6개를 누락함을
  `baseline_pso_inventory_evidence.json`에 입증했다. 재귀 씰에는 누락/잔재 없음.
- HEAD에 빠진 FX scope/host/registry 의존성을 본 트리에서 읽기 전용 복사했고,
  PSO afterimage 부착 1행을 계약 경로로 연결했다. 상세 출처는 구현 계약 및
  `baseline_fx_prerequisite_sources.json`에 있다. 관제탑이 선행 WIP와 별도 대조해야 한다.

17:56 KST 추가: 고정 계약의 G I/O 영향 실험 4회는 모두 완주했다. 실제 경합 인정
2회 중 flow_update 3.296039ms는 범위 안, 3.595497ms는 범위 밖이었다.
노출 부족 2회는 미인정으로 보존했다. 게이트를 변경하지 않으며 실험 4회 모두
정식 집계에서 제외했다. 전체 16개 manifest 재집계는 유효 3개와 원래 예측 UNTESTED다.
전체 236개 창의 수호령 활성 증거와 Git/LFS 표본은
[I/O 게이트 실험 결과](stutter_audit_0902_m3_io_gate_experiment.md)에 연결했다.

18:25 KST 추가: 사용자 전용 구간의 양보 간격 0초를 적용한 v5 소스 영수증을
고정했다. 런타임은 동일하고 PS1 레인 관리자/M3 래퍼만 변경했다. GI1·O2를
유효하게 확보했으나 G2 진입 I/O 초과로 즉시 중단·반납해 현재 대기한다.
정식 유효 5개이며 자세한 표본과 계약은
[전용 구간 보고서](stutter_audit_0902_m3_dedicated_window_progress.md)에 있다.

18:34 KST 추가: 사용자가 O1/O2의 0.424481379ms 관측 편차를 근거로 I/O 게이트
영향 결론을 판정 불가로 낮췄다. 게이트는 보수적으로 유지하고 단일 레그를 확정값으로
쓰지 않는다. 새 우선순위 계약은 GI2 → G2 → 선택적 I2다. I2 미확보 자체로 최종
결론을 막지 않는다. 18:30 및 18:32 사전 확인은 Git/LFS 약 196–197MiB/s와
Godot 2–3개 때문에 실패했으며 새 창/측정은 시작하지 않았다.

18:52 KST 추가: 사용자가 GI2 뒤 마감하고 G2/I2는 생략하도록 지시했다. 조용한
구간을 30초 확인한 뒤 GI2 W20을 획득했으나 소스 확인 뒤 진입 I/O가 약 153MiB/s로
재발해 측정 전 중단·반납했다. 최신 네 항목의 보고 초안은
[최종 보고서](stutter_audit_0902_m3_final_report.md)에 있으며 GI2가 아직 필요하다.

이전 남은 작업 기록(최신 지시로 GI2만 마감 요건): 조용한 구간에 동일 런타임(v5 소스 영수증, 일반 게이트 유지)에서 GI2,G2,선택적 I2; 팔 내 더블링 편차
15%p 초과 시 해당 팔 4레그; 각 창의 활성/콘텐츠 계수 및 예측 판정;
맞으면 기존 companion 세부 라벨로 비용 귀속. 착지는 관제탑 소관이다.
